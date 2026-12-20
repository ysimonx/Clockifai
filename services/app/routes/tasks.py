"""Fiche d'une tâche, partie en ligne (plans/23-fiche-de-tache.md, lots 1 et 3), et lecture des tâches par une IA
(plans/28-lecture-des-taches-par-une-ia.md).

  GET    /api/tasks              → {project, projects?, tasks, truncated}   (JWT ou jeton `clk_…` ; `closed_since`)
  GET    /api/tasks/<ref>        → {task}                                    (clé « CLK-42 » ou id ; JWT ou jeton)
  GET    /api/tasks/<id>/code    → {commits}
  GET    /api/tasks/<id>/plans   → {enabled, plans}
  DELETE /api/task-plans/<id>    → 204

Commits et plans de Claude sont rattachés à la tâche ou à l'une de ses sous-tâches par l'entrée d'agent de leur
session (`time_entry_id`). Les commits se lisent par tout membre du workspace, comme `code_commits_select` (le plan 09 y
ajoutera branches et demandes de fusion). Un plan se lit par son pilote, les managers et ses chefs d'équipe
(`team_scope`), et se supprime par son pilote ou un manager ; il n'apparaît nulle part ailleurs (rapports, factures,
exports, assistant).

La liste et la lecture servent les outils `list_tasks` et `read_task` du serveur MCP du plugin Claude Code : tout membre
lit toutes les tâches de son workspace, comme `tasks_select`, et rien d'autre (ni temps, ni commits, ni plans). Chaque
tâche rendue porte `url`, l'adresse de sa fiche dans l'app web (`APP_PUBLIC_URL` + `/tasks/<id>`), qui reprend après
la connexion. Avec `closed_since`, la liste rend les tâches fermées (terminées ou supprimées) depuis ce moment, de la
plus ancienne fermeture à la plus récente, avec `closed_at` (posé par le trigger `tasks_closed_at`, 0044) et `outcome` :
un lecteur qui garde l'historique voit une tâche se fermer au lieu de la voir seulement disparaître (issue #6).
"""

from __future__ import annotations

import uuid

from flask import Blueprint, abort, current_app, g, jsonify, request

from ..auth import MANAGER_ROLES, READ_TASKS, require_user, require_user_or_token, workspace_role
from ..db import connection, fetch_all, fetch_one
from ..services.activity import repo_project
from ..services.code_links import commit_url
from ..services.task_keys import task_key
from ..services.task_reads import ReadError, as_uuid, parse_filters, parse_ref

bp = Blueprint("tasks", __name__)

_MAX_COMMITS = 200
_MAX_PLANS = 20


def _uuid_or_404(value: str, what: str) -> None:
    try:
        uuid.UUID(value)
    except ValueError:
        abort(404, f"{what} not found")


def _task_workspace(task_id: str) -> tuple[str, str]:
    """(workspace, rôle) de la tâche, si elle existe et que l'utilisateur en est membre ; 404 sinon, sans distinguer."""
    _uuid_or_404(task_id, "task")
    row = fetch_one("select workspace_id::text as wid from public.tasks where id = %s and deleted_at is null", (task_id,))
    role = workspace_role(row["wid"], g.user.id) if row else None
    if role is None:
        abort(404, "task not found")
    return row["wid"], role


# ------------------------------------------------------------------ lecture par une IA (plan 28)
_MAX_PROJECTS = 100

# Priorité (urgente d'abord), échéance (sans échéance en dernier), numéro.
_ORDER = ("case t.priority when 'urgent' then 0 when 'high' then 1 when 'medium' then 2 when 'low' then 3 else 4 end, "
          "t.due_on nulls last, t.number nulls last, t.created_at")

_TASK_COLUMNS = """
    t.id, t.number, t.name, t.status, t.stage, t.priority, t.due_on, t.ticket_key, t.ticket_url,
    m.display_name as assignee,
    exists (select 1 from clockifai_private.agent_tasks a where a.task_id = t.id) as by_claude,
    coalesce((select array_agg(tg.name order by lower(tg.name)) from public.task_tags tt
                join public.tags tg on tg.id = tt.tag_id and tg.deleted_at is null
               where tt.task_id = t.id), '{}') as tags
"""
_ASSIGNEE = ("left join public.workspace_members m on m.workspace_id = t.workspace_id and m.user_id = t.assignee_id "
             "and m.deleted_at is null")
