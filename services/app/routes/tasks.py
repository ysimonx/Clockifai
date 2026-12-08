"""Fiche d'une tâche, partie en ligne (plans/23-fiche-de-tache.md, lots 1 et 3).

  GET    /api/tasks/<id>/code    → {commits}
  GET    /api/tasks/<id>/plans   → {enabled, plans}
  DELETE /api/task-plans/<id>    → 204

Commits et plans de Claude sont rattachés à la tâche ou à l'une de ses sous-tâches par l'entrée d'agent de leur
session (`time_entry_id`). Les commits se lisent par tout membre du workspace, comme `code_commits_select` (le plan 09 y
ajoutera branches et demandes de fusion). Un plan se lit par son pilote, les managers et ses chefs d'équipe
(`team_scope`), et se supprime par son pilote ou un manager ; il n'apparaît nulle part ailleurs (rapports, factures,
exports, assistant).
"""

from __future__ import annotations

import uuid

from flask import Blueprint, abort, g, jsonify

from ..auth import MANAGER_ROLES, require_user, workspace_role
from ..db import connection, fetch_all, fetch_one
from ..services.code_links import commit_url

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
