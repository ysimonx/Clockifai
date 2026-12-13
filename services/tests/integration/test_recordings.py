"""Enregistrements de réunions et d'appels (plans/26-enregistrements-plaud.md, lot 1), contre la pile Docker : envoi
par `plaud_oauth` avec un jeton, rangement par dossier, traces de la journée, entrée confirmée."""

from __future__ import annotations

import uuid
from datetime import UTC, datetime, timedelta
from urllib.parse import quote

import pytest

from .test_activity_api import SERVICE, _add_member, api
from .test_backend import iso, rest, signup

pytestmark = pytest.mark.skipif(__import__("os").environ.get("INTEGRATION") != "1", reason="INTEGRATION=1 requis")

T0 = datetime.now(UTC).replace(microsecond=0) - timedelta(hours=6)


def _rec(rid: str, minutes: int, length: int, title: str, folder: str) -> dict:
    return {"id": rid, "started_at": iso(T0 + timedelta(minutes=minutes)), "duration_seconds": length * 60,
            "title": title, "folder": folder}


@pytest.fixture(scope="module")
def studio():
    """« yannick » owner, avec un jeton de poste ; « marc » membre. Deux projets et une tâche ; un projet ailleurs."""
    owner_t, owner = signup("yannick")
    _, rows = rest("GET", "workspace_members?select=workspace_id", owner_t)
    wid = rows[0]["workspace_id"]
    marc_t, marc = signup("marc")
    _add_member(owner_t, wid, marc, "marc")
    status, token = api("POST", "/api/tokens", owner_t, {"workspace_id": wid, "name": "MacBook"})
    assert status == 201, token
    ids = {name: str(uuid.uuid4()) for name in ("fidwork", "prospection")}
    for name, pid in ids.items():
        assert rest("POST", "projects", owner_t, {"id": pid, "workspace_id": wid, "name": name.title()})[0] == 201
    task = str(uuid.uuid4())
    assert rest("POST", "tasks", owner_t, {"id": task, "workspace_id": wid, "project_id": ids["fidwork"],
                                           "name": "Réunions"})[0] == 201
    stranger_t, stranger = signup("ailleurs")
    _, rows = rest("GET", "workspace_members?select=workspace_id", stranger_t)
    elsewhere = str(uuid.uuid4())
    assert rest("POST", "projects", stranger_t, {"id": elsewhere, "workspace_id": rows[0]["workspace_id"],
                                                 "name": "Ailleurs"})[0] == 201
    return {"wid": wid, "owner_t": owner_t, "owner": owner, "marc_t": marc_t, "marc": marc, "token": token["token"],
            "task": task, "elsewhere": elsewhere, "stranger_t": stranger_t, **ids}


def _day(s: dict, token: str) -> list[dict]:
    period = f"workspace_id={s['wid']}&from={quote(iso(T0 - timedelta(hours=1)))}&to={quote(iso(T0 + timedelta(hours=8)))}"
    status, body = api("GET", f"/api/traces?{period}", token)
    assert status == 200, body
    return body["recordings"]