_PROJECT = ("select p.id, p.name, c.name as client from public.projects p "
            "left join public.clients c on c.id = p.client_id and c.deleted_at is null "
            "where p.workspace_id = %s and p.deleted_at is null ")


def _stage(row) -> str:
    return "done" if row["status"] == "done" else (row["stage"] or "todo")


def _key(prefix: str, number: int | None) -> str | None:
    return task_key(prefix, number) if number is not None else None


def task_url(task_id) -> str:
    """Adresse de la fiche d'une tâche dans l'app web (plans/23-fiche-de-tache.md) ; issue #5."""
    return f"{current_app.config['APP_PUBLIC_URL'].rstrip('/')}/tasks/{task_id}"


def _task_json(row, prefix: str) -> dict:
    ticket = {"key": row["ticket_key"], "url": row["ticket_url"]} if row["ticket_key"] or row["ticket_url"] else None
    return {
        "id": str(row["id"]),
        "key": _key(prefix, row["number"]),
        "url": task_url(row["id"]),
        "title": row["name"],
        "stage": _stage(row),
        "priority": row["priority"],
        "due_on": row["due_on"].isoformat() if row["due_on"] else None,
        "assignee": row["assignee"],
        "tags": list(row["tags"]),
        "ticket": ticket,
        "by_claude": row["by_claude"],
    }


def _project_json(row) -> dict:
    return {"id": str(row["id"]), "name": row["name"], "client": row["client"]}


def _prefix(conn, wid: str) -> str:
    return conn.execute("select task_key_prefix from public.workspaces where id = %s", (wid,)).fetchone()[
        "task_key_prefix"]


def _find_project(conn, wid: str, value: str | None):
    """Projet par id (archivé compris) ou par nom, sans casse, parmi les actifs ; None s'il n'y en a pas un seul."""
    if not value:
        return None
    project_id = as_uuid(value)
    if project_id:
        return conn.execute(_PROJECT + "and p.id = %s", (wid, project_id)).fetchone()
    rows = conn.execute(_PROJECT + "and not p.archived and lower(p.name) = lower(%s)", (wid, value)).fetchall()
    return rows[0] if len(rows) == 1 else None


@bp.get("/tasks")
@require_user_or_token(scopes=READ_TASKS)
def list_tasks():
    """Tâches ouvertes de premier niveau d'un projet, nommé ou trouvé par le dépôt, ou fermées depuis `closed_since`.
    Sans projet : la liste des projets actifs, pour que l'IA demande lequel."""
    try:
        f = parse_filters(request.args)
    except ReadError as e:
        abort(400, str(e))
    wid, uid = g.workspace_id, g.user.id
    with connection() as conn:
        if f.project:
            project = _find_project(conn, wid, f.project)
        elif f.remote_key or f.cwd:
            project = _find_project(conn, wid, repo_project(conn, wid, uid, f.remote_key, f.cwd))
        else:
            project = None
        if project is None:
            rows = conn.execute(_PROJECT + "and not p.archived order by lower(p.name), lower(c.name) limit %s",
                                (wid, _MAX_PROJECTS)).fetchall()
            return jsonify(project=None, projects=[_project_json(r) for r in rows], tasks=[], truncated=False)

        where = ["t.workspace_id = %(wid)s", "t.project_id = %(pid)s", "t.parent_id is null"]
        params = {"wid": wid, "pid": project["id"], "me": uid, "limit": f.limit + 1}
        if f.closed_since:
            # Ordre de fermeture : une liste tronquée se poursuit en repartant du `closed_at` de sa dernière tâche.
            where.append("t.closed_at >= %(since)s")
            params["since"] = f.closed_since
            order = "t.closed_at, t.id"
        else:
            where += ["t.deleted_at is null", "t.status = 'active'"]
            order = _ORDER
        if f.stage:
            where.append("coalesce(t.stage, 'todo') = %(stage)s")
            params["stage"] = f.stage
        if f.assignee == "me":
            where.append("t.assignee_id = %(me)s")
        elif f.assignee == "none":
            where.append("t.assignee_id is null")
        elif f.assignee:
            people = [r["user_id"] for r in conn.execute(
                "select user_id from public.workspace_members where workspace_id = %s and kind = 'human' "
                "and deleted_at is null and (lower(display_name) = lower(%s) or lower(email) = lower(%s))",
                (wid, f.assignee, f.assignee)).fetchall()]
            if not people:
                abort(400, f"no member named {f.assignee}")
            where.append("t.assignee_id = any(%(people)s)")
            params["people"] = people
        if f.tag:
            tags = [r["id"] for r in conn.execute(
                "select id from public.tags where workspace_id = %s and deleted_at is null and lower(name) = lower(%s)",
                (wid, f.tag)).fetchall()]
            if not tags:
                abort(400, f"no tag named {f.tag}")
            where.append("exists (select 1 from public.task_tags x where x.task_id = t.id and x.tag_id = any(%(tags)s))")
            params["tags"] = tags
        rows = conn.execute(
            f"""
            select {_TASK_COLUMNS}, t.closed_at, t.deleted_at,
                   (select count(*) from public.tasks s where s.parent_id = t.id and s.deleted_at is null) as subtasks,
                   (select count(*) from public.tasks s
                     where s.parent_id = t.id and s.deleted_at is null and s.status = 'active') as open_subtasks
              from public.tasks t {_ASSIGNEE}
             where {" and ".join(where)}
             order by {order}
             limit %(limit)s
            """,
            params,
        ).fetchall()
        prefix = _prefix(conn, wid)
    tasks = [{**_task_json(r, prefix), "subtasks": {"open": r["open_subtasks"], "total": r["subtasks"]},
              **(_closure(r) if f.closed_since else {})}
             for r in rows[:f.limit]]
    return jsonify(project=_project_json(project), tasks=tasks, truncated=len(rows) > f.limit)


