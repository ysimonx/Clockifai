"""Fiche de tâche (plans/23-fiche-de-tache.md) : commits d'une tâche et de ses sous-tâches (lot 1), description et
étape (lot 2), plans de Claude et reprise d'une tâche par sa clé (lot 3). Personne assignée, priorité et échéance
(plans/25-assignation-priorite-echeance.md). Tags des tâches (plans/27-etiquettes-des-taches.md)."""

from __future__ import annotations

import uuid
from urllib.parse import quote

import psycopg
import pytest
from psycopg.rows import dict_row

from .test_activity_api import DSN, SERVICE, SERVICES, _add_member, _ago, _event, api
from .test_backend import iso, rest, signup, upsert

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
        people[name], people[f"{name}_id"] = t, uid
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


def _patch(sheet, task_id: str, token: str, body: dict):
    return rest("PATCH", f"tasks?id=eq.{task_id}", token, body)


def test_claude_puts_its_task_and_goal_in_progress(sheet):
    """Lot 2 : l'entrée de Claude passe sa sous-tâche et sa tâche « en cours »."""
    _, rows = rest("GET", f"tasks?id=in.({sheet['goal']},{sheet['step']})&select=stage", SERVICE)
    assert [r["stage"] for r in rows] == ["in_progress", "in_progress"]


def test_any_member_changes_the_description_and_stage_only(sheet):
    """Lot 2 : « marc », simple membre, n'a pas créé la tâche (Claude l'a fait) : il en change la description et
    l'étape, rien d'autre."""
    status, rows = _patch(sheet, sheet["goal"], sheet["marc"], {"description": "## Plan\n- export PDF", "stage": "todo"})
    assert status == 200 and (rows[0]["description"], rows[0]["stage"]) == ("## Plan\n- export PDF", "todo"), rows
    status, rows = _patch(sheet, sheet["goal"], sheet["marc"], {"stage": None, "description": None})
    assert status == 200 and (rows[0]["description"], rows[0]["stage"]) == (None, None)
    for change in ({"name": "Renommée"}, {"ticket_key": "ENG-1"}, {"status": "done"}, {"estimate_seconds": 3600},
                   {"stage": "todo", "name": "Avec l'étape"}):
        status, err = _patch(sheet, sheet["goal"], sheet["marc"], change)
        assert status >= 400 and err["code"] == "42501", (change, err)
    for bad in ({"stage": "done"}, {"description": "x" * 20001}):
        status, err = _patch(sheet, sheet["goal"], sheet["marc"], bad)
        assert status >= 400 and err["code"] == "23514", (bad, err)
    # Un manager change tout, et l'étape d'une tâche terminée reste ce qu'elle était.
    status, rows = _patch(sheet, sheet["goal"], sheet["owner"], {"name": "Fiche de tâche", "stage": "in_progress"})
    assert status == 200 and rows[0]["stage"] == "in_progress"
    # Quelqu'un d'un autre workspace, rien.
    stranger_t, _ = signup("curieux")
    status, rows = _patch(sheet, sheet["goal"], stranger_t, {"stage": "todo"})
    assert status == 200 and rows == []


# ---------------------------------------------------------------- plan 25 : personne assignée, priorité, échéance
def test_claude_tasks_go_to_their_pilot(sheet):
    """Les tâches créées par une session de Claude (objectif et étape) sont assignées à son pilote."""
    _, rows = rest("GET", f"tasks?id=in.({sheet['goal']},{sheet['step']})&select=assignee_id", SERVICE)
    assert [r["assignee_id"] for r in rows] == [sheet["pia_id"]] * 2


def test_any_member_assigns_prioritizes_and_dates_any_task(sheet):
    """« marc », simple membre, n'a pas créé la tâche : il se l'assigne, la priorise et la date, puis efface tout."""
    change = {"assignee_id": sheet["marc_id"], "priority": "high", "due_on": "2026-12-24"}
    status, rows = _patch(sheet, sheet["goal"], sheet["marc"], change)
    assert status == 200 and {k: rows[0][k] for k in change} == change, rows
    status, rows = _patch(sheet, sheet["goal"], sheet["marc"], {"priority": None, "due_on": None})
    assert status == 200 and (rows[0]["priority"], rows[0]["due_on"]) == (None, None)
    status, rows = _patch(sheet, sheet["goal"], sheet["marc"], {"assignee_id": sheet["pia_id"]})
    assert status == 200 and rows[0]["assignee_id"] == sheet["pia_id"]