def test_recordings_are_sent_once_followed_and_traced_for_their_owner_only(studio):
    s = studio
    batch = [
        _rec("a1", 0, 45, "[Fidwork][2026-12-11][Déborah Joncour] Réunion de suivi", "Projets/Fidwork"),
        _rec("b2", 60, 20, "[Aqc][Hilaire Caillaut] Appel", "Prospection/Aqc"),
        _rec("c3", 120, 10, "2026-12-11 14:56:23", ""),
    ]
    status, body = api("POST", "/api/recordings", s["token"], {"source": "plaud", "recordings": batch})
    assert (status, body) == (200, {"created": 3, "updated": 0, "deleted": 0})
    # Renvoyé tel quel : rien ne change ; renommé et déplacé : mis à jour, jamais dédoublé.
    assert api("POST", "/api/recordings", s["token"], {"source": "plaud", "recordings": batch})[1] == {
        "created": 0, "updated": 0, "deleted": 0}
    batch[0]["title"] = "[Fidwork][2026-12-11][Déborah Joncour] Réunion financière"
    batch[1]["folder"] = "Prospection/Aqc/Appels"
    assert api("POST", "/api/recordings", s["token"], {"source": "plaud", "recordings": batch})[1] == {
        "created": 0, "updated": 2, "deleted": 0}

    day = _day(s, s["owner_t"])
    assert [(r["ref"], r["description"], r["folder"], r["project_id"]) for r in day] == [
        ("plaud:a1", "[Déborah Joncour] Réunion financière", "Projets/Fidwork", None),
        ("plaud:b2", "[Hilaire Caillaut] Appel", "Prospection/Aqc/Appels", None),
        ("plaud:c3", "2026-12-11 14:56:23", "", None),
    ]
    first = day[0]
    assert datetime.fromisoformat(first["end"]) - datetime.fromisoformat(first["start"]) == timedelta(minutes=45)
    assert first["source"] == "plaud" and first["title"].endswith("Réunion financière")
    # Un autre membre du workspace ne voit pas les enregistrements de Yannick.
    assert _day(s, s["marc_t"]) == []

    # Absents d'un envoi qui couvre leur date : marqués supprimés ; de retour : rétablis.
    since = iso(T0 - timedelta(minutes=5))
    assert api("POST", "/api/recordings", s["token"], {"source": "plaud", "since": since, "recordings": batch[:1]})[1] == {
        "created": 0, "updated": 0, "deleted": 2}
    assert [r["ref"] for r in _day(s, s["owner_t"])] == ["plaud:a1"]
    assert api("POST", "/api/recordings", s["token"], {"source": "plaud", "recordings": batch[1:2]})[1] == {
        "created": 0, "updated": 1, "deleted": 0}
    assert [r["ref"] for r in _day(s, s["owner_t"])] == ["plaud:a1", "plaud:b2"]


def test_folders_are_mapped_by_their_owner_most_precise_first(studio):
    s = studio
    folders = f"/api/recordings/folders?workspace_id={s['wid']}"
    # Correspondance donnée en minuscules : elle vaut pour « Projets/Fidwork ».
    status, body = api("PUT", "/api/recordings/folders", s["owner_t"], {
        "workspace_id": s["wid"], "source": "plaud", "folder": " projets/fidwork/ ", "project_id": s["fidwork"],
        "task_id": s["task"]})
    assert (status, body) == (200, {"source": "plaud", "folder": "projets/fidwork", "project_id": s["fidwork"],
                                    "task_id": s["task"]})
    assert api("PUT", "/api/recordings/folders", s["owner_t"], {
        "workspace_id": s["wid"], "source": "plaud", "folder": "Prospection", "project_id": s["prospection"]})[0] == 200
    by_ref = {r["ref"]: r for r in _day(s, s["owner_t"])}
    assert (by_ref["plaud:a1"]["project_id"], by_ref["plaud:a1"]["task_id"]) == (s["fidwork"], s["task"])
    assert (by_ref["plaud:b2"]["project_id"], by_ref["plaud:b2"]["task_id"]) == (s["prospection"], None)

    status, body = api("GET", folders, s["owner_t"])
    assert status == 200, body
    listed = {(f["folder"], f["recordings"], (f["mapping"] or {}).get("folder")) for f in body["folders"]}
    assert listed == {("Projets/Fidwork", 1, "projets/fidwork"), ("Prospection/Aqc/Appels", 1, "Prospection"),
                      ("Prospection", 0, "Prospection")}
    # Les correspondances sont celles de chacun.
    assert api("GET", f"/api/recordings/folders?workspace_id={s['wid']}", s["marc_t"])[1] == {"folders": []}

    # Même dossier à une autre casse : la correspondance est remplacée, pas doublée.
    assert api("PUT", "/api/recordings/folders", s["owner_t"], {
        "workspace_id": s["wid"], "source": "plaud", "folder": "Projets/Fidwork", "project_id": s["fidwork"]})[0] == 200
    by_ref = {r["ref"]: r for r in _day(s, s["owner_t"])}
    assert (by_ref["plaud:a1"]["project_id"], by_ref["plaud:a1"]["task_id"]) == (s["fidwork"], None)

    # Un projet supprimé ne range plus rien.
    assert rest("PATCH", f"projects?id=eq.{s['prospection']}", s["owner_t"],
                {"deleted_at": iso(datetime.now(UTC))})[0] == 200
    assert {r["ref"]: r for r in _day(s, s["owner_t"])}["plaud:b2"]["project_id"] is None

    assert api("DELETE", f"{folders}&source=plaud&folder={quote('PROJETS/FIDWORK')}", s["owner_t"])[0] == 204
    assert {r["ref"]: r for r in _day(s, s["owner_t"])}["plaud:a1"]["project_id"] is None


