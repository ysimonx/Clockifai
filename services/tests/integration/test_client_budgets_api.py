"""Page « Suivi de budget » d'un client (plans/24-suivi-de-budget.md, lot 2) contre la pile Docker : un rapport
enregistré de type `budget`, son lien public (HTML et PDF), sa révocation et son envoi planifié."""

from __future__ import annotations

import uuid
from datetime import datetime, time, timedelta
from zoneinfo import ZoneInfo

import psycopg
import pytest
from flask import Flask
from psycopg.rows import dict_row

from app.services import shared_reports

from .test_backend import ENV, SERVICES, _call, iso, rest, signup

DSN = (f"postgresql://postgres.{ENV.get('POOLER_TENANT_ID', '')}:{ENV.get('POSTGRES_PASSWORD', '')}"
       f"@localhost:{ENV.get('POSTGRES_PORT', '5432')}/postgres")

pytestmark = pytest.mark.skipif(__import__("os").environ.get("INTEGRATION") != "1", reason="INTEGRATION=1 requis")

PARIS = ZoneInfo("Europe/Paris")


def api(method: str, path: str, token: str | None, body=None):
    return _call(method, f"{SERVICES}{path}", token, body)


@pytest.fixture(scope="module")
def studio():
    boss_t, boss = signup("studio")
    _, rows = rest("GET", f"workspace_members?user_id=eq.{boss}&select=workspace_id", boss_t)
    wid = rows[0]["workspace_id"]
    dev_t, dev = signup("dev")
    assert rest("POST", "workspace_members", boss_t,
                {"workspace_id": wid, "user_id": dev, "role": "member", "display_name": "Dev Secret"})[0] == 201
    client = str(uuid.uuid4())
    assert rest("POST", "clients", boss_t, {"id": client, "workspace_id": wid, "name": "Acme"})[0] == 201
    monthly, prepaid, other = str(uuid.uuid4()), str(uuid.uuid4()), str(uuid.uuid4())
    for pid, name, extra in ((monthly, "Maintenance Acme", {"budget_period": "month", "budget_hours": 10}),
                             (prepaid, "Carnet Acme", {"budget_period": "prepaid"}),
                             (other, "Interne", {"budget_hours": 5})):
        assert rest("POST", "projects", boss_t, {"id": pid, "workspace_id": wid, "name": name, "hourly_rate_cents": 9000,
                                                 **({"client_id": client} if pid != other else {}), **extra})[0] == 201
    assert rest("POST", "budget_credits", boss_t, {"workspace_id": wid, "project_id": prepaid, "seconds": 5 * 3600,
                                                   "amount_cents": 45_000, "note": "Note interne"})[0] == 201
    task = str(uuid.uuid4())
    assert rest("POST", "tasks", boss_t, {"id": task, "workspace_id": wid, "project_id": monthly, "name": "ENG-7 · Export",
                                          "ticket_key": "ENG-7", "estimate_seconds": 4 * 3600})[0] == 201
    # Le 1er du mois à 8 h (Paris) : toujours dans le mois en cours et dans la période « ce mois-ci ».
    today = datetime.now(PARIS)
    start = datetime(today.year, today.month, 1, 8, tzinfo=PARIS)

    def work(project: str, hours: float, description: str, billable: bool = True, task_id: str | None = None,
             offset: float = 0) -> None:
        at = start + timedelta(hours=offset)
        assert rest("POST", "time_entries", dev_t, {
            "workspace_id": wid, "user_id": dev, "project_id": project, "task_id": task_id,
            "description": description, "start_at": iso(at), "end_at": iso(at + timedelta(hours=hours)),
            "billable": billable})[0] == 201

    work(monthly, 3, "Export des factures", task_id=task)
    work(monthly, 2, "Réunion offerte", billable=False, offset=3)
    work(prepaid, 6, "Migration Django", offset=5)
    work(other, 1, "Temps interne", offset=11)
    return {"wid": wid, "boss": boss_t, "dev": dev_t, "client": client}


def test_a_budget_report_needs_a_client_of_the_workspace(studio):
    body = {"workspace_id": studio["wid"], "name": "Suivi", "kind": "budget"}
    assert api("POST", "/api/reports/saved", studio["dev"], {**body, "filters": {"client_id": studio["client"]}})[0] == 403
    assert api("POST", "/api/reports/saved", studio["boss"], body)[0] == 400
    assert api("POST", "/api/reports/saved", studio["boss"], {**body, "filters": {"client_id": "none"}})[0] == 400
    assert api("POST", "/api/reports/saved", studio["boss"],
               {**body, "filters": {"client_id": str(uuid.uuid4())}})[0] == 400
    assert api("POST", "/api/reports/saved", studio["boss"], {**body, "kind": "autre"})[0] == 400