def test_only_a_person_of_the_workspace_is_assigned(sheet):
    """Ni un agent, ni quelqu'un d'un autre workspace, même pour un manager ; une priorité inconnue est refusée."""
    _, agents = rest("GET", f"workspace_members?workspace_id=eq.{sheet['wid']}&kind=eq.agent&select=user_id", SERVICE)
    _, stranger = signup("ailleurs")
    for token in (sheet["marc"], sheet["owner"]):
        for bad in ({"assignee_id": agents[0]["user_id"]}, {"assignee_id": stranger}, {"priority": "p1"}):
            status, err = _patch(sheet, sheet["goal"], token, bad)
            assert status >= 400 and err["code"] == "23514", (bad, err)
    _, rows = rest("GET", f"tasks?id=eq.{sheet['goal']}&select=assignee_id,priority", SERVICE)
    assert rows == [{"assignee_id": sheet["pia_id"], "priority": None}]


# ---------------------------------------------------------------- lot 3 : plans de Claude
PLAN_REPO = {"remote_key": "github.com/acme/plans", "cwd": "/Users/y/dev/plans"}


@pytest.fixture(scope="module")
def plans():
    """« olga » owner ; « paul » pilote de Claude ; « chef » chef d'équipe de paul ; « mia » simple membre. Réglage
    « Plans de Claude » activé."""
    owner_t, _ = signup("olga")
    _, rows = rest("GET", "workspace_members?select=workspace_id", owner_t)
    wid = rows[0]["workspace_id"]
    people, ids = {}, {}
    for name in ("paul", "chef", "mia"):
        t, uid = signup(name)
        _add_member(owner_t, wid, uid, name)
        people[name], ids[name] = t, uid
    assert rest("POST", "team_manager_assignments", owner_t,
                {"workspace_id": wid, "manager_id": ids["chef"], "user_id": ids["paul"]})[0] == 201
    status, created = api("POST", "/api/tokens", people["paul"], {"workspace_id": wid, "name": "MacBook"})
    assert status == 201, created
    project = str(uuid.uuid4())
    assert rest("POST", "projects", owner_t, {"id": project, "workspace_id": wid, "name": "Plans"})[0] == 201
    assert api("POST", "/api/activity/rules", created["token"], {**PLAN_REPO, "project_id": project})[0] == 201
    assert rest("PATCH", f"workspaces?id=eq.{wid}", owner_t, {"agent_plans": True})[0] == 200
    return {"wid": wid, "owner": owner_t, **people, "ids": ids, "token": created["token"], "project": project}


def _send(ctx, *events) -> dict:
    status, body = api("POST", "/api/activity/events", ctx["token"], {"events": list(events)})
    assert status == 202 and not body["rejected"], body
    return body


def _task_id(ctx, name: str) -> str:
    _, rows = rest("GET", f"tasks?workspace_id=eq.{ctx['wid']}&name=eq.{quote(name)}&deleted_at=is.null&select=id", SERVICE)
    return rows[0]["id"]


def _private(sql: str, params: tuple) -> list[dict]:
    with psycopg.connect(DSN, row_factory=dict_row) as conn:
        return conn.execute(sql, params).fetchall()


