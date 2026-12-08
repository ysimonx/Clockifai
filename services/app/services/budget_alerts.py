"""Alertes de budget (plans/18-rapports-presence-alertes-partage.md, lot 2 ; plans/24-suivi-de-budget.md).

Projets et tâches qui franchissent 80 % puis 100 % de leur budget en heures, de leur budget en montant, de leur carnet
d'heures ou de leur estimation, consommé compté par `budgets.py` (temps facturable retenu). Chaque seuil n'est noté
qu'une fois (`clockifai_private.budget_alerts`, la valeur du budget et le mois d'un forfait compris : un budget relevé,
une recharge ou un nouveau mois réarment) ; les managers actifs du workspace reçoivent un email par passage du job.
Mêmes règles que la liste « À surveiller » de l'app (`app/lib/features/projects/budget_watch.dart`).
"""

from __future__ import annotations

from collections import defaultdict
from dataclasses import dataclass, replace
from datetime import UTC, datetime

import psycopg

from ..auth import MANAGER_ROLES
from .budgets import Usage, billable_entries, consumption, month_bounds, task_used
from .profiles import zone

THRESHOLDS = (80, 100)

# Projets budgétés : une enveloppe ou un forfait en heures ou en montant, un carnet rechargé.
_PROJECTS = """
    select p.id::text as target_id, p.workspace_id::text as workspace_id, p.name, p.budget_period,
           p.budget_hours, p.budget_amount_cents,
           (select coalesce(sum(c.seconds), 0) from public.budget_credits c
             where c.project_id = p.id and c.deleted_at is null)::bigint as credit_seconds
      from public.projects p
     where p.deleted_at is null and not p.archived
"""

# Une tâche compte ses sous-tâches (plan 16) ; une tâche finie ne déclenche plus rien.
_TASKS = """
    select t.id::text as target_id, t.workspace_id::text as workspace_id, t.name, p.name as project_name,
           t.estimate_seconds,
           array(select c.id::text from public.tasks c where c.parent_id = t.id and c.deleted_at is null) as children
      from public.tasks t
      join public.projects p on p.id = t.project_id
     where t.estimate_seconds > 0 and t.status = 'active' and t.deleted_at is null
       and p.deleted_at is null and not p.archived
"""

# Règle de durée et fuseau du propriétaire (le mois d'un forfait).
_WORKSPACES = """
    select w.id::text as id, w.rounding_minutes, w.rounding_mode,
           (select pr.timezone from public.workspace_members m join public.profiles pr on pr.id = m.user_id
             where m.workspace_id = w.id and m.role = 'owner' and m.deleted_at is null limit 1) as timezone
      from public.workspaces w
     where w.id = any(%s::uuid[])
"""


@dataclass(frozen=True)
class Alert:
    workspace_id: str
    target_id: str
    metric: str  # hours | amount | prepaid | estimate
    name: str
    project_name: str | None
    used: int  # secondes, ou centimes pour un montant
    budget: int
    threshold: int
    period: str = ""  # forfait mensuel : le mois, `yyyy-MM`

    @property
    def percent(self) -> int:
        return self.used * 100 // self.budget


def alerts_for(workspace_id: str, projects: list[dict], tasks: list[dict], usage: Usage, month: str) -> list[Alert]:
    """Chaque budget suivi d'un workspace, avec sa consommation (seuil à 0 : pas encore évalué). [month] : la clé du
    mois en cours, pour les forfaits."""
    out = []
    for p in projects:
        seconds, cents = usage.projects.get(p["target_id"], (0, 0))
        common = {"workspace_id": workspace_id, "target_id": p["target_id"], "name": p["name"], "project_name": None,
                  "threshold": 0}
        if p["budget_period"] == "prepaid":
            if (p["credit_seconds"] or 0) > 0:
                out.append(Alert(metric="prepaid", used=seconds, budget=p["credit_seconds"], **common))
            continue
        period = month if p["budget_period"] == "month" else ""
        if (p["budget_hours"] or 0) > 0:
            out.append(Alert(metric="hours", used=seconds, budget=p["budget_hours"] * 3600, period=period, **common))
        if (p["budget_amount_cents"] or 0) > 0:
            out.append(Alert(metric="amount", used=cents, budget=p["budget_amount_cents"], period=period, **common))
    for t in tasks:
        out.append(Alert(workspace_id=workspace_id, target_id=t["target_id"], metric="estimate", name=t["name"],
                         project_name=t["project_name"], used=task_used(usage, t["target_id"], t["children"] or ()),
                         budget=t["estimate_seconds"], threshold=0))
    return out


