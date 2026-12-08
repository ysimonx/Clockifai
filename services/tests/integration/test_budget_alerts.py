"""Alertes de budget (plans/18-rapports-presence-alertes-partage.md, lot 2 ; plans/24-suivi-de-budget.md) contre la
pile Docker : seuils de 80 et 100 %, une seule fois chacun, réarmés par un budget relevé ; temps facturable
seulement ; budget en montant ; estimation d'une tâche avec ses sous-tâches ; forfait mensuel réarmé chaque mois ;
carnet d'heures réarmé par une recharge ; recharges réservées aux managers ; emails aux managers seulement."""

from __future__ import annotations

import uuid
from datetime import UTC, datetime, timedelta

import psycopg
import pytest
from psycopg.rows import dict_row

from app.services import budget_alerts

from .test_backend import ENV, iso, rest, signup

pytestmark = pytest.mark.skipif(__import__("os").environ.get("INTEGRATION") != "1", reason="INTEGRATION=1 requis")

DSN = (f"postgresql://postgres.{ENV.get('POOLER_TENANT_ID', '')}:{ENV.get('POSTGRES_PASSWORD', '')}"
       f"@localhost:{ENV.get('POSTGRES_PORT', '5432')}/postgres")


@pytest.fixture(scope="module")
def site():
    owner_t, owner = signup("conducteur")
    _, rows = rest("GET", f"workspace_members?user_id=eq.{owner}&select=workspace_id", owner_t)
    wid = rows[0]["workspace_id"]
    member_t, member = signup("compagnon")
    assert rest("POST", "workspace_members", owner_t,
                {"workspace_id": wid, "user_id": member, "role": "member", "display_name": "Compagnon"})[0] == 201
    project = str(uuid.uuid4())
    assert rest("POST", "projects", owner_t, {"id": project, "workspace_id": wid, "name": "Unité 4", "budget_hours": 10,
                                              "budget_amount_cents": 100_000, "hourly_rate_cents": 10_000})[0] == 201
    task, sub = str(uuid.uuid4()), str(uuid.uuid4())
    assert rest("POST", "tasks", owner_t, {"id": task, "workspace_id": wid, "project_id": project, "name": "Montage",
                                           "estimate_seconds": 4 * 3600})[0] == 201
    assert rest("POST", "tasks", owner_t, {"id": sub, "workspace_id": wid, "project_id": project, "name": "Niveau 3",
                                           "parent_id": task})[0] == 201
    clock = [datetime.now(UTC).replace(microsecond=0) - timedelta(days=20)]

    def work(hours: float, task_id: str | None = None, billable: bool = True) -> None:
        start = clock[0]
        clock[0] = start + timedelta(hours=hours)
        assert rest("POST", "time_entries", member_t, {
            "id": str(uuid.uuid4()), "workspace_id": wid, "user_id": member, "project_id": project, "task_id": task_id,
            "start_at": iso(start), "end_at": iso(clock[0]), "billable": billable})[0] == 201

    def work_on(project_id: str, start: datetime, hours: float) -> None:
        assert rest("POST", "time_entries", member_t, {
            "id": str(uuid.uuid4()), "workspace_id": wid, "user_id": member, "project_id": project_id,
            "start_at": iso(start), "end_at": iso(start + timedelta(hours=hours))})[0] == 201

    def new_project(name: str, **budget) -> str:
        pid = str(uuid.uuid4())
        assert rest("POST", "projects", owner_t, {"id": pid, "workspace_id": wid, "name": name, **budget})[0] == 201
        return pid

    return {"wid": wid, "owner_t": owner_t, "owner": owner, "member_t": member_t, "project": project, "task": task,
            "sub": sub, "work": work, "work_on": work_on, "new_project": new_project}


def _mine(conn, wid: str, project: str | None = None, now: datetime | None = None) -> list[tuple]:
    """Alertes nouvelles du workspace (ou d'un projet) : (métrique, nom, seuil), plus le mois s'il y en a un."""
    return sorted((a.metric, a.name, a.threshold, *([a.period] if a.period else []))
                  for a in budget_alerts.new_alerts(conn, now)
                  if a.workspace_id == wid and (project is None or a.target_id == project))