def test_a_plan_goes_to_the_task_of_its_entry_for_the_pilot_managers_and_team_leads(plans):
    s = str(uuid.uuid4())
    body = _send(plans,
                 _event("prompt", _ago(30), s, **PLAN_REPO),
                 _event("session_task", _ago(29.9), s, **PLAN_REPO,
                        payload={"task_name": "Plans de Claude", "step_name": "Hook"}),
                 _event("session_plan", _ago(25), s, payload={"file_name": "plan.md", "content": "# Mon plan\n- a"}),
                 _event("agent_stop", _ago(20), s, **PLAN_REPO))
    assert body["agent_plans"] is True
    goal, step = _task_id(plans, "Plans de Claude"), _task_id(plans, "Hook")

    status, got = api("GET", f"/api/tasks/{goal}/plans", plans["paul"])
    assert status == 200 and got["enabled"] is True, got
    [plan] = got["plans"]
    assert plan | {"id": None, "saved_at": None} == {
        "id": None, "saved_at": None, "title": "Mon plan", "file_name": "plan.md", "content": "# Mon plan\n- a",
        "task_id": step, "pilot_user_id": plans["ids"]["paul"], "can_delete": True}
    assert api("GET", f"/api/tasks/{step}/plans", plans["paul"])[1]["plans"][0]["id"] == plan["id"]
    assert [p["can_delete"] for p in api("GET", f"/api/tasks/{goal}/plans", plans["owner"])[1]["plans"]] == [True]
    assert [p["can_delete"] for p in api("GET", f"/api/tasks/{goal}/plans", plans["chef"])[1]["plans"]] == [False]
    assert api("GET", f"/api/tasks/{goal}/plans", plans["mia"])[1] == {"enabled": True, "plans": []}

    # Le texte n'est pas dans l'événement brut, que l'API ne publie pas.
    [raw] = _private("select payload from clockifai_private.activity_events where session_id = %s "
                     "and kind = 'session_plan'", (s,))
    assert raw["payload"] == {"file_name": "plan.md", "title": "Mon plan"}
    assert rest("GET", "task_plans", plans["paul"])[0] == 404

    # Réenregistré dans la session : il remplace le précédent ; une version plus ancienne rejouée, non.
    _send(plans, _event("session_plan", _ago(22), s, payload={"file_name": "plan.md", "content": "# V2", "title": "V2"}))
    _send(plans, _event("session_plan", _ago(24), s, payload={"file_name": "plan.md", "content": "# Vieux"}))
    [plan] = api("GET", f"/api/tasks/{goal}/plans", plans["paul"])[1]["plans"]
    assert (plan["title"], plan["content"]) == ("V2", "# V2")

    # Suppression : ni un simple membre (404), ni le chef d'équipe (403) ; le pilote, oui, pour de bon.
    assert api("DELETE", f"/api/task-plans/{plan['id']}", plans["mia"])[0] == 404
    assert api("DELETE", f"/api/task-plans/{plan['id']}", plans["chef"])[0] == 403
    assert api("DELETE", f"/api/task-plans/{uuid.uuid4()}", plans["owner"])[0] == 404
    assert api("DELETE", f"/api/task-plans/{plan['id']}", plans["paul"])[0] == 204
    assert api("GET", f"/api/tasks/{goal}/plans", plans["owner"])[1]["plans"] == []
    assert _private("select 1 from clockifai_private.task_plans where id = %s", (plan["id"],)) == []


def test_a_plan_is_dropped_when_the_workspace_does_not_accept_plans(plans):
    assert rest("PATCH", f"workspaces?id=eq.{plans['wid']}", plans["paul"], {"agent_plans": True})[1] == [], \
        "réglage des admins"
    assert rest("PATCH", f"workspaces?id=eq.{plans['wid']}", plans["owner"], {"agent_plans": False})[0] == 200
    s = str(uuid.uuid4())
    body = _send(plans,
                 _event("prompt", _ago(15), s, **PLAN_REPO),
                 _event("session_task", _ago(14.9), s, **PLAN_REPO, payload={"task_name": "Sans plan"}),
                 _event("session_plan", _ago(14), s, payload={"file_name": "secret.md", "content": "# Secret"}),
                 _event("agent_stop", _ago(12), s, **PLAN_REPO))
    assert body["agent_plans"] is False
    assert _private("select 1 from clockifai_private.task_plans where session_id = %s", (s,)) == []
    [raw] = _private("select payload from clockifai_private.activity_events where session_id = %s "
                     "and kind = 'session_plan'", (s,))
    assert raw["payload"] is None, "ni le texte, ni le nom, ni le titre"
    assert api("GET", f"/api/tasks/{_task_id(plans, 'Sans plan')}/plans", plans["owner"])[1] == {
        "enabled": False, "plans": []}
    assert rest("PATCH", f"workspaces?id=eq.{plans['wid']}", plans["owner"], {"agent_plans": True})[0] == 200


