"""Page « Suivi de budget » d'un client (plans/24-suivi-de-budget.md, lot 2) : calculs et rendu, sans base."""

from __future__ import annotations

from datetime import UTC, date, datetime, timedelta
from zoneinfo import ZoneInfo

from flask import Flask

from app.services.budgets import consumption
from app.services.client_budgets import (
    budget_lines,
    compose_email,
    hours,
    month_lines,
    render,
    ticket_lines,
)

PARIS = ZoneInfo("Europe/Paris")
NOW = datetime(2026, 12, 8, 10, tzinfo=UTC)


def _row(project: str, start: datetime, minutes: int, *, task: str | None = None, rate: int = 9000) -> dict:
    return {"id": f"{project}-{start.isoformat()}", "user_id": "u", "project_id": project, "task_id": task,
            "client_id": "acme", "start_at": start, "end_at": start + timedelta(minutes=minutes), "billable": True,
            "duration_seconds": minutes * 60, "rate_cents": rate}


def _project(pid: str, period: str, hours_: int | None = None, cents: int | None = None) -> dict:
    return {"id": pid, "name": pid.capitalize(), "budget_period": period, "budget_hours": hours_,
            "budget_amount_cents": cents}


ROWS = [
    _row("appli", datetime(2026, 9, 1, 8, tzinfo=UTC), 600),
    _row("maintenance", datetime(2026, 10, 31, 23, 30, tzinfo=UTC), 120),  # 1er novembre à Paris
    _row("maintenance", datetime(2026, 12, 2, 8, tzinfo=UTC), 450, task="maj"),
    _row("carnet", datetime(2026, 11, 3, 8, tzinfo=UTC), 330),
]


def test_budget_lines_by_mode():
    projects = [_project("appli", "total", 40, 400_000), _project("maintenance", "month", 10),
                _project("carnet", "prepaid"), _project("regie", "total")]
    credits = [{"project_id": "carnet", "credited_on": date(2026, 9, 1), "seconds": 5 * 3600, "amount_cents": 45_000}]
    lines = {b["name"]: b for b in budget_lines(projects, credits, ROWS, PARIS, NOW)}
    assert set(lines) == {"Appli", "Maintenance", "Carnet"}, "un projet sans budget n'est pas montré"
    assert lines["Appli"]["hours"] == {"used": 10 * 3600, "budget": 40 * 3600, "percent": 25, "left": 30 * 3600}
    assert lines["Appli"]["money"]["used"] == 90_000
    maint = lines["Maintenance"]
    assert maint["month"] == date(2026, 12, 1) and maint["hours"]["used"] == 450 * 60
    assert [(h["month"], h["used"]) for h in maint["history"][:2]] == [(date(2026, 11, 1), 7200), (date(2026, 10, 1), 0)]
    assert len(maint["history"]) == 6
    carnet = lines["Carnet"]
    assert (carnet["bought"], carnet["used"], carnet["gauge"]["left"]) == (5 * 3600, 330 * 60, -1800)


def test_tickets_open_and_done_in_the_period():
    def task(name: str, tid: str | None = None, **kw) -> dict:
        return {"id": tid or name, "project_id": "maintenance", "project_name": "Maintenance", "name": name, "number": None,
                "ticket_key": None, "ticket_url": None, "estimate_seconds": None, "status": "active",
                "updated_at": NOW, "children": [], **kw}

    tasks = [
        task("ENG-7 · Export", ticket_key="ENG-7", ticket_url="https://linear.app/acme/issue/ENG-7"),
        task("Mises à jour", "maj", number=42, estimate_seconds=10 * 3600, children=["sous"]),
        task("Vieux", status="done", number=3, updated_at=datetime(2026, 10, 2, tzinfo=UTC)),
        task("Fini", status="done", number=4, estimate_seconds=3600),
    ]
    usage = consumption(ROWS + [_row("maintenance", datetime(2026, 12, 3, 8, tzinfo=UTC), 90, task="sous")], {},
                        (NOW, NOW))
    lines = ticket_lines(tasks, usage, "CLK", date(2026, 12, 1), date(2026, 12, 31), PARIS)
    assert [(k["key"], k["name"], k["done"]) for k in lines] == [
        ("CLK-42", "Mises à jour", False), ("ENG-7", "Export", False), ("CLK-4", "Fini", True)]
    assert (lines[0]["used"], lines[0]["percent"]) == (450 * 60 + 90 * 60, 90)
    assert all(k["due"] is None and not k["late"] for k in lines)