def test_public_budget_page(studio):
    wid, boss = studio["wid"], studio["boss"]
    status, rep = api("POST", "/api/reports/saved", boss, {
        "workspace_id": wid, "name": "Suivi Acme", "kind": "budget", "public": True,
        "filters": {"client_id": studio["client"], "project_id": str(uuid.uuid4())}})
    assert status == 201 and rep["kind"] == "budget", rep
    assert rep["filters"] == {"client_id": studio["client"]}, "un suivi ne garde que son client"

    status, page = api("GET", rep["public_path"], None)
    page = page.decode()
    assert status == 200 and "Suivi Acme" in page and "Maintenance Acme" in page
    assert "Maintenance Acme" in page and "3 h sur 10 h · 30 %" in page, "le temps non facturable ne compte pas"
    assert "Carnet Acme" in page and "6 h sur 5 h" in page and "dépassé de 1 h" in page
    assert "ENG-7" in page and "Export" in page
    assert "Interne" not in page, "seulement les projets du client"
    for secret in ("Export des factures", "Dev Secret", "Note interne", "Réunion offerte"):
        assert secret not in page, secret

    status, rep = api("PUT", f"/api/reports/saved/{rep['id']}", boss,
                      {"workspace_id": wid, "detailed": True, "show_amounts": False, "kind": "report"})
    assert status == 200 and rep["kind"] == "budget", "le type ne change pas"
    page = api("GET", rep["public_path"], None)[1].decode()
    assert "Export des factures" in page and "Migration Django" in page and "Réunion offerte" not in page
    assert "€" not in page and "Dev Secret" not in page

    status, pdf = api("GET", rep["public_path"] + "?format=pdf", None)
    assert status == 200 and pdf[:4] == b"%PDF"

    status, listed = api("GET", f"/api/reports/saved?workspace_id={wid}", boss)
    assert [(r["name"], r["kind"]) for r in listed["reports"]] == [("Suivi Acme", "budget")]

    status, closed = api("PUT", f"/api/reports/saved/{rep['id']}", boss, {"workspace_id": wid, "public": False})
    assert closed["public_path"] is None and api("GET", rep["public_path"], None)[0] == 404
    assert api("DELETE", f"/api/reports/saved/{rep['id']}?workspace_id={wid}", boss)[0] == 204


def test_scheduled_budget_email(studio):
    name = f"Suivi mensuel {uuid.uuid4().hex[:6]}"
    status, rep = api("POST", "/api/reports/saved", studio["boss"], {
        "workspace_id": studio["wid"], "name": name, "kind": "budget", "public": True, "schedule": "monthly",
        "recipients": ["direction@acme.example"], "filters": {"client_id": studio["client"]}})
    assert status == 201, rep
    today = datetime.now(PARIS).date()
    first = (today.replace(day=1) + timedelta(days=32)).replace(day=1)
    sent = []

    def fake_send(to, subject, text, attachments):
        if name in subject:
            sent.append((to, subject, text, attachments))
        return True

    with psycopg.connect(DSN, row_factory=dict_row) as conn, Flask(__name__).app_context():
        shared_reports.send_due_reports(conn, datetime.combine(first, time(9), PARIS), "https://clockifai.example.fr",
                                        fake_send, pdf=lambda html: b"%PDF " + html.encode())
    assert [m[0] for m in sent] == ["direction@acme.example"]
    _, _, text, [(filename, pdf, _)] = sent[0]
    assert "- Carnet Acme : Carnet d'heures, 6 h sur 5 h (120 %, dépassé de 1 h)" in text
    assert "https://clockifai.example.fr/api/reports/public/" in text
    assert "Carnet Acme" in pdf.decode() and filename.endswith(".pdf")
    assert api("DELETE", f"/api/reports/saved/{rep['id']}?workspace_id={studio['wid']}", studio["boss"])[0] == 204