def measures(conn: psycopg.Connection, now: datetime | None = None) -> list[Alert]:
    """Tous les budgets suivis, workspace par workspace."""
    now = now or datetime.now(UTC)
    by_ws: dict[str, tuple[list[dict], list[dict]]] = defaultdict(lambda: ([], []))
    for r in conn.execute(_PROJECTS).fetchall():
        if (r["budget_hours"] or 0) > 0 or (r["budget_amount_cents"] or 0) > 0 or (r["credit_seconds"] or 0) > 0:
            by_ws[r["workspace_id"]][0].append(r)
    for r in conn.execute(_TASKS).fetchall():
        by_ws[r["workspace_id"]][1].append(r)
    if not by_ws:
        return []
    out = []
    for w in conn.execute(_WORKSPACES, (list(by_ws),)).fetchall():
        projects, tasks = by_ws[w["id"]]
        start, end, month = month_bounds(now, zone(w["timezone"]))
        rows = billable_entries(conn, w["id"], minutes=w["rounding_minutes"], mode=w["rounding_mode"])
        usage = consumption(rows, {p["target_id"]: p["budget_period"] for p in projects}, (start, end))
        out += alerts_for(w["id"], projects, tasks, usage, month)
    return out


def new_alerts(conn: psycopg.Connection, now: datetime | None = None) -> list[Alert]:
    """Note les seuils nouvellement franchis et renvoie, par budget, le plus haut d'entre eux. Dans une transaction."""
    out = []
    for m in measures(conn, now):
        fresh = []
        for t in THRESHOLDS:
            if m.used * 100 < m.budget * t:
                break
            if conn.execute(
                "insert into clockifai_private.budget_alerts (workspace_id, target_id, metric, threshold, budget, period) "
                "values (%s, %s, %s, %s, %s, %s) on conflict do nothing returning threshold",
                (m.workspace_id, m.target_id, m.metric, t, m.budget, m.period),
            ).fetchone():
                fresh.append(t)
        if fresh:
            out.append(replace(m, threshold=max(fresh)))
    return out


_TEXTS = {
    "fr": {
        "hours": "{percent} % du budget en heures ({used} sur {budget})",
        "amount": "{percent} % du budget en montant ({used} sur {budget})",
        "hours_month": "{percent} % du forfait du mois en heures ({used} sur {budget})",
        "amount_month": "{percent} % du forfait du mois en montant ({used} sur {budget})",
        "prepaid": "{percent} % du carnet d'heures ({used} sur {budget})",
        "estimate": "{percent} % de l'estimation ({used} sur {budget})",
        "subject_one": "Clockifai · {name} : {what}",
        "subject_many": "Clockifai · {n} alertes de budget",
        "intro": "Bonjour,\n\nDans « {workspace} » :\n\n",
        "outro": "\nÀ voir dans Clockifai, Projets › À surveiller : {url}\n",
    },
    "en": {
        "hours": "{percent}% of the hours budget ({used} of {budget})",
        "amount": "{percent}% of the amount budget ({used} of {budget})",
        "hours_month": "{percent}% of this month's hours ({used} of {budget})",
        "amount_month": "{percent}% of this month's amount ({used} of {budget})",
        "prepaid": "{percent}% of the prepaid hours ({used} of {budget})",
        "estimate": "{percent}% of the estimate ({used} of {budget})",
        "subject_one": "Clockifai · {name}: {what}",
        "subject_many": "Clockifai · {n} budget alerts",
        "intro": "Hello,\n\nIn “{workspace}”:\n\n",
        "outro": "\nSee Clockifai, Projects › To watch: {url}\n",
    },
}
_SYMBOLS = {"EUR": "€", "USD": "$", "GBP": "£"}