def test_ticket_due_dates_and_lateness():
    def task(name: str, **kw) -> dict:
        return {"id": name, "project_id": "p", "project_name": "Appli", "name": name, "number": 1, "ticket_key": None,
                "ticket_url": None, "estimate_seconds": 3600, "status": "active", "updated_at": NOW, "children": [], **kw}

    tasks = [task("Passée", due_on=date(2026, 12, 7)), task("Du jour", due_on=date(2026, 12, 8)),
             task("Finie en retard", due_on=date(2026, 12, 1), status="done"), task("Sans échéance")]
    lines = ticket_lines(tasks, consumption([], {}, (NOW, NOW)), "CLK", date(2026, 12, 1), date(2026, 12, 31), PARIS,
                         today=date(2026, 12, 8))
    late = {k["name"]: (k["due"], k["late"]) for k in lines}
    assert late == {"Passée": (date(2026, 12, 7), True), "Du jour": (date(2026, 12, 8), False),
                    "Finie en retard": (date(2026, 12, 1), False), "Sans échéance": (None, False)}


def _render(**kw) -> str:
    report = {"name": "Suivi Acme", "show_amounts": kw.pop("amounts", True)}
    projects = [_project("appli", "total", 40, 400_000), _project("carnet", "prepaid")]
    credits = [{"project_id": "carnet", "credited_on": date(2026, 9, 1), "seconds": 5 * 3600, "amount_cents": 45_000}]
    detail = kw.pop("detail", None)
    if kw.pop("time_only", False):
        projects, credits = [_project("regie", "total")], []
        report["name"] = "Suivi du temps passé · Acme"
        kw["months"] = month_lines(ROWS, PARIS, NOW)
    with Flask(__name__).app_context():
        return render(report, workspace="Studio", client="Acme", currency="EUR", lang="fr", tz=PARIS, now=NOW,
                  start=date(2026, 12, 1), end=date(2026, 12, 31),
                  budgets=budget_lines(projects, credits, ROWS, PARIS, NOW), tickets=kw.pop("tickets", []),
                  period_rows=ROWS[2:3],
                  detail=detail, rounding_minutes=15, rounding_mode="minimum", **kw)


def test_render_without_detail_shows_no_description_nor_person():
    html = _render()
    assert 'name="robots" content="noindex, nofollow"' in html
    assert "Suivi Acme" in html and "Acme · Suivi de budget" not in html, "le nom contient déjà le client"
    assert "10 h sur 40 h · 25 %" in html and "reste 30 h" in html
    assert "dépassé de 0,5 h" in html, "carnet : 5 h 30 sur 5 h"
    assert "450,00\xa0€" in html, "prix de la recharge"
    assert "Détail des entrées" not in html
    assert "Seul le temps facturable compte." in html and "au moins 15 min" in html


def test_render_hides_amounts_and_shows_the_detail_on_request():
    entry = {"start_at": datetime(2026, 12, 2, 8, tzinfo=UTC), "project_name": "Maintenance", "task_name": "MAJ",
             "subtask_name": None, "description": "Mise à jour de Django", "duration_seconds": 450 * 60,
             "billable": True, "hourly_rate_cents": 9000, "user_name": "Alex"}
    html = _render(amounts=False, detail=[entry])
    assert "Mise à jour de Django" in html and "7:30" in html
    assert "Alex" not in html, "aucun nom de personne"
    assert "€" not in html


def test_render_shows_due_dates_only_when_a_ticket_has_one():
    def line(name: str, due: date | None, late: bool) -> dict:
        return {"key": "CLK-1", "url": None, "name": name, "project": "Appli", "done": False, "estimate": 3600,
                "used": 1800, "percent": 50, "due": due, "late": late}

    html = _render(tickets=[line("Export", date(2026, 12, 4), True), line("Import", None, False)])
    assert "<th>Échéance</th>" in html and "4 déc. 2026 · en retard" in html
    assert "<th>Échéance</th>" not in _render(tickets=[line("Import", None, False)])