def test_invalid_sends_and_mappings_are_refused(studio):
    s = studio
    assert api("POST", "/api/recordings", s["token"], {"source": "otter", "recordings": []})[0] == 400
    assert api("POST", "/api/recordings", s["token"], {"source": "plaud", "recordings": [
        {"id": "x", "started_at": "2026-12-11T09:30:00", "duration_seconds": 60}]})[0] == 400
    assert api("POST", "/api/recordings", "clk_" + "0" * 32, {"source": "plaud", "recordings": []})[0] == 401
    # Un JWT doit nommer un workspace dont il est membre.
    assert api("POST", "/api/recordings", s["stranger_t"], {"workspace_id": s["wid"], "source": "plaud",
                                                            "recordings": []})[0] == 403

    def put(**over):
        return api("PUT", "/api/recordings/folders", s["owner_t"], {
            "workspace_id": s["wid"], "source": "plaud", "folder": "Kysoe", "project_id": s["fidwork"], **over})[0]

    assert put(project_id=s["elsewhere"]) == 400
    assert put(project_id="pas-un-uuid") == 400
    assert put(task_id=str(uuid.uuid4())) == 400
    assert put(folder=" / ") == 400
    assert put(source="otter") == 400
    assert api("GET", f"/api/recordings/folders?workspace_id={s['wid']}", s["stranger_t"])[0] == 403


def test_an_entry_drawn_from_a_recording_keeps_its_source(studio):
    s = studio
    entry = str(uuid.uuid4())
    status, rows = rest("POST", "time_entries", s["marc_t"], {
        "id": entry, "workspace_id": s["wid"], "user_id": s["marc"], "project_id": s["fidwork"],
        "description": "Réunion financière", "start_at": iso(T0), "end_at": iso(T0 + timedelta(minutes=45)),
        "source": "recording", "source_ref": "plaud:a1"})
    assert status == 201, rows
    assert (rows[0]["source"], rows[0]["source_ref"]) == ("recording", "plaud:a1")
    # Elle se corrige comme une autre ; sa source, elle, ne change plus.
    assert rest("PATCH", f"time_entries?id=eq.{entry}", s["marc_t"], {"description": "Point budget"})[0] == 200
    assert rest("PATCH", f"time_entries?id=eq.{entry}", s["marc_t"], {"source": "app"})[0] == 403
    # Les sources posées par le serveur restent refusées à l'app.
    assert rest("POST", "time_entries", s["marc_t"], {
        "id": str(uuid.uuid4()), "workspace_id": s["wid"], "user_id": s["marc"], "start_at": iso(T0),
        "end_at": iso(T0 + timedelta(minutes=5)), "source": "kiosk"})[0] == 403
    _, rows = rest("GET", f"time_entries?id=eq.{entry}&select=source,source_ref,description", SERVICE)
    assert rows == [{"source": "recording", "source_ref": "plaud:a1", "description": "Point budget"}]