def test_thresholds_once_each_and_rearmed_by_a_bigger_budget(site):
    work = site["work"]
    with psycopg.connect(DSN, row_factory=dict_row) as conn:
        work(2, site["task"])
        work(1.5, site["sub"])
        work(4.5, billable=False)
        # Temps facturable seulement (plan 24) : 3 h 30 sur 10 h ; 350 € sur 1 000 € ; Montage : 3 h 30 sur 4 h
        # (sous-tâche comprise).
        assert _mine(conn, site["wid"]) == [("estimate", "Montage", 80)]
        assert _mine(conn, site["wid"]) == [], "une seule fois"

        work(4.5)  # 8 h ; 800 €
        assert _mine(conn, site["wid"]) == [("amount", "Unité 4", 80), ("hours", "Unité 4", 80)]
        work(3)  # 11 h ; 1 100 €
        assert _mine(conn, site["wid"]) == [("amount", "Unité 4", 100), ("hours", "Unité 4", 100)]

        assert rest("PATCH", f"projects?id=eq.{site['project']}", site["owner_t"], {"budget_hours": 13})[0] == 200
        assert _mine(conn, site["wid"]) == [("hours", "Unité 4", 80)], "budget relevé : l'alerte se réarme"

        # Une tâche finie ne déclenche plus rien (Montage passerait à 4 h 30 sur 4 h).
        assert rest("PATCH", f"tasks?id=eq.{site['task']}", site["owner_t"], {"status": "done"})[0] == 200
        work(1, site["task"])
        assert _mine(conn, site["wid"]) == []


def test_monthly_retainer_rearmed_each_month(site):
    project = site["new_project"]("Maintenance", budget_hours=10, budget_period="month")
    october, november = datetime(2026, 10, 20, 12, tzinfo=UTC), datetime(2026, 11, 20, 12, tzinfo=UTC)
    site["work_on"](project, datetime(2026, 10, 6, 8, tzinfo=UTC), 9)
    site["work_on"](project, datetime(2026, 11, 3, 8, tzinfo=UTC), 7)
    with psycopg.connect(DSN, row_factory=dict_row) as conn:
        assert _mine(conn, site["wid"], project, october) == [("hours", "Maintenance", 80, "2026-10")]
        # Novembre : 7 h sur 10 h, octobre ne compte plus.
        assert _mine(conn, site["wid"], project, november) == []
        site["work_on"](project, datetime(2026, 11, 4, 8, tzinfo=UTC), 1)
        assert _mine(conn, site["wid"], project, november) == [("hours", "Maintenance", 80, "2026-11")], "réarmée"
        assert _mine(conn, site["wid"], project, november) == []


def test_prepaid_hours_rearmed_by_a_top_up(site):
    project = site["new_project"]("Carnet", budget_hours=100, budget_period="prepaid")
    start = datetime.now(UTC).replace(microsecond=0) - timedelta(days=30)

    def top_up(hours: int) -> None:
        assert rest("POST", "budget_credits", site["owner_t"], {
            "workspace_id": site["wid"], "project_id": project, "seconds": hours * 3600,
            "amount_cents": hours * 9000})[0] == 201

    with psycopg.connect(DSN, row_factory=dict_row) as conn:
        site["work_on"](project, start, 4)
        assert _mine(conn, site["wid"], project) == [], "sans recharge, pas de jauge (le champ heures ne sert pas)"
        top_up(5)
        assert _mine(conn, site["wid"], project) == [("prepaid", "Carnet", 80)]
        site["work_on"](project, start + timedelta(hours=5), 1.5)
        assert _mine(conn, site["wid"], project) == [("prepaid", "Carnet", 100)]
        top_up(5)  # 5 h 30 sur 10 h
        assert _mine(conn, site["wid"], project) == []
        site["work_on"](project, start + timedelta(hours=7), 3)
        assert _mine(conn, site["wid"], project) == [("prepaid", "Carnet", 80)], "une recharge réarme"


def test_budget_credits_are_for_managers_only(site):
    project = site["new_project"]("Carnet privé", budget_period="prepaid")
    credit = {"workspace_id": site["wid"], "project_id": project, "seconds": 3600}
    assert rest("POST", "budget_credits", site["member_t"], credit)[0] in (401, 403)
    assert rest("POST", "budget_credits", site["owner_t"], credit)[0] == 201
    assert rest("GET", f"budget_credits?project_id=eq.{project}", site["member_t"])[1] == []
    assert len(rest("GET", f"budget_credits?project_id=eq.{project}", site["owner_t"])[1]) == 1
    other = site["new_project"]("Autre")
    status, _ = rest("PATCH", f"budget_credits?project_id=eq.{project}", site["owner_t"], {"project_id": other})
    assert status >= 400, "une recharge ne change pas de projet"


def test_emails_go_to_the_managers_only(site):
    alert = budget_alerts.Alert(workspace_id=site["wid"], target_id=site["project"], metric="hours", name="Unité 4",
                                project_name=None, used=9 * 3600, budget=10 * 3600, threshold=80)
    with psycopg.connect(DSN, row_factory=dict_row) as conn:
        owner_email = conn.execute("select email from auth.users where id = %s", (site["owner"],)).fetchone()["email"]
        mails = budget_alerts.messages(conn, [alert], "https://clockifai.example.fr")
    assert [m[0] for m in mails] == [owner_email]
    assert mails[0][1] == "Clockifai · Unité 4 : 90 % du budget en heures (9 h sur 10 h)"
