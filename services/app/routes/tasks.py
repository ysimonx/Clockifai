"""Fiche d'une tâche, partie en ligne (plans/23-fiche-de-tache.md, lot 1).

  GET /api/tasks/<id>/code → {commits}

Commits rattachés à la tâche ou à l'une de ses sous-tâches par l'entrée d'agent de leur session
(`code_commits.time_entry_id`), comme les lit déjà tout membre du workspace (`code_commits_select`). Le plan 09 y
ajoutera branches et demandes de fusion.
"""

from __future__ import annotations

import uuid

from flask import Blueprint, abort, g, jsonify

from ..auth import require_user, workspace_role
from ..db import fetch_all, fetch_one
from ..services.code_links import commit_url

bp = Blueprint("tasks", __name__)

_MAX_COMMITS = 200


def _task_workspace(task_id: str) -> str:
    """Workspace de la tâche, si elle existe et que l'utilisateur en est membre ; 404 sinon, sans distinguer."""
    try:
        uuid.UUID(task_id)
    except ValueError:
        abort(404, "task not found")
    row = fetch_one("select workspace_id::text as wid from public.tasks where id = %s and deleted_at is null", (task_id,))
    if row is None or workspace_role(row["wid"], g.user.id) is None:
        abort(404, "task not found")
    return row["wid"]


@bp.get("/<task_id>/code")
@require_user
def task_code(task_id: str):
    wid = _task_workspace(task_id)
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