def test_email_lines():
    budgets = budget_lines([_project("maintenance", "month", 10), _project("carnet", "prepaid")],
                           [{"project_id": "carnet", "credited_on": date(2026, 9, 1), "seconds": 5 * 3600,
                             "amount_cents": None}], ROWS, PARIS, NOW)
    subject, text = compose_email({"name": "Suivi Acme", "show_amounts": True}, budgets, workspace="Studio",
                                  currency="EUR", lang="fr", creator="Alex", now=NOW, tz=PARIS,
                                  public_url="https://c.example.fr/api/reports/public/x")
    assert subject == "Clockifai · Suivi Acme · 8 déc. 2026"
    assert "- Maintenance : Forfait mensuel · décembre 2026, 7,5 h sur 10 h (75 %, reste 2,5 h)" in text
    assert "- Carnet : Carnet d'heures, 5,5 h sur 5 h (110 %, dépassé de 0,5 h)" in text
    assert "https://c.example.fr/api/reports/public/x" in text


def test_hours_format():
    assert hours(12 * 3600 + 1800, "fr") == "12,5 h"
    assert hours(1234 * 3600, "fr") == "1 234 h"
    assert hours(-1800, "en") == "-0.5 h"


def test_month_lines_for_a_client_billed_by_time_spent():
    months = month_lines(ROWS, PARIS, NOW)
    assert [(m["month"], m["used"], m["amount"]) for m in months] == [
        (date(2026, 12, 1), 450 * 60, 67_500),
        (date(2026, 11, 1), (120 + 330) * 60, 67_500),  # 23:30 UTC le 31 octobre : le 1er novembre à Paris
        (date(2026, 10, 1), 0, 0),
        (date(2026, 9, 1), 600 * 60, 90_000),
    ], "le mois en cours puis les précédents, sans les mois vides d'avant la première entrée"
    assert month_lines([], PARIS, NOW) == [{"month": date(2026, 12, 1), "used": 0, "amount": 0}]


def test_render_for_a_client_billed_by_time_spent():
    def line(estimate: int | None) -> dict:
        return {"key": "GT-4", "url": None, "name": "Export", "project": "Régie", "done": False, "estimate": estimate,
                "used": 1800, "percent": None, "due": None, "late": False}

    html = _render(time_only=True, tickets=[line(None)])
    assert "Temps passé par mois" in html and "Aucun projet budgété" not in html and "<h2>Budgets</h2>" not in html
    assert "décembre 2026 <span class=\"note\">(en cours)</span>" in html and "septembre 2026" in html
    assert "675,00\xa0€" in html
    assert "Estimation" not in html, "aucun ticket estimé : pas de colonne"
    assert "Suivi du temps passé Clockifai" in html
    assert "<th class=\"num\">Estimation</th>" in _render(time_only=True, tickets=[line(3600)])


def test_email_for_a_client_billed_by_time_spent():
    months = month_lines(ROWS, PARIS, NOW)
    _subject, text = compose_email({"name": "Suivi du temps passé · Acme", "show_amounts": True}, [], months=months,
                                   workspace="Studio", currency="EUR", lang="fr", creator="Alex", now=NOW, tz=PARIS,
                                   public_url=None)
    assert "Voici le suivi du temps passé « Suivi du temps passé · Acme »" in text
    assert "- décembre 2026 (en cours) : 7,5 h, 675,00\xa0€" in text
    assert "- novembre 2026 : 7,5 h, 675,00\xa0€" in text and "octobre" not in text
    _subject, text = compose_email({"name": "Suivi", "show_amounts": False}, [], months=months, workspace="Studio",
                                   currency="EUR", lang="fr", creator="Alex", now=NOW, tz=PARIS, public_url=None)
    assert "- décembre 2026 (en cours) : 7,5 h\n" in text and "€" not in text