def _hours(seconds: int, locale: str) -> str:
    text = f"{seconds / 3600:.1f}".removesuffix(".0")
    return (text.replace(".", ",") if locale == "fr" else text) + " h"


def _money(cents: int, currency: str, locale: str) -> str:
    symbol = _SYMBOLS.get(currency, currency)
    if locale == "fr":
        return f"{cents / 100:,.0f}".replace(",", " ") + f" {symbol}"
    return f"{symbol}{cents / 100:,.0f}" if symbol in _SYMBOLS.values() else f"{cents / 100:,.0f} {symbol}"


def describe(a: Alert, currency: str, locale: str) -> str:
    """« 102 % du budget en heures (204 h sur 200 h) »."""
    texts = _TEXTS.get(locale, _TEXTS["fr"])
    fmt = (lambda v: _money(v, currency, locale)) if a.metric == "amount" else (lambda v: _hours(v, locale))
    key = f"{a.metric}_month" if a.period else a.metric
    return texts[key].format(percent=a.percent, used=fmt(a.used), budget=fmt(a.budget))


def compose(alerts: list[Alert], workspace: str, currency: str, locale: str, app_url: str) -> tuple[str, str]:
    """Sujet et texte de l'email d'un manager pour les alertes d'un workspace."""
    texts = _TEXTS.get(locale, _TEXTS["fr"])
    alerts = sorted(alerts, key=lambda a: -a.percent)

    def label(a: Alert) -> str:
        return f"{a.project_name} › {a.name}" if a.project_name else a.name

    if len(alerts) == 1:
        subject = texts["subject_one"].format(name=label(alerts[0]), what=describe(alerts[0], currency, locale))
    else:
        subject = texts["subject_many"].format(n=len(alerts))
    lines = "".join(f"- {label(a)} : {describe(a, currency, locale)}\n" if locale == "fr"
                    else f"- {label(a)}: {describe(a, currency, locale)}\n" for a in alerts)
    text = (texts["intro"].format(workspace=workspace) + lines
            + texts["outro"].format(url=f"{app_url.rstrip('/')}/projects"))
    return subject, text


def messages(conn: psycopg.Connection, alerts: list[Alert], app_url: str) -> list[tuple[str, str, str]]:
    """(destinataire, sujet, texte) : un email par manager actif (humain) de chaque workspace concerné, dans sa
    langue."""
    by_ws: dict[str, list[Alert]] = defaultdict(list)
    for a in alerts:
        by_ws[a.workspace_id].append(a)
    if not by_ws:
        return []
    rows = conn.execute(
        """
        select w.id::text as workspace_id, w.name as workspace, w.currency,
               coalesce(nullif(m.email, ''), u.email) as email, coalesce(pr.locale, 'fr') as locale
          from public.workspaces w
          join public.workspace_members m on m.workspace_id = w.id
          join auth.users u on u.id = m.user_id
          left join public.profiles pr on pr.id = m.user_id
         where w.id = any(%s::uuid[]) and m.role = any(%s) and m.status = 'active' and m.deleted_at is null
           and m.kind = 'human'
        """,
        (list(by_ws), list(MANAGER_ROLES)),
    ).fetchall()
    out = []
    for r in rows:
        if not r["email"]:
            continue
        subject, text = compose(by_ws[r["workspace_id"]], r["workspace"], r["currency"], r["locale"], app_url)
        out.append((r["email"], subject, text))
    return out
