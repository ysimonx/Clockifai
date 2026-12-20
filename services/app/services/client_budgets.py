"""Page « Suivi de budget » d'un client (plans/24-suivi-de-budget.md, lot 2).

Un rapport enregistré de type `budget` (`clockifai_private.saved_reports.kind`, `filters.client_id`) : son lien public
montre, sans compte, les budgets des projets du client (enveloppe, forfait du mois et des 6 précédents, carnet d'heures
et ses recharges), ses tickets (estimation et consommé, sous-tâches comprises) et, avec l'option « détail », les
entrées facturables de la période. Le consommé est celui de `budgets.py` : temps facturable retenu, un seul total
(humains et agents Claude confondus, aucun nom de personne). Les notes des recharges n'y paraissent jamais, le temps
non facturable seulement avec l'option `show_offered` (lot 5) : « offert », à part et sans montant. Calculée à l'ouverture, dans le fuseau et la langue du créateur ; le même HTML sert au PDF.
"""

from __future__ import annotations

from datetime import date, datetime, timedelta, tzinfo
from typing import NamedTuple

import psycopg
from flask import render_template_string

from .billing_time import rule_note
from .budgets import Usage, _round, billable_entries, consumption, month_bounds, task_used
from .exporters import entry_amount
from .profiles import zone
from .report_rows import billed_rows, detailed_rows
from .shared_reports import _day, _hm, _money, period_range

HISTORY_MONTHS = 6
_ONE_DAY = timedelta(days=1)

_PROJECTS = """
    select p.id::text as id, p.name, p.budget_period, p.budget_hours, p.budget_amount_cents
      from public.projects p
     where p.workspace_id = %s and p.client_id = %s and p.deleted_at is null and not p.archived
     order by lower(p.name)
"""

_CREDITS = """
    select c.project_id::text as project_id, c.credited_on, c.seconds, c.amount_cents
      from public.budget_credits c
      join public.projects p on p.id = c.project_id
     where c.workspace_id = %s and p.client_id = %s and c.deleted_at is null
     order by c.credited_on, c.created_at
"""

# Tickets : tâches de premier niveau des projets du client, avec une estimation ou un ticket.
_TASKS = """
    select t.id::text as id, t.project_id::text as project_id, p.name as project_name, t.name, t.number,
           t.ticket_key, t.ticket_url, t.estimate_seconds, t.status, t.due_on,
           array(select c.id::text from public.tasks c where c.parent_id = t.id and c.deleted_at is null) as children
      from public.tasks t
      join public.projects p on p.id = t.project_id
     where p.workspace_id = %s and p.client_id = %s and p.deleted_at is null and not p.archived
       and t.parent_id is null and t.deleted_at is null
       and (t.estimate_seconds > 0 or t.ticket_key is not null or t.ticket_url is not null)
"""

_MONTH_NAMES = {
    "fr": ("janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août", "septembre", "octobre",
           "novembre", "décembre"),
    "en": ("January", "February", "March", "April", "May", "June", "July", "August", "September", "October",
           "November", "December"),
}

