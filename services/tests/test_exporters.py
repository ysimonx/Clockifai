"""Exports Excel : colonne « Type » (humain ou agent) et usage IA des agents (plans/10-suivi-claude-code.md, D17)."""

from __future__ import annotations

import io
from datetime import UTC, date, datetime

from flask import Flask
from openpyxl import load_workbook

from app.services.exporters import build_xlsx, hm, member_kind_label, pdf_html, ticket_of


def _row(name: str, kind: str | None) -> dict:
    start = datetime(2026, 10, 24, 8, tzinfo=UTC)
    return {
        "user_name": name, "user_kind": kind, "client_name": None, "project_name": "Chantier", "task_name": None,
        "description": "", "tags": "", "start_at": start, "end_at": start.replace(hour=9),
        "duration_seconds": 3600, "billable": True, "hourly_rate_cents": 5000, "ai_tokens": None,
        "ai_cost_micros": None,
    }


def test_member_kind_label():
    assert member_kind_label({"user_kind": "agent"}) == "agent"
    assert member_kind_label({"user_kind": "human"}) == "humain"
    assert member_kind_label({"user_kind": None}) == "humain", "membre introuvable : une personne"


def test_xlsx_type_column():
    data = build_xlsx([_row("Yannick", "human"), _row("Claude · Yannick", "agent")], date(2026, 10, 1), date(2026, 10, 31))
    ws = load_workbook(io.BytesIO(data))["Détail"]
    header = [c.value for c in ws[3]]
    assert header[:2] == ["Utilisateur", "Type"]
    assert [(ws.cell(r, 1).value, ws.cell(r, 2).value) for r in (4, 5)] == [
        ("Yannick", "humain"), ("Claude · Yannick", "agent")]
    assert ws.cell(4, header.index("Début") + 1).is_date, "dates toujours au format date après le décalage"
    assert ws.cell(4, header.index("Montant") + 1).value == 50.0


def test_xlsx_subtask_column():
    """Plan 16 : la tâche de premier niveau, puis la sous-tâche."""
    row = dict(_row("Claude · Yannick", "agent"), task_name="Plan 16 · Sous-tâches", subtask_name="Migration")
    ws = load_workbook(io.BytesIO(build_xlsx([row], date(2026, 10, 1), date(2026, 10, 31))))["Détail"]
    header = [c.value for c in ws[3]]
    assert header[4:6] == ["Tâche", "Sous-tâche"]
    assert (ws.cell(4, 5).value, ws.cell(4, 6).value) == ("Plan 16 · Sous-tâches", "Migration")


def test_xlsx_ticket_column():
    """Plan 19 : l'adresse du ticket du client de la tâche, cliquable ; sa clé faute d'adresse."""
    url = "https://linear.app/acme/issue/ENG-123/formulaire"
    rows = [dict(_row("Yannick", "human"), task_name="ENG-123 · Formulaire", ticket_url=url, ticket_key="ENG-123"),
            dict(_row("Yannick", "human"), task_name="ENG-7", ticket_url=None, ticket_key="ENG-7"),
            _row("Yannick", "human")]
    ws = load_workbook(io.BytesIO(build_xlsx(rows, date(2026, 10, 1), date(2026, 10, 31))))["Détail"]
    header = [c.value for c in ws[3]]
    assert header[4:7] == ["Tâche", "Sous-tâche", "Ticket"]
    col = header.index("Ticket") + 1
    assert [ws.cell(r, col).value for r in (4, 5, 6)] == [url, "ENG-7", None]
    assert ws.cell(4, col).hyperlink.target == url and ws.cell(5, col).hyperlink is None
    assert ticket_of({"ticket_key": "ENG-7"}) == "ENG-7" and ticket_of({}) == ""


def test_xlsx_ai_usage_columns():
    claude = dict(_row("Claude · Yannick", "agent"), ai_tokens=1_234_567, ai_cost_micros=4_560_000)
    data = build_xlsx([_row("Yannick", "human"), claude], date(2026, 10, 1), date(2026, 10, 31))
    book = load_workbook(io.BytesIO(data))
    ws = book["Détail"]
    header = [c.value for c in ws[3]]
    tokens, cost = header.index("Tokens IA") + 1, header.index("Coût IA estimé (USD)") + 1
    assert [ws.cell(r, tokens).value for r in (4, 5)] == [None, 1_234_567]
    assert [ws.cell(r, cost).value for r in (4, 5)] == [None, 4.56]
    summary = book["Résumé"]
    assert [c.value for c in summary[1]][-1] == "Coût IA estimé (USD)"
    assert summary.cell(summary.max_row, 5).value == 4.56


def test_hm_like_the_app():
    """formatHm de l'app : minutes tronquées, jamais d'heures décimales."""
    assert [hm(s) for s in (0, 59, 3600, 16530, 36 * 3600 + 5 * 60, -5)] == ["0:00", "0:00", "1:00", "4:35", "36:05", "0:00"]


def test_pdf_durations_like_the_web():
    """4 h 35 min 30 s : « 4:35 » comme sur le web, plus « 4.59 » lu comme 5 h moins une minute."""
    rows = [dict(_row("Yannick", "human"), duration_seconds=2 * 3600 + 30 * 60 + 30),
            dict(_row("Yannick", "human"), duration_seconds=2 * 3600 + 5 * 60)]
    with Flask(__name__).app_context():
        page = pdf_html(rows, date(2026, 11, 1), date(2026, 11, 30))
    assert ">4:35<" in page and ">2:30<" in page and ">2:05<" in page
    assert "4.59" not in page and "Durée (h)" not in page
    assert "compte en entier pour chacun" in page, "chaque client est facturé pour lui-même"


def test_exports_state_the_rule():
    """Plan 22 : la règle appliquée en tête du PDF et en deuxième ligne du fichier Excel."""
    note = "Chaque séance de travail pour un client compte au moins 10 min, puis son temps réel."
    with Flask(__name__).app_context():
        assert note in pdf_html([_row("Yannick", "human")], date(2026, 11, 1), date(2026, 11, 30), note=note)
    ws = load_workbook(io.BytesIO(build_xlsx([_row("Yannick", "human")], date(2026, 11, 1), date(2026, 11, 30),
                                              note=note)))["Détail"]
    assert ws["A2"].value == note and ws.cell(3, 1).value == "Utilisateur"
