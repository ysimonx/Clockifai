"""Fiche de tâche, partie en ligne (plans/23-fiche-de-tache.md, lot 1) : commits d'une tâche et de ses sous-tâches."""

from __future__ import annotations

import uuid

import pytest

from .test_activity_api import SERVICE, _add_member, _ago, _event, api
from .test_backend import iso, rest, signup

pytestmark = pytest.mark.skipif(__import__("os").environ.get("INTEGRATION") != "1", reason="INTEGRATION=1 requis")

REPO = {"remote_key": "github.com/acme/fiche", "cwd": "/Users/y/dev/fiche"}
SHA = "a1b2c3d4e5f60718293a4b5c6d7e8f9012345678"


@pytest.fixture(scope="module")
def sheet():
    """« fiona » owner ; « pia » pilote de Claude ; « marc » simple membre. Une session de Claude sur l'objectif
    « Fiche de tâche », étape « Export », avec un commit ; une autre session, sur un autre objectif, avec un autre."""
    owner_t, _ = signup("fiona")
    _, rows = rest("GET", "workspace_members?select=workspace_id", owner_t)
    wid = rows[0]["workspace_id"]
    people = {}
    for name in ("pia", "marc"):
        t, uid = signup(name)
        _add_member(owner_t, wid, uid, name)
        people[name] = t
    status, created = api("POST", "/api/tokens", people["pia"], {"workspace_id": wid, "name": "MacBook"})
    assert status == 201, created
    project = str(uuid.uuid4())
    assert rest("POST", "projects", owner_t, {"id": project, "workspace_id": wid, "name": "Fiche"})[0] == 201
    assert api("POST", "/api/activity/rules", created["token"], {**REPO, "project_id": project})[0] == 201

    def session(minutes: float, goal: str, step: str, sha: str, subject: str) -> None:
        s = str(uuid.uuid4())
        events = [
            _event("prompt", _ago(minutes), s, **REPO),
            _event("session_task", _ago(minutes - 0.1), s, **REPO, payload={"task_name": goal, "step_name": step}),
            _event("commit", _ago(minutes - 1), s, **REPO, sha=sha, subject=subject, author_email=None,
                   authored_at=None),
            _event("agent_stop", _ago(minutes - 2), s, **REPO),
        ]
        assert api("POST", "/api/activity/events", created["token"], {"events": events})[0] == 202

    session(30, "Fiche de tâche", "Export", SHA, "CLK-1 : export")
    session(20, "Autre chose", "Ailleurs", "0" * 40, "Sans rapport")
    _, tasks = rest("GET", f"tasks?project_id=eq.{project}&select=id,name,parent_id", SERVICE)
    by_name = {t["name"]: t for t in tasks}
    return {"wid": wid, "owner": owner_t, **people, "goal": by_name["Fiche de tâche"]["id"],
            "step": by_name["Export"]["id"], "other": by_name["Autre chose"]["id"], "other_step": by_name["Ailleurs"]["id"]}


def test_a_member_reads_the_commits_of_a_task_and_its_subtasks(sheet):
    status, body = api("GET", f"/api/tasks/{sheet['goal']}/code", sheet["marc"])
    assert status == 200, body
    assert body["commits"] == [{
        "sha": SHA, "subject": "CLK-1 : export", "branch": "main", "at": body["commits"][0]["at"],
        "repository": "fiche", "url": f"https://github.com/acme/fiche/commit/{SHA}", "task_id": sheet["step"],
        "author_user_id": None,
    }]
    # La sous-tâche seule a le même commit ; l'autre objectif n'a que le sien.
    assert [c["sha"] for c in api("GET", f"/api/tasks/{sheet['step']}/code", sheet["marc"])[1]["commits"]] == [SHA]
    assert [c["sha"] for c in api("GET", f"/api/tasks/{sheet['other']}/code", sheet["owner"])[1]["commits"]] == ["0" * 40]


def test_unknown_task_or_other_workspace_is_not_found(sheet):
    stranger_t, _ = signup("intrus")
    for task_id, token in ((sheet["goal"], stranger_t), (str(uuid.uuid4()), sheet["owner"]), ("pas-un-uuid", sheet["owner"])):
        status, body = api("GET", f"/api/tasks/{task_id}/code", token)
        assert status == 404 and body["error"] == "task not found", (task_id, body)


def test_a_deleted_task_or_entry_hides_its_commits(sheet):
    _, entries = rest("GET", f"time_entries?task_id=eq.{sheet['other_step']}&select=id", SERVICE)
    assert rest("PATCH", f"time_entries?id=eq.{entries[0]['id']}", SERVICE, {"deleted_at": iso(_ago(0))})[0] == 200
    assert api("GET", f"/api/tasks/{sheet['other']}/code", sheet["owner"])[1]["commits"] == []
    assert rest("PATCH", f"tasks?id=eq.{sheet['other']}", sheet["owner"], {"deleted_at": iso(_ago(0))})[0] == 200
    assert api("GET", f"/api/tasks/{sheet['other']}/code", sheet["owner"])[0] == 404