_TEXTS = {
    "fr": {
        "title": "Suivi de budget", "period": "Période du détail : du {start} au {end}",
        "title_time": "Suivi du temps passé", "months": "Temps passé par mois", "month_col": "Mois",
        "current": "en cours",
        "budgets": "Budgets", "no_budget": "Aucun projet budgété pour ce client.",
        "total": "Enveloppe du projet", "month": "Forfait mensuel · {month}", "prepaid": "Carnet d'heures",
        "hours": "Heures", "amount": "Montant", "of": "{used} sur {budget}", "left": "reste {left}",
        "over": "dépassé de {over}", "bought": "Achetées", "used": "Consommées", "balance": "Solde",
        "history": "Mois précédents", "credits": "Recharges", "no_credit": "Aucune recharge.",
        "date": "Date", "price": "Prix", "tickets": "Tickets", "ticket": "Ticket", "project": "Projet",
        "estimate": "Estimation", "consumed": "Au total", "done": "terminé", "in_period": "Sur la période",
        "due": "Échéance", "late": "en retard",
        "billed": "Temps facturé", "detail": "Détail des entrées", "description": "Description",
        "duration": "Durée", "no_entries": "Aucune entrée facturable sur cette période.",
        "pdf": "Télécharger le PDF", "billable_only": "Seul le temps facturable compte.",
        "offered": "Temps offert", "offered_short": "offert",
        "offered_note": "Le temps offert, non facturé, est montré à part.",
        "footer": "Suivi de budget Clockifai en lecture seule, calculé le {at}.",
        "footer_time": "Suivi du temps passé Clockifai en lecture seule, calculé le {at}.",
        "mail_subject": "Clockifai · {name} · {at}",
        "mail_intro": "Bonjour,\n\nVoici le suivi de budget « {name} » de {workspace} au {at} :\n\n",
        "mail_intro_time": "Bonjour,\n\nVoici le suivi du temps passé « {name} » de {workspace} au {at} :\n\n",
        "mail_pdf": "Le détail est dans le PDF joint.", "mail_link": "En ligne : {url}",
        "mail_footer": "Envoyé par Clockifai à la demande de {creator}.",
    },
    "en": {
        "title": "Budget tracking", "period": "Detail period: from {start} to {end}",
        "title_time": "Time tracking", "months": "Time spent by month", "month_col": "Month", "current": "current",
        "budgets": "Budgets", "no_budget": "No budgeted project for this client.",
        "total": "Project envelope", "month": "Monthly retainer · {month}", "prepaid": "Prepaid hours",
        "hours": "Hours", "amount": "Amount", "of": "{used} of {budget}", "left": "{left} left",
        "over": "exceeded by {over}", "bought": "Bought", "used": "Used", "balance": "Balance",
        "history": "Previous months", "credits": "Top-ups", "no_credit": "No top-up.",
        "date": "Date", "price": "Price", "tickets": "Tickets", "ticket": "Ticket", "project": "Project",
        "estimate": "Estimate", "consumed": "In total", "done": "done", "in_period": "In the period",
        "due": "Due", "late": "overdue",
        "billed": "Billed time", "detail": "Entries", "description": "Description",
        "duration": "Duration", "no_entries": "No billable entries in this period.",
        "pdf": "Download PDF", "billable_only": "Only billable time counts.",
        "offered": "Complimentary time", "offered_short": "complimentary",
        "offered_note": "Complimentary time is not billed and is shown separately.",
        "footer": "Read-only Clockifai budget tracking, computed on {at}.",
        "footer_time": "Read-only Clockifai time tracking, computed on {at}.",
        "mail_subject": "Clockifai · {name} · {at}",
        "mail_intro": "Hello,\n\nHere is the “{name}” budget tracking from {workspace} as of {at}:\n\n",
        "mail_intro_time": "Hello,\n\nHere is the “{name}” time tracking from {workspace} as of {at}:\n\n",
        "mail_pdf": "Details are in the attached PDF.", "mail_link": "Online: {url}",
        "mail_footer": "Sent by Clockifai on behalf of {creator}.",
    },
}


def hours(seconds: int, lang: str) -> str:
    """« 12,5 h », une décimale au plus (comme `budgetHours` de l'app)."""
    text = f"{abs(seconds) / 3600:,.1f}".removesuffix(".0")
    text = text.replace(",", " ").replace(".", ",") if lang == "fr" else text
    return ("-" if seconds < 0 else "") + text + " h"


def month_label(d: date, lang: str) -> str:
    return f"{_MONTH_NAMES[lang][d.month - 1]} {d.year}"


def _months_between(start: date, end: date, now: datetime, tz: tzinfo) -> list[tuple[datetime, datetime]]:
    """Les mois de la période [start, end], jamais au-delà du mois en cours, du plus récent au plus ancien."""
    out = []
    at = datetime.combine(min(end, now.astimezone(tz).date()), datetime.min.time(), tz)
    first = datetime.combine(start.replace(day=1), datetime.min.time(), tz)
    while at >= first:
        month_start, month_end, _key = month_bounds(at, tz)
        out.append((month_start, month_end))
        at = month_start - _ONE_DAY
    return out