def _closure(row) -> dict:
    """Moment et issue de la fermeture : `deleted` l'emporte sur `done` (une tâche terminée puis supprimée)."""
    return {"closed_at": row["closed_at"].isoformat(), "outcome": "deleted" if row["deleted_at"] else "done"}


@bp.get("/tasks/<ref>")
@require_user_or_token(scopes=READ_TASKS)
def read_task(ref: str):
    """Une tâche du workspace par sa clé « CLK-42 » ou son id, avec sa description, sa tâche parente et ses
    sous-tâches ; 404 sinon, sans distinguer."""
    wid = g.workspace_id
    with connection() as conn:
        prefix = _prefix(conn, wid)
        parsed = parse_ref(ref, prefix)
        if parsed is None:
            abort(404, "task not found")
        column = "t.id" if parsed[0] == "id" else "t.number"
        row = conn.execute(
            f"""
            select {_TASK_COLUMNS}, t.description, t.estimate_seconds, t.parent_id, p.name as project,
                   c.name as client
              from public.tasks t {_ASSIGNEE}
              join public.projects p on p.id = t.project_id and p.deleted_at is null
              left join public.clients c on c.id = p.client_id and c.deleted_at is null
             where t.workspace_id = %s and t.deleted_at is null and {column} = %s
            """,
            (wid, parsed[1]),
        ).fetchone()
        if row is None:
            abort(404, "task not found")
        parent = conn.execute("select id, number, name from public.tasks where id = %s and deleted_at is null",
                              (row["parent_id"],)).fetchone() if row["parent_id"] else None
        subtasks = conn.execute(
            "select id, number, name, status, stage from public.tasks where parent_id = %s and deleted_at is null "
            "order by number nulls last, created_at", (row["id"],)).fetchall()
    return jsonify(task={
        **_task_json(row, prefix),
        "project": row["project"],
        "client": row["client"],
        "estimate_seconds": row["estimate_seconds"],
        "parent": {"key": _key(prefix, parent["number"]), "title": parent["name"], "url": task_url(parent["id"])}
        if parent else None,
        "subtasks": [{"key": _key(prefix, s["number"]), "title": s["name"], "stage": _stage(s), "url": task_url(s["id"])}
                     for s in subtasks],
        "description": row["description"] or "",
    })