def test_hook_script_sends_the_plan_end_to_end(plans, tmp_path):
    """Le script du plugin, lancé comme Claude Code le lance : `set_current_task`, puis `save_plan` sur un plan du
    mode plan (~/.claude/plans) ; le plan arrive sur la tâche, sans son chemin."""
    import json
    import os
    import subprocess
    from pathlib import Path

    script = Path(__file__).resolve().parents[3] / "integrations" / "claude-code" / "scripts" / "clockifai_hook.py"
    python = "/usr/bin/python3" if Path("/usr/bin/python3").exists() else "python3"
    home = tmp_path / "maison"
    (home / ".claude" / "plans").mkdir(parents=True)
    (home / ".claude" / "plans" / "twinkly-plan.md").write_text("# Plan de bout en bout\n\n1. Hook", encoding="utf-8")
    env = dict(os.environ, CLAUDE_PLUGIN_OPTION_URL=SERVICES, CLAUDE_PLUGIN_OPTION_TOKEN=plans["token"], HOME=str(home),
               CLOCKIFAI_CACHE_DIR=str(tmp_path / "cache"), GIT_CONFIG_GLOBAL=os.devnull, GIT_CONFIG_NOSYSTEM="1")
    env.pop("CLAUDE_CONFIG_DIR", None)
    repo = tmp_path / "plans"
    repo.mkdir()
    for args in (["init", "-q", "-b", "main"], ["remote", "add", "origin", "git@github.com:acme/plans.git"]):
        subprocess.run(["git", *args], cwd=repo, env=env, check=True, capture_output=True)
    session = str(uuid.uuid4())

    def hook(name, **extra):
        data = {"hook_event_name": name, "session_id": session, "cwd": str(repo), **extra}
        out = subprocess.run([python, str(script)], input=json.dumps(data), env=env, check=False, capture_output=True,
                             text=True, timeout=30)
        assert out.returncode == 0 and out.stdout == "", out.stderr

    hook("UserPromptSubmit", prompt="fais un plan")
    hook("PostToolUse", tool_name="mcp__plugin_clockifai_clockifai__set_current_task",
         tool_input={"name": "Plan de bout en bout"})
    hook("PostToolUse", tool_name="mcp__plugin_clockifai_clockifai__save_plan",
         tool_input={"path": str(home / ".claude" / "plans" / "twinkly-plan.md")})
    assert not (tmp_path / "cache" / "hook.log").exists()

    [plan] = api("GET", f"/api/tasks/{_task_id(plans, 'Plan de bout en bout')}/plans", plans["paul"])[1]["plans"]
    assert (plan["title"], plan["file_name"], plan["content"]) == (
        "Plan de bout en bout", "twinkly-plan.md", "# Plan de bout en bout\n\n1. Hook")


def test_claude_resumes_a_clockifai_task_by_its_key(plans):
    """`set_current_task` avec « CLK-42 » dans `ticket` : la session va dans cette tâche (même d'un autre projet), son
    objectif en sous-tâche ; la clé d'une sous-tâche y range l'entrée ; une clé inconnue est ignorée ; une branche
    « clk-42-… » mène à la tâche."""
    other = str(uuid.uuid4())
    assert rest("POST", "projects", plans["owner"], {"id": other, "workspace_id": plans["wid"], "name": "Autre"})[0] == 201
    task, sub = str(uuid.uuid4()), str(uuid.uuid4())
    assert rest("POST", "tasks", plans["owner"], {"id": task, "workspace_id": plans["wid"], "project_id": other,
                                                   "name": "Export comptable", "status": "done"})[0] == 201
    assert rest("POST", "tasks", plans["owner"], {"id": sub, "workspace_id": plans["wid"], "project_id": other,
                                                   "parent_id": task, "name": "Format CSV"})[0] == 201
    _, rows = rest("GET", f"tasks?id=in.({task},{sub})&select=id,number", SERVICE)
    number = {r["id"]: r["number"] for r in rows}

    def entry_of(session: str) -> dict:
        _, rows = rest("GET", "time_entries?select=project_id,task_id&deleted_at=is.null&task_id=not.is.null"
                              f"&id=in.({','.join(_entries(session))})", SERVICE)
        [row] = rows
        return row

    def session(minutes: float, branch: str = "main", **task_payload) -> str:
        s = str(uuid.uuid4())
        repo = {**PLAN_REPO, "git_branch": branch}
        _send(plans, _event("prompt", _ago(minutes), s, **repo),
              _event("session_task", _ago(minutes - 0.1), s, **repo, payload=task_payload),
              _event("agent_stop", _ago(minutes - 1), s, **repo))
        return s

    s1 = session(10, task_name="Reprise de l'export", ticket=f"clk-{number[task]}")
    resumed = entry_of(s1)
    _, [named] = rest("GET", f"tasks?id=eq.{resumed['task_id']}&select=name,parent_id,project_id", SERVICE)
    assert named == {"name": "Reprise de l'export", "parent_id": task, "project_id": other}
    assert resumed["project_id"] == other
    _, [reopened] = rest("GET", f"tasks?id=eq.{task}&select=status,stage", SERVICE)
    assert reopened == {"status": "active", "stage": "in_progress"}, "Claude reprend une tâche terminée"

    assert entry_of(session(8, task_name="Colonnes", ticket=f"CLK-{number[sub]}"))["task_id"] == sub

    unknown = entry_of(session(6, task_name="Objectif libre", ticket="CLK-99999"))
    _, [free] = rest("GET", f"tasks?id=eq.{unknown['task_id']}&select=name,parent_id,ticket_key", SERVICE)
    assert free == {"name": "Objectif libre", "parent_id": None, "ticket_key": None}
    _, made = rest("GET", f"tasks?workspace_id=eq.{plans['wid']}&name=like.CLK-99999*&select=id", SERVICE)
    assert made == [], "aucune tâche pour une clé inconnue"

    branched = entry_of(session(4, branch=f"clk-{number[task]}-export-comptable", task_name="Par la branche"))
    _, [via] = rest("GET", f"tasks?id=eq.{branched['task_id']}&select=name,parent_id", SERVICE)
    assert via == {"name": "Par la branche", "parent_id": task}


