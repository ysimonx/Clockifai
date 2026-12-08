"""Consommation des budgets (plans/24-suivi-de-budget.md, lot 1) : mêmes cas que `app/test/budget_watch_test.dart`."""

from __future__ import annotations

from datetime import UTC, datetime, timedelta
from zoneinfo import ZoneInfo

from app.services.billing_time import apply_rule
from app.services.budget_alerts import alerts_for
from app.services.budgets import Usage, consumption, month_bounds, task_used

DECEMBER = (datetime(2026, 12, 1, tzinfo=UTC), datetime(2027, 1, 1, tzinfo=UTC))


def _row(project: str, start: datetime, minutes: int, *, task: str | None = None, rate: int = 0,
         client: str | None = None, user: str = "u1") -> dict:
    return {"id": f"{project}-{start.isoformat()}", "user_id": user, "project_id": project, "task_id": task,
            "client_id": client, "start_at": start, "end_at": start + timedelta(minutes=minutes), "billable": True,
            "duration_seconds": minutes * 60, "rate_cents": rate}


def test_time_and_amount_at_the_rate_of_each_entry():
    day = datetime(2026, 10, 1, 8, tzinfo=UTC)
    rows = [_row("regie", day, 120, rate=8000), _row("regie", day, 60, rate=10000),
            _row("forfait", day, 120, task="montage", rate=5000)]
    usage = consumption(rows, {}, DECEMBER)
    assert usage.projects == {"regie": (3 * 3600, 26000), "forfait": (2 * 3600, 10000)}
    assert usage.tasks == {"montage": 2 * 3600}


def test_minimum_per_session_per_person_and_client():
    day = datetime(2026, 10, 1, 8, tzinfo=UTC)
    rows = [_row("a", day, 10, client="acme"), _row("b", day + timedelta(minutes=20), 10, client="acme"),
            _row("c", day + timedelta(minutes=25), 10, client="autre")]
    apply_rule(rows, 60, "minimum")
    usage = consumption(rows, {}, DECEMBER)
    assert {p: s for p, (s, _) in usage.projects.items()} == {"a": 50 * 60, "b": 10 * 60, "c": 60 * 60}


def test_monthly_retainer_counts_the_current_month_tasks_count_from_the_start():
    rows = [_row("maint", datetime(2026, 11, 15, 9, tzinfo=UTC), 240, task="maj"),
            _row("maint", datetime(2026, 12, 2, 9, tzinfo=UTC), 540, task="maj")]
    usage = consumption(rows, {"maint": "month"}, DECEMBER)
    assert usage.projects["maint"][0] == 9 * 3600
    assert usage.tasks["maj"] == 13 * 3600
    assert consumption(rows, {"maint": "total"}, DECEMBER).projects["maint"][0] == 13 * 3600


def test_month_bounds_in_the_owner_time_zone():
    paris = ZoneInfo("Europe/Paris")
    start, end, key = month_bounds(datetime(2026, 12, 31, 23, 30, tzinfo=UTC), paris)
    assert key == "2027-01"
    assert start == datetime(2027, 1, 1, tzinfo=paris) and end == datetime(2027, 2, 1, tzinfo=paris)
    assert month_bounds(datetime(2026, 12, 31, 22, 30, tzinfo=UTC), paris)[2] == "2026-12"


def test_alerts_by_mode():
    projects = [
        {"target_id": "env", "name": "Enveloppe", "budget_period": "total", "budget_hours": 10,
         "budget_amount_cents": None, "credit_seconds": 0},
        {"target_id": "maint", "name": "Maintenance", "budget_period": "month", "budget_hours": 10,
         "budget_amount_cents": 100_000, "credit_seconds": 0},
        # Carnet : le champ heures ne sert pas ; sans recharge, pas de jauge.
        {"target_id": "carnet", "name": "Carnet", "budget_period": "prepaid", "budget_hours": 100,
         "budget_amount_cents": None, "credit_seconds": 8 * 3600},
        {"target_id": "vide", "name": "Vide", "budget_period": "prepaid", "budget_hours": None,
         "budget_amount_cents": None, "credit_seconds": 0},
    ]
    tasks = [{"target_id": "montage", "name": "Montage", "project_name": "Enveloppe", "estimate_seconds": 4 * 3600,
              "children": ["niveau"]}]
    usage = Usage({"env": (3600, 0), "maint": (9 * 3600, 90_000), "carnet": (9 * 3600, 0), "vide": (3600, 0)},
                  {"montage": 7200, "niveau": 5400})
    alerts = alerts_for("w", projects, tasks, usage, "2026-12")
    assert [(a.target_id, a.metric, a.used, a.budget, a.period) for a in alerts] == [
        ("env", "hours", 3600, 10 * 3600, ""),
        ("maint", "hours", 9 * 3600, 10 * 3600, "2026-12"),
        ("maint", "amount", 90_000, 100_000, "2026-12"),
        ("carnet", "prepaid", 9 * 3600, 8 * 3600, ""),
        ("montage", "estimate", 3 * 3600 + 1800, 4 * 3600, ""),
    ]
    assert task_used(usage, "montage", ["niveau"]) == 3 * 3600 + 1800
