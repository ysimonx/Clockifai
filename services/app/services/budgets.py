"""Consommation des budgets (plans/24-suivi-de-budget.md, décision 4), comme `budgetUsage` de l'app
(`app/lib/features/projects/budget_watch.dart`, mêmes cas de test).

Consommé = temps facturable retenu : les entrées terminées et facturables, durées selon la règle du workspace
(`billing_time.apply_rule` : arrondi au plus proche, ou minimum par séance, par personne et par client, plan 22),
montant au taux de l'entrée, sinon du projet, sinon du membre. Contrairement à la facture, deux sessions d'un même
agent sur un même ticket comptent chacune (cas rare). Un forfait mensuel (`budget_period = 'month'`) ne compte que les
entrées commencées pendant le mois en cours ; un carnet d'heures (`prepaid`) se compare à la somme de ses recharges.
Partagé par les alertes (`budget_alerts.py`) et la page « Suivi de budget » d'un client.
"""

from __future__ import annotations

import math
from collections import defaultdict
from collections.abc import Iterable
from dataclasses import dataclass
from datetime import datetime, tzinfo

from .billing_time import apply_rule

# Entrées terminées et facturables d'un workspace, avec le client de leur projet (séances du minimum) et leur taux.
_ENTRIES = """
    select te.id::text as id, te.user_id::text as user_id, te.project_id::text as project_id,
           te.task_id::text as task_id, p.client_id::text as client_id, te.start_at, te.end_at, te.billable,
           te.duration_seconds,
           coalesce(te.hourly_rate_cents, p.hourly_rate_cents, wm.hourly_rate_cents, 0) as rate_cents
      from public.time_entries te
      left join public.projects p on p.id = te.project_id
      left join public.workspace_members wm on wm.workspace_id = te.workspace_id and wm.user_id = te.user_id
     where te.workspace_id = %s and te.deleted_at is null and te.end_at is not null and te.billable
"""


@dataclass(frozen=True)
class Usage:
    # Par projet : secondes retenues et montant en centimes, dans la fenêtre de son budget.
    projects: dict[str | None, tuple[int, int]]
    # Par tâche, depuis le début, sans ses sous-tâches.
    tasks: dict[str, int]


def billable_entries(conn, workspace_id: str, *, minutes: int, mode: str | None,
                     client_id: str | None = None) -> list[dict]:
    """Les entrées du workspace qui consomment un budget, durées déjà retenues ; [client_id] : celles d'un client (les
    séances du minimum se forment par personne et par client : le résultat est le même pour ses entrées)."""
    sql, params = _ENTRIES, [workspace_id]
    if client_id:
        sql += " and p.client_id = %s"
        params.append(client_id)
    rows = [dict(r) for r in conn.execute(sql, params).fetchall()]
    apply_rule(rows, minutes, mode)
    return rows


def month_bounds(now: datetime, tz: tzinfo) -> tuple[datetime, datetime, str]:
    """Début et fin du mois civil de [now] dans le fuseau [tz], et sa clé `yyyy-MM`."""
    local = now.astimezone(tz)
    start = datetime(local.year, local.month, 1, tzinfo=tz)
    end = datetime(local.year + (local.month == 12), local.month % 12 + 1, 1, tzinfo=tz)
    return start, end, f"{local.year:04d}-{local.month:02d}"


def _round(value: float) -> int:
    """Au plus proche, la moitié vers le haut (comme `round()` de Dart pour un montant positif)."""
    return math.floor(value + 0.5)


def consumption(rows: Iterable[dict], periods: dict[str, str], month: tuple[datetime, datetime]) -> Usage:
    """Consommé de chaque projet et de chaque tâche. [periods] : le mode du budget de chaque projet (`month` limite
    le projet à [month], début compris, fin exclue) ; [rows] : `billable_entries`."""
    seconds: dict[str | None, int] = defaultdict(int)
    amounts: dict[str | None, float] = defaultdict(float)
    tasks: dict[str, int] = defaultdict(int)
    start, end = month
    for r in rows:
        s = r["duration_seconds"] or 0
        if r["task_id"]:
            tasks[r["task_id"]] += s
        project = r["project_id"]
        if periods.get(project) == "month" and not start <= r["start_at"] < end:
            continue
        seconds[project] += s
        amounts[project] += s / 3600 * (r["rate_cents"] or 0)
    return Usage({p: (seconds[p], _round(amounts[p])) for p in seconds}, dict(tasks))


def task_used(usage: Usage, task_id: str, children: Iterable[str] = ()) -> int:
    """Consommé d'une tâche, sous-tâches comprises (plan 16)."""
    return usage.tasks.get(task_id, 0) + sum(usage.tasks.get(c, 0) for c in children)