def _entries(session: str) -> list[str]:
    return [str(r["time_entry_id"]) for r in _private(
        "select time_entry_id from clockifai_private.agent_entries where session_id = %s", (session,))]


def test_any_member_tags_a_task_and_creates_a_tag_only_managers_change_it(sheet):
    marc, owner, wid = sheet["marc"], sheet["owner"], sheet["wid"]
    tag = str(uuid.uuid4())
    # Un membre crée un tag, comme le connecteur de l'app (upsert) ; un tag archivé, non.
    assert upsert("tags", marc, {"id": tag, "workspace_id": wid, "name": "IA"})[0] == 201
    assert upsert("tags", marc, {"id": str(uuid.uuid4()), "workspace_id": wid, "name": "Vieux", "archived": True})[0] == 403
    # Le renommer ou le reprendre par son identifiant reste aux managers.
    assert rest("PATCH", f"tags?id=eq.{tag}", marc, {"name": "Autre"}) == (200, [])
    assert upsert("tags", marc, {"id": tag, "workspace_id": wid, "name": "Pirate"})[0] == 403
    status, rows = rest("PATCH", f"tags?id=eq.{tag}", owner, {"name": "Confiable à une IA"})
    assert (status, rows[0]["name"]) == (200, "Confiable à une IA")

    # Tout membre pose le tag sur une tâche ; les autres membres le voient, un intrus non.
    link = str(uuid.uuid4())
    assert upsert("task_tags", marc, {"id": link, "workspace_id": wid, "task_id": sheet["goal"], "tag_id": tag})[0] == 201
    _, rows = rest("GET", f"task_tags?task_id=eq.{sheet['goal']}&select=tag_id", sheet["pia"])
    assert rows == [{"tag_id": tag}]
    stranger_t, _ = signup("curieux")
    assert rest("GET", f"task_tags?task_id=eq.{sheet['goal']}", stranger_t) == (200, [])
    assert upsert("task_tags", stranger_t, {"id": str(uuid.uuid4()), "workspace_id": wid, "task_id": sheet["step"],
                                            "tag_id": tag})[0] == 403
    # Une seule liaison par tâche et par tag.
    assert upsert("task_tags", marc, {"id": str(uuid.uuid4()), "workspace_id": wid, "task_id": sheet["goal"],
                                      "tag_id": tag})[0] == 409
    # Pas de tag d'un autre workspace.
    _, rows = rest("GET", "workspace_members?select=workspace_id", stranger_t)
    foreign = str(uuid.uuid4())
    assert upsert("tags", stranger_t, {"id": foreign, "workspace_id": rows[0]["workspace_id"], "name": "Ailleurs"})[0] == 201
    assert upsert("task_tags", marc, {"id": str(uuid.uuid4()), "workspace_id": wid, "task_id": sheet["step"],
                                      "tag_id": foreign})[0] == 403
    # Retirer le tag : la liaison est supprimée physiquement.
    assert rest("DELETE", f"task_tags?id=eq.{link}", marc)[0] in (200, 204)
    assert rest("GET", f"task_tags?id=eq.{link}", SERVICE) == (200, [])