def test_public_page_of_a_client_billed_by_time_spent(studio):
    wid, boss, dev = studio["wid"], studio["boss"], studio["dev"]
    client, project = str(uuid.uuid4()), str(uuid.uuid4())
    assert rest("POST", "clients", boss, {"id": client, "workspace_id": wid, "name": "Régie SA"})[0] == 201
    assert rest("POST", "projects", boss, {"id": project, "workspace_id": wid, "name": "Assistance Régie",
                                           "client_id": client, "hourly_rate_cents": 8000})[0] == 201
    task, old_task = str(uuid.uuid4()), str(uuid.uuid4())
    assert rest("POST", "tasks", boss, {"id": task, "workspace_id": wid, "project_id": project, "name": "RG-3 · Import",
                                        "ticket_key": "RG-3"})[0] == 201
    # Terminé (et modifié) aujourd'hui, mais son temps est du mois dernier : pas dans le suivi de ce mois-ci.
    assert rest("POST", "tasks", boss, {"id": old_task, "workspace_id": wid, "project_id": project,
                                        "name": "RG-1 · Reprise", "ticket_key": "RG-1", "status": "done"})[0] == 201
    today = datetime.now(PARIS)
    at = datetime(today.year, today.month, 1, 14, tzinfo=PARIS)
    last_month = (at.date() - timedelta(days=1)).replace(day=1)
    before = datetime.combine(last_month, time(14), PARIS)
    _, members = rest("GET", f"workspace_members?workspace_id=eq.{wid}&display_name=eq.Dev%20Secret&select=user_id", boss)
    for start, minutes, tid, text, billable in ((at, 150, task, "Import des contrats", True),
                                                (before, 60, old_task, "Reprise", True),
                                                (at + timedelta(hours=3), 45, task, "Coup de main offert", False)):
        assert rest("POST", "time_entries", dev, {
            "workspace_id": wid, "user_id": members[0]["user_id"], "project_id": project, "task_id": tid,
            "description": text, "start_at": iso(start), "end_at": iso(start + timedelta(minutes=minutes)),
            "billable": billable})[0] == 201

    status, rep = api("POST", "/api/reports/saved", boss, {
        "workspace_id": wid, "name": "Suivi du temps passé · Régie SA", "kind": "budget", "public": True,
        "filters": {"client_id": client}})
    assert status == 201, rep
    page = api("GET", rep["public_path"], None)[1].decode()
    assert "Aucun projet budgété" not in page and "<h2>Budgets</h2>" not in page
    assert "Temps passé par mois" not in page, "ce mois-ci : un seul mois, « Sur la période » le donne"
    assert "2,5 h" in page and "200,00" in page
    assert "RG-3" in page and "Estimation" not in page, "aucun ticket estimé : pas de colonne"
    assert "RG-1" not in page, "terminé, sans temps ce mois-ci"
    assert "offert" not in page and rep["show_offered"] is False, "temps offert : option décochée par défaut"
    assert "Import des contrats" not in page and "Dev Secret" not in page
    assert "Suivi du temps passé Clockifai" in page
    assert api("DELETE", f"/api/reports/saved/{rep['id']}?workspace_id={wid}", boss)[0] == 204

    status, rep = api("POST", "/api/reports/saved", boss, {
        "workspace_id": wid, "name": "Suivi du temps passé · Régie SA", "kind": "budget", "public": True,
        "period": "custom", "date_from": last_month.isoformat(), "date_to": today.date().isoformat(),
        "filters": {"client_id": client}})
    assert status == 201, rep
    page = api("GET", rep["public_path"], None)[1].decode()
    assert "Temps passé par mois" in page and "(en cours)" in page and "80,00" in page
    assert "RG-1" in page, "terminé, avec du temps dans la période"
    assert api("DELETE", f"/api/reports/saved/{rep['id']}?workspace_id={wid}", boss)[0] == 204

    # Temps offert (lot 5) : l'entrée non facturable, à part et sans montant.
    status, rep = api("POST", "/api/reports/saved", boss, {
        "workspace_id": wid, "name": "Suivi du temps passé · Régie SA", "kind": "budget", "public": True,
        "detailed": True, "show_offered": True, "filters": {"client_id": client}})
    assert status == 201 and rep["show_offered"] is True, rep
    page = api("GET", rep["public_path"], None)[1].decode()
    assert "Temps offert" in page and "0,8 h" in page and "Coup de main offert" in page
    assert '<span class="note">offert</span>' in page and "2,5 h" in page, "le temps facturé ne change pas"
    status, rep = api("PUT", f"/api/reports/saved/{rep['id']}?workspace_id={wid}", boss,
                      {"workspace_id": wid, "show_offered": False})
    assert status == 200 and rep["show_offered"] is False, rep
    page = api("GET", rep["public_path"], None)[1].decode()
    assert "Coup de main offert" not in page and "Temps offert" not in page
    assert api("DELETE", f"/api/reports/saved/{rep['id']}?workspace_id={wid}", boss)[0] == 204