@bp.get("/tasks/<task_id>/code")
@require_user
def task_code(task_id: str):
    wid, _ = _task_workspace(task_id)
    rows = fetch_all(
        """
        select c.sha, c.subject, c.branch, coalesce(c.authored_at, c.seen_locally_at) as at, c.author_user_id,
               r.remote_key, r.name as repository, e.task_id
          from public.code_commits c
          join public.code_repositories r on r.id = c.repository_id
          join public.time_entries e on e.id = c.time_entry_id and e.deleted_at is null
         where c.workspace_id = %(wid)s and c.deleted_at is null
           and e.task_id in (select id from public.tasks
                              where workspace_id = %(wid)s and (id = %(tid)s or parent_id = %(tid)s))
         order by 4 desc nulls last, c.sha
         limit %(limit)s
        """,
        {"wid": wid, "tid": task_id, "limit": _MAX_COMMITS},
    )
    return jsonify(commits=[{
        "sha": r["sha"],
        "subject": r["subject"],
        "branch": r["branch"],
        "at": r["at"].isoformat() if r["at"] else None,
        "repository": r["repository"],
        "url": commit_url(r["remote_key"], r["sha"]),
        "task_id": str(r["task_id"]),
        "author_user_id": str(r["author_user_id"]) if r["author_user_id"] else None,
    } for r in rows])


@bp.get("/tasks/<task_id>/plans")
@require_user
def task_plans(task_id: str):
    """Plans de Claude de la tâche et de ses sous-tâches, les plus récents d'abord, que l'utilisateur peut lire."""
    wid, role = _task_workspace(task_id)
    manager = role in MANAGER_ROLES
    with connection() as conn:
        enabled = conn.execute("select agent_plans from public.workspaces where id = %s", (wid,)).fetchone()
        rows = conn.execute(
            """
            select p.id, p.title, p.file_name, p.saved_at, p.content, p.pilot_user_id, e.task_id
              from clockifai_private.task_plans p
              join public.time_entries e on e.id = p.time_entry_id and e.deleted_at is null
             where p.workspace_id = %(wid)s
               and e.task_id in (select id from public.tasks
                                  where workspace_id = %(wid)s and (id = %(tid)s or parent_id = %(tid)s))
               and (%(manager)s or p.pilot_user_id = %(me)s
                    or exists (select 1 from public.team_scope s where s.workspace_id = p.workspace_id
                                  and s.manager_id = %(me)s and s.user_id = p.pilot_user_id))
             order by p.saved_at desc
             limit %(limit)s
            """,
            {"wid": wid, "tid": task_id, "me": g.user.id, "manager": manager, "limit": _MAX_PLANS},
        ).fetchall()
    return jsonify(enabled=bool(enabled and enabled["agent_plans"]), plans=[{
        "id": str(r["id"]),
        "title": r["title"],
        "file_name": r["file_name"],
        "saved_at": r["saved_at"].isoformat(),
        "content": r["content"],
        "task_id": str(r["task_id"]),
        "pilot_user_id": str(r["pilot_user_id"]),
        "can_delete": manager or str(r["pilot_user_id"]) == g.user.id,
    } for r in rows])


@bp.delete("/task-plans/<plan_id>")
@require_user
def delete_task_plan(plan_id: str):
    """Supprime pour de bon un plan de Claude : son pilote ou un manager du workspace. 404 si l'utilisateur ne le voit
    pas, 403 s'il le voit sans pouvoir le supprimer (chef d'équipe)."""
    _uuid_or_404(plan_id, "plan")
    with connection() as conn:
        row = conn.execute(
            "select workspace_id::text as wid, pilot_user_id::text as pilot from clockifai_private.task_plans "
            "where id = %s", (plan_id,),
        ).fetchone()
        role = workspace_role(row["wid"], g.user.id) if row else None
        if role is None:
            abort(404, "plan not found")
        mine = row["pilot"] == g.user.id
        if not mine and role not in MANAGER_ROLES:
            leads = conn.execute(
                "select 1 from public.team_scope where workspace_id = %s and manager_id = %s and user_id = %s",
                (row["wid"], g.user.id, row["pilot"]),
            ).fetchone()
            abort(403 if leads else 404, "only the pilot or a manager deletes a plan" if leads else "plan not found")
        conn.execute("delete from clockifai_private.task_plans where id = %s", (plan_id,))
        conn.commit()
    return "", 204