def _months(now: datetime, tz: tzinfo, count: int) -> list[tuple[datetime, datetime]]:
    """Le mois en cours puis les [count] précédents, du plus récent au plus ancien."""
    out = []
    at = now
    for _ in range(count + 1):
        start, end, _key = month_bounds(at, tz)
        out.append((start, end))
        at = start - _ONE_DAY
    return out


def _gauge(used: int, budget: int | None) -> dict | None:
    if not budget:
        return None
    return {"used": used, "budget": budget, "percent": used * 100 // budget, "left": budget - used}


def budget_lines(projects: list[dict], credits: list[dict], rows: list[dict], tz: tzinfo, now: datetime) -> list[dict]:
    """Un bloc par projet budgété du client. [rows] : `budgets.billable_entries` du client."""
    out = []
    months = _months(now, tz, HISTORY_MONTHS)
    all_time = consumption(rows, {}, months[0])
    for p in projects:
        pid, period = p["id"], p["budget_period"] or "total"
        hours_budget = (p["budget_hours"] or 0) * 3600
        amount_budget = p["budget_amount_cents"] or 0
        if period == "prepaid":
            own = [c for c in credits if c["project_id"] == pid]
            seconds, cents = all_time.projects.get(pid, (0, 0))
            bought = sum(c["seconds"] for c in own)
            out.append({"name": p["name"], "mode": "prepaid", "credits": own, "bought": bought, "used": seconds,
                        "amount": cents, "gauge": _gauge(seconds, bought)})
        elif hours_budget or amount_budget:
            if period == "month":
                history = []
                for window in months:
                    seconds, cents = consumption(rows, {pid: "month"}, window).projects.get(pid, (0, 0))
                    history.append({"month": window[0].date(), "used": seconds, "amount": cents})
                current, history = history[0], history[1:]
            else:
                seconds, cents = all_time.projects.get(pid, (0, 0))
                current, history = {"month": None, "used": seconds, "amount": cents}, []
            out.append({"name": p["name"], "mode": period, "month": current["month"],
                        "hours": _gauge(current["used"], hours_budget), "money": _gauge(current["amount"], amount_budget),
                        "history": [{**h, "hours": _gauge(h["used"], hours_budget), "money": _gauge(h["amount"], amount_budget)}
                                    for h in history]})
    return out


def month_lines(rows: list[dict], tz: tzinfo, now: datetime, start: date, end: date) -> list[dict]:
    """Client facturé au temps passé (aucun projet budgété) : son temps facturé et son montant pour chaque mois de la
    période choisie [start, end], du plus récent au plus ancien, sans les mois vides d'avant sa première entrée ni ceux
    d'après le mois en cours ; `current` marque le mois en cours. [rows] : `billable_entries`."""
    this_month = month_bounds(now, tz)[0]
    out = []
    for month_start, month_end in _months_between(start, end, now, tz):
        inside = [r for r in rows if month_start <= r["start_at"] < month_end]
        seconds = sum(r["duration_seconds"] or 0 for r in inside)
        cents = _round(sum((r["duration_seconds"] or 0) / 3600 * (r["rate_cents"] or 0) for r in inside))
        out.append({"month": month_start.date(), "used": seconds, "amount": cents, "current": month_start == this_month})
    while len(out) > 1 and not out[-1]["used"]:
        out.pop()
    return out


def ticket_lines(tasks: list[dict], usage: Usage, prefix: str, worked: Usage, *,
                 today: date | None = None) -> list[dict]:
    """Tickets ouverts, et les terminés qui ont du temps facturé pendant la période ([worked] : `consumption` des
    entrées de la période ; la date de modification d'un ticket ne dit pas quand il a été terminé, une migration ou le
    job de nuit la changent) ; ouverts d'abord. `period` : temps de la période, `used` : depuis le début, comparé à
    l'estimation.
    Échéance (plans/25-assignation-priorite-echeance.md) : `late` pour un ticket ouvert dont l'échéance est passée
    à [today]. Jamais la personne assignée ni la priorité."""
    out = []
    for t in tasks:
        done = t["status"] == "done"
        in_period = task_used(worked, t["id"], t["children"] or ())
        if done and not in_period:
            continue
        key = t["ticket_key"] or (f"{prefix}-{t['number']}" if t["number"] else None)
        name = t["name"]
        if key and name.startswith(f"{key} · "):
            name = name[len(key) + 3:]
        estimate = t["estimate_seconds"] or None
        used = task_used(usage, t["id"], t["children"] or ())
        due = t.get("due_on")
        out.append({"key": key, "url": t["ticket_url"], "name": name, "project": t["project_name"], "done": done,
                    "estimate": estimate, "period": in_period, "used": used,
                    "percent": used * 100 // estimate if estimate else None,
                    "due": due, "late": bool(due and today and not done and due < today)})
    return sorted(out, key=lambda x: (x["done"], x["project"].lower(), (x["key"] or "").lower(), x["name"].lower()))


def render(report: dict, *, workspace: str, client: str, currency: str, lang: str, tz: tzinfo, now: datetime,
           start: date, end: date, budgets: list[dict], tickets: list[dict], period_rows: list[dict],
           detail: list[dict] | None, rounding_minutes: int, rounding_mode: str | None, pdf: bool = False,
           months: list[dict] | None = None, offered_seconds: int | None = None) -> str:
    """La page du suivi (ou le HTML de son PDF). [period_rows] : les entrées retenues de la période (totaux) ;
    [detail] : `report_rows.billed_rows` si le rapport montre le détail des entrées (les plus récentes d'abord), sinon
    None ; [months] : `month_lines` d'un client sans projet budgété (facturé au temps passé), qui remplacent le bloc
    des budgets (tableau caché s'il n'y a qu'un mois : « Sur la période » le donne déjà) ; [offered_seconds] : le temps
    non facturable de la période si le suivi le montre (`show_offered`), sinon None ; ses entrées sont alors dans
    [detail], « offertes », sans montant."""
    lang = lang if lang in _TEXTS else "fr"
    t = _TEXTS[lang]
    local_now = now.astimezone(tz)
    amounts = report["show_amounts"]
    time_only = not budgets and months is not None

    def money(cents: int) -> str:
        return _money(cents / 100, currency, lang)

    return render_template_string(
        _TEMPLATE, t=t, lang=lang, pdf=pdf, name=report["name"], workspace=workspace, client=client,
        period=t["period"].format(start=_day(start, lang), end=_day(end, lang)), amounts=amounts,
        rule=rule_note(lang, rounding_minutes, rounding_mode), budgets=budgets, tickets=tickets,
        detail=None if detail is None else sorted(detail, key=lambda r: r["start_at"], reverse=True),
        months=months or [], time_only=time_only, offered_seconds=offered_seconds,
        period_seconds=sum(r["duration_seconds"] or 0 for r in period_rows),
        period_cents=round(sum((r["duration_seconds"] or 0) / 3600 * (r["rate_cents"] or 0) for r in period_rows)),
        h=lambda s: hours(s, lang), hm=_hm, money=money, month=lambda d: month_label(d, lang),
        day=lambda d: _day(d, lang), entry_day=lambda d: _day(d.astimezone(tz).date(), lang),
        entry_money=lambda r: _money(entry_amount(r), currency, lang),
        footer=t["footer_time" if time_only else "footer"].format(at=f"{_day(local_now.date(), lang)} {local_now:%H:%M}"),
    )


class Page(NamedTuple):
    html: str
    start: date
    end: date
    budgets: list[dict]
    months: list[dict] | None = None


def page(conn: psycopg.Connection, rep: dict, now: datetime, *, pdf: bool = False,
         period: tuple[date, date] | None = None) -> Page:
    """Le HTML du suivi d'un rapport `budget` ([rep] : la ligne de `saved_reports`, avec le nom, la devise, la règle de
    durée et la semaine du workspace, le fuseau et la langue du créateur), et sa période. [period] : celle d'un envoi
    planifié, sinon celle du rapport."""
    tz = zone(rep["timezone"])
    workspace_id, client_id = str(rep["workspace_id"]), rep["filters"]["client_id"]
    start, end = period or period_range(rep["period"], now.astimezone(tz).date(), rep["week_start"],
                                        rep["date_from"], rep["date_to"])
    info = conn.execute(
        "select c.name as client, w.task_key_prefix from public.clients c join public.workspaces w on w.id = c.workspace_id "
        "where c.id = %s and c.workspace_id = %s", (client_id, workspace_id)).fetchone()
    rows = billable_entries(conn, workspace_id, minutes=rep["rounding_minutes"], mode=rep["rounding_mode"],
                            client_id=client_id)
    projects = conn.execute(_PROJECTS, (workspace_id, client_id)).fetchall()
    credits = conn.execute(_CREDITS, (workspace_id, client_id)).fetchall()
    tasks = conn.execute(_TASKS, (workspace_id, client_id)).fetchall()
    window = (datetime.combine(start, datetime.min.time(), tz),
              datetime.combine(end, datetime.min.time(), tz) + _ONE_DAY)
    period_rows = [r for r in rows if window[0] <= r["start_at"] < window[1]]
    # Temps offert (lot 5) : les entrées non facturables du client, durée réelle (la règle de durée ne vaut que pour le
    # temps facturable), sans montant ; seulement si le suivi le montre.
    offered = (detailed_rows(conn, workspace_id, start, end, tz, {"client_id": client_id, "billable": "false"})
               if rep.get("show_offered") else None)
    detail = None
    if rep["detailed"]:
        detail = billed_rows(conn, workspace_id, start, end, tz, {"client_id": client_id, "billable": "true"},
                             minutes=rep["rounding_minutes"], mode=rep["rounding_mode"]) + (offered or [])
    budgets = budget_lines(projects, credits, rows, tz, now)
    months = None if budgets else month_lines(rows, tz, now, start, end)
    html = render(
        rep, workspace=rep["workspace"], client=info["client"] if info else "", currency=rep["currency"],
        lang=rep["locale"], tz=tz, now=now, start=start, end=end, budgets=budgets,
        tickets=ticket_lines(tasks, consumption(rows, {}, window), info["task_key_prefix"] if info else "CLK",
                             consumption(period_rows, {}, window), today=now.astimezone(tz).date()),
        period_rows=period_rows, detail=detail,
        rounding_minutes=rep["rounding_minutes"], rounding_mode=rep["rounding_mode"], pdf=pdf, months=months,
        offered_seconds=None if offered is None else sum(r["duration_seconds"] or 0 for r in offered))
    return Page(html, start, end, budgets, months)


def compose_email(rep: dict, budgets: list[dict], *, workspace: str, currency: str, lang: str, creator: str,
                  now: datetime, tz: tzinfo, public_url: str | None, months: list[dict] | None = None) -> tuple[str, str]:
    """Sujet et texte de l'email d'un suivi planifié : une ligne par budget, ou, pour un client facturé au temps passé
    ([months]), les deux mois les plus récents de la période ; le lien public s'il y en a un."""
    lang = lang if lang in _TEXTS else "fr"
    t = _TEXTS[lang]
    at = _day(now.astimezone(tz).date(), lang)
    sep = " : " if lang == "fr" else ": "
    pct = "{} %" if lang == "fr" else "{}%"

    def h(seconds: int) -> str:
        return hours(seconds, lang)

    def money(cents: int) -> str:
        return _money(cents / 100, currency, lang)

    def gauge(g: dict, fmt) -> str:
        left = t["left"].format(left=fmt(g["left"])) if g["left"] >= 0 else t["over"].format(over=fmt(-g["left"]))
        return f"{t['of'].format(used=fmt(g['used']), budget=fmt(g['budget']))} ({pct.format(g['percent'])}, {left})"

    lines = []
    for b in budgets:
        if b["mode"] == "prepaid":
            parts = [gauge(b["gauge"], h)] if b["gauge"] else [t["no_credit"]]
            label = t["prepaid"]
        else:
            label = t["month"].format(month=month_label(b["month"], lang)) if b["mode"] == "month" else t["total"]
            parts = [gauge(b["hours"], h)] if b["hours"] else []
            if b["money"] and rep["show_amounts"]:
                parts.append(gauge(b["money"], money))
        lines.append(f"- {b['name']}{sep}" + ", ".join([label, *parts]))
    time_only = not budgets and bool(months)
    if time_only:
        for m in months[:2]:
            label = month_label(m["month"], lang) + (f" ({t['current']})" if m["current"] else "")
            lines.append(f"- {label}{sep}" + ", ".join([h(m["used"]), *([money(m["amount"])] if rep["show_amounts"] else [])]))
    text = (t["mail_intro_time" if time_only else "mail_intro"].format(name=rep["name"], workspace=workspace, at=at)
            + ("\n".join(lines) if lines else t["no_budget"])
            + "\n\n" + t["mail_pdf"] + ("\n" + t["mail_link"].format(url=public_url) if public_url else "")
            + "\n\n" + t["mail_footer"].format(creator=creator) + "\n")
    return t["mail_subject"].format(name=rep["name"], at=at), text


_TEMPLATE = """<!doctype html>
<html lang="{{ lang }}"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex, nofollow">
<title>{{ name }} · {{ workspace }}</title>
<style>
  @page { size: A4; margin: 14mm; }
  body { margin: 0; background: {{ '#ffffff' if pdf else '#f6f7f9' }}; color: #111827;
         font-family: -apple-system, "Segoe UI", Roboto, "DejaVu Sans", sans-serif; font-size: 14px; line-height: 1.4; }
  main { max-width: 960px; margin: 0 auto; padding: {{ '0' if pdf else '28px 16px 48px' }}; }
  .ws { color: #6b7280; font-size: 13px; }
  h1 { font-size: 24px; margin: 2px 0 4px; }
  h2 { font-size: 15px; margin: 24px 0 8px; }
  h3 { font-size: 15px; margin: 0 0 2px; }
  .muted, .note { color: #4b5563; }
  .note { font-size: 12px; }
  .pdf { display: inline-block; margin-top: 12px; padding: 7px 14px; border-radius: 8px; background: #111827;
         color: #ffffff; text-decoration: none; font-size: 13px; font-weight: 600; }
  .budget { background: #ffffff; border: 1px solid #e5e7eb; border-radius: 10px; padding: 12px 16px; margin-bottom: 12px;
            break-inside: avoid; }
  .mode { color: #6b7280; font-size: 12px; margin-bottom: 6px; }
  .line { display: flex; justify-content: space-between; gap: 12px; font-variant-numeric: tabular-nums; margin-top: 6px; }
  .bar { height: 8px; border-radius: 4px; background: #e5e7eb; overflow: hidden; margin-top: 3px; }
  .fill { height: 8px; background: #2563eb; }
  .fill.warn { background: #d97706; }
  .fill.over { background: #dc2626; }
  .over-text { color: #dc2626; }
  .cards { display: flex; flex-wrap: wrap; gap: 12px; margin-top: 20px; }
  .card { background: #ffffff; border: 1px solid #e5e7eb; border-radius: 10px; padding: 10px 16px; min-width: 140px; }
  .card .label { color: #6b7280; font-size: 12px; }
  .card .value { font-size: 20px; font-weight: 600; font-variant-numeric: tabular-nums; }
  .scroll { overflow-x: auto; }
  table { width: 100%; border-collapse: collapse; background: #ffffff; border: 1px solid #e5e7eb; }
  .budget table { border: none; margin-top: 8px; }
  th { text-align: left; font-size: 12px; color: #6b7280; font-weight: 600; padding: 8px 12px; background: #f3f4f6; }
  td { padding: 7px 12px; border-top: 1px solid #f0f1f3; vertical-align: top; }
  .num { text-align: right; white-space: nowrap; font-variant-numeric: tabular-nums; }
  tr.done td { color: #6b7280; }
  footer { color: #9ca3af; font-size: 12px; margin-top: 28px; }
</style></head>
<body><main>
{% macro gauge(g, fmt) -%}
  {% set cls = 'over' if g.percent >= 100 else ('warn' if g.percent >= 80 else '') %}
  <div class="line"><span>{{ t.of.format(used=fmt(g.used), budget=fmt(g.budget)) }} · {{ g.percent }}{{ ' %' if lang == 'fr' else '%' }}</span>
    <span class="{{ 'over-text' if g.left < 0 else 'muted' }}">{{ t.over.format(over=fmt(-g.left)) if g.left < 0 else t.left.format(left=fmt(g.left)) }}</span></div>
  <div class="bar"><div class="fill {{ cls }}" style="width: {{ [g.percent, 100] | min }}%"></div></div>
{%- endmacro %}
  <div class="ws">{{ workspace }}</div>
  <h1>{{ name }}</h1>
  {# Le nom proposé par l'app (« Suivi de budget · Acme ») dit déjà tout. #}
  {% if client not in name %}<div class="muted">{{ client }} · {{ t.title_time if time_only else t.title }}</div>{% endif %}
  {% if not pdf %}<a class="pdf" href="?format=pdf">{{ t.pdf }}</a>{% endif %}

  {% if time_only %}
  {% if months|length > 1 %}
  <h2>{{ t.months }}</h2>
  <div class="scroll"><table>
    <tr><th>{{ t.month_col }}</th><th class="num">{{ t.billed }}</th>{% if amounts %}<th class="num">{{ t.amount }}</th>{% endif %}</tr>
    {% for m in months %}
    <tr><td>{{ month(m.month) }}{% if m.current %} <span class="note">({{ t.current }})</span>{% endif %}</td>
      <td class="num">{{ h(m.used) }}</td>{% if amounts %}<td class="num">{{ money(m.amount) }}</td>{% endif %}</tr>
    {% endfor %}
  </table></div>
  {% endif %}
  {% else %}
  <h2>{{ t.budgets }}</h2>
  {% if not budgets %}<p class="muted">{{ t.no_budget }}</p>{% endif %}
  {% for b in budgets %}
  <div class="budget">
    <h3>{{ b.name }}</h3>
    {% if b.mode == 'prepaid' %}
      <div class="mode">{{ t.prepaid }}</div>
      {% if b.gauge %}{{ gauge(b.gauge, h) }}{% else %}<div class="muted">{{ t.no_credit }}</div>{% endif %}
      {% if b.credits %}
      <table>
        <tr><th>{{ t.credits }}</th><th class="num">{{ t.hours }}</th>{% if amounts %}<th class="num">{{ t.price }}</th>{% endif %}</tr>
        {% for c in b.credits %}
        <tr><td>{{ day(c.credited_on) }}</td><td class="num">{{ h(c.seconds) }}</td>
          {% if amounts %}<td class="num">{{ money(c.amount_cents) if c.amount_cents is not none else '' }}</td>{% endif %}</tr>
        {% endfor %}
      </table>
      {% endif %}
    {% else %}
      <div class="mode">{{ t.month.format(month=month(b.month)) if b.mode == 'month' else t.total }}</div>
      {% if b.hours %}<div class="note">{{ t.hours }}</div>{{ gauge(b.hours, h) }}{% endif %}
      {% if b.money and amounts %}<div class="note">{{ t.amount }}</div>{{ gauge(b.money, money) }}{% endif %}
      {% if b.history %}
      <table>
        <tr><th>{{ t.history }}</th>{% if b.hours %}<th class="num">{{ t.hours }}</th>{% endif %}
          {% if b.money and amounts %}<th class="num">{{ t.amount }}</th>{% endif %}</tr>
        {% for m in b.history %}
        <tr><td>{{ month(m.month) }}</td>
          {% if b.hours %}<td class="num">{{ t.of.format(used=h(m.used), budget=h(m.hours.budget)) }}</td>{% endif %}
          {% if b.money and amounts %}<td class="num">{{ t.of.format(used=money(m.amount), budget=money(m.money.budget)) }}</td>{% endif %}</tr>
        {% endfor %}
      </table>
      {% endif %}
    {% endif %}
  </div>
  {% endfor %}
  {% endif %}

  {% if tickets %}
  {% set has_due = tickets | selectattr('due') | list %}
  {% set has_estimate = tickets | selectattr('estimate') | list %}
  <h2>{{ t.tickets }}</h2>
  <div class="scroll"><table>
    <tr><th>{{ t.ticket }}</th><th>{{ t.project }}</th>{% if has_due %}<th>{{ t.due }}</th>{% endif %}{% if has_estimate %}<th class="num">{{ t.estimate }}</th>{% endif %}<th class="num">{{ t.in_period }}</th><th class="num">{{ t.consumed }}</th></tr>
    {% for k in tickets %}
    <tr class="{{ 'done' if k.done else '' }}">
      <td>{% if k.key %}{% if k.url %}<a href="{{ k.url }}" rel="noopener noreferrer">{{ k.key }}</a>{% else %}{{ k.key }}{% endif %} · {% endif %}{{ k.name }}{% if k.done %} <span class="note">({{ t.done }})</span>{% endif %}</td>
      <td>{{ k.project }}</td>
      {% if has_due %}<td class="{{ 'over-text' if k.late else '' }}" style="white-space: nowrap">{{ day(k.due) if k.due else '' }}{% if k.late %} · {{ t.late }}{% endif %}</td>{% endif %}
      {% if has_estimate %}<td class="num">{{ h(k.estimate) if k.estimate else '' }}</td>{% endif %}
      <td class="num">{{ h(k.period) }}</td>
      <td class="num {{ 'over-text' if k.percent is not none and k.percent >= 100 else '' }}">{{ h(k.used) }}{% if k.percent is not none %} · {{ k.percent }}{{ ' %' if lang == 'fr' else '%' }}{% endif %}</td>
    </tr>
    {% endfor %}
  </table></div>
  {% endif %}

  <h2>{{ t.in_period }}</h2>
  <div class="muted">{{ period }}</div>
  <div class="cards">
    <div class="card"><div class="label">{{ t.billed }}</div><div class="value">{{ h(period_seconds) }}</div></div>
    {% if amounts %}<div class="card"><div class="label">{{ t.amount }}</div><div class="value">{{ money(period_cents) }}</div></div>{% endif %}
    {% if offered_seconds %}<div class="card"><div class="label">{{ t.offered }}</div><div class="value">{{ h(offered_seconds) }}</div></div>{% endif %}
  </div>

  {% if detail is not none %}
  <h2>{{ t.detail }}</h2>
  {% if not detail %}<p class="muted">{{ t.no_entries }}</p>{% else %}
  <div class="scroll"><table>
    <tr><th>{{ t.date }}</th><th>{{ t.project }}</th><th>{{ t.description }}</th><th class="num">{{ t.duration }}</th>
      {% if amounts %}<th class="num">{{ t.amount }}</th>{% endif %}</tr>
    {% for r in detail %}
    <tr><td style="white-space: nowrap">{{ entry_day(r.start_at) }}</td>
      <td>{{ r.project_name or '' }}{% if r.task_name %} › {{ r.task_name }}{% endif %}{% if r.subtask_name %} › {{ r.subtask_name }}{% endif %}</td>
      <td>{{ r.description }}</td><td class="num">{{ hm(r.duration_seconds or 0) }}{% if not r.billable and not amounts %} <span class="note">({{ t.offered_short }})</span>{% endif %}</td>
      {% if amounts %}<td class="num">{% if r.billable %}{{ entry_money(r) }}{% else %}<span class="note">{{ t.offered_short }}</span>{% endif %}</td>{% endif %}</tr>
    {% endfor %}
  </table></div>
  {% endif %}
  {% endif %}

  <footer>{{ t.billable_only }}{% if rule %} {{ rule }}{% endif %}{% if offered_seconds is not none %} {{ t.offered_note }}{% endif %}<br>{{ footer }}</footer>
</main></body></html>
"""
