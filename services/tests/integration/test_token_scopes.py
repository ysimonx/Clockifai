"""Portée des jetons personnels (ticket GitHub #4, plans/28-lecture-des-taches-par-une-ia.md, lot 4) : un jeton
`["tasks:read"]` lit les tâches et rien d'autre, sans faire naître d'agent Claude ; un jeton `["full"]` garde tout.
Les portées sont une liste : une portée nouvelle ne demandera aucune migration."""

from __future__ import annotations

import uuid

import pytest

from .test_activity_api import SERVICE, _add_member, api
from .test_backend import rest, signup

pytestmark = pytest.mark.skipif(__import__("os").environ.get("INTEGRATION") != "1", reason="INTEGRATION=1 requis")


@pytest.fixture(scope="module")
def scoped():
    """« oscar » owner ; « rita » membre, avec un jeton `tasks:read` et un jeton de poste (`full`). Un projet et une
    tâche à lire."""
    owner_t, _ = signup("oscar")
    _, rows = rest("GET", "workspace_members?select=workspace_id", owner_t)
    wid = rows[0]["workspace_id"]
    rita_t, rita = signup("rita")
    _add_member(owner_t, wid, rita, "rita")
    status, reader = api("POST", "/api/tokens", rita_t, {"workspace_id": wid, "name": "Tableau", "scopes": ["tasks:read"]})
    assert status == 201, reader
    project, task = str(uuid.uuid4()), str(uuid.uuid4())
    assert rest("POST", "projects", owner_t, {"id": project, "workspace_id": wid, "name": "Portees"})[0] == 201
    assert rest("POST", "tasks", owner_t, {"id": task, "workspace_id": wid, "project_id": project,
                                          "name": "Lire seulement"})[0] == 201
    return {"wid": wid, "owner": owner_t, "rita_t": rita_t, "rita": rita, "reader": reader, "project": project,
            "task": task}


def _agents_of(wid: str, pilot: str) -> list:
    _, rows = rest("GET", f"workspace_members?workspace_id=eq.{wid}&agent_owner_id=eq.{pilot}&kind=eq.agent"
                          "&select=user_id", SERVICE)
    return rows


def test_a_read_only_token_reads_the_tasks_without_creating_an_agent(scoped):
    reader = scoped["reader"]
    assert (reader["scopes"], reader["agent_id"], reader["name"]) == (["tasks:read"], None, "Tableau")
    assert _agents_of(scoped["wid"], scoped["rita"]) == [], "aucun agent Claude pour un lecteur"

    status, body = api("GET", "/api/tasks?project=Portees", reader["token"])
    assert status == 200 and [t["title"] for t in body["tasks"]] == ["Lire seulement"], body
    status, body = api("GET", f"/api/tasks/{scoped['task']}", reader["token"])
    assert status == 200 and body["task"]["title"] == "Lire seulement"

    _, listed = api("GET", f"/api/tokens?workspace_id={scoped['wid']}", scoped["rita_t"])
    [mine] = [t for t in listed["tokens"] if t["id"] == reader["id"]]
    assert mine["scopes"] == ["tasks:read"] and mine["last_used_at"] is not None


@pytest.mark.parametrize(("method", "path", "body"), [
    ("POST", "/api/activity/events", {"events": []}),
    ("GET", "/api/activity/today", None),
    ("GET", "/api/activity/projects", None),
    ("POST", "/api/activity/rules", {"remote_key": "github.com/x/y", "cwd": "/tmp/y"}),
    ("POST", "/api/recordings", {"source": "plaud", "recordings": []}),
])
def test_a_read_only_token_is_refused_everywhere_else(scoped, method, path, body):
    status, answer = api(method, path, scoped["reader"]["token"], body)
    assert status == 403 and b"token scope does not allow this" in (answer if isinstance(answer, bytes)
                                                                      else str(answer).encode()), answer


@pytest.mark.parametrize("path", [
    "/api/tokens?workspace_id={wid}",
    "/api/exports/report?workspace_id={wid}&format=csv",
    f"/api/invoices/{uuid.uuid4()}/pdf?workspace_id={{wid}}",
    "/api/reports/saved?workspace_id={wid}",
])
def test_routes_of_the_app_refuse_any_token(scoped, path):
    """Les routes de l'app n'acceptent que la session (JWT) : un jeton, restreint ou non, n'y passe pas."""
    status, _ = api("GET", path.format(wid=scoped["wid"]), scoped["reader"]["token"])
    assert status == 401


def test_a_computer_token_keeps_everything_and_a_bad_scope_is_refused(scoped):
    wid = scoped["wid"]
    status, full = api("POST", "/api/tokens", scoped["rita_t"], {"workspace_id": wid, "name": "MacBook"})
    assert status == 201 and full["scopes"] == ["full"] and full["agent_id"], full
    assert api("GET", "/api/activity/today", full["token"])[0] == 200
    assert api("GET", "/api/tasks?project=Portees", full["token"])[0] == 200
    for bad in (["admin"], [], "tasks:read", ["full", "tasks:read"]):
        assert api("POST", "/api/tokens", scoped["rita_t"], {"workspace_id": wid, "scopes": bad})[0] == 400, bad


def test_a_revoked_or_former_member_token_is_still_401_not_403(scoped):
    """Un jeton inconnu reste 401 : la portée ne se regarde qu'une fois le jeton reconnu."""
    assert api("GET", "/api/activity/today", "clk_inconnu")[0] == 401
    status, other = api("POST", "/api/tokens", scoped["rita_t"],
                        {"workspace_id": scoped["wid"], "name": "Éphémère", "scopes": ["tasks:read"]})
    assert status == 201
    assert api("DELETE", f"/api/tokens/{other['id']}?workspace_id={scoped['wid']}", scoped["rita_t"])[0] == 200
    assert api("GET", "/api/tasks?project=Portees", other["token"])[0] == 401
    assert api("GET", "/api/activity/today", other["token"])[0] == 401
