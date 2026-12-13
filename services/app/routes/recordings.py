"""Enregistrements de réunions et d'appels (plans/26-enregistrements-plaud.md, lot 1).

  POST   /api/recordings          {source, since?, recordings: […]}                  → {created, updated, deleted}
  GET    /api/recordings/folders?workspace_id=…                                      → {folders: […]}
  PUT    /api/recordings/folders  {workspace_id, source, folder, project_id, task_id?} → correspondance
  DELETE /api/recordings/folders?workspace_id=…&source=…&folder=…                    → 204

`POST` : envoyé par `plaud_oauth` depuis le Mac de la personne, avec son jeton `clk_…` (ou un JWT et `workspace_id`).
Rien que le début, la durée, le titre et le dossier ; un enregistrement renommé ou déplacé est mis à jour, jamais
dédoublé. Avec `since`, ceux de la personne commencés depuis cette date et absents de l'envoi sont marqués supprimés.
Les enregistrements ne sont lus que par leur propriétaire (`GET /api/traces`) ; les correspondances dossier → projet
sont les siennes.
"""

from __future__ import annotations

from flask import Blueprint, abort, g, jsonify, request

from ..auth import require_user, require_user_or_token, require_workspace
from ..db import connection, fetch_all, fetch_one
from ..services import recordings as rec

bp = Blueprint("recordings", __name__)


@bp.post("")
@require_user_or_token
def receive():
    try:
        batch = rec.parse_batch(request.get_json(silent=True))
    except rec.RecordingError as err:
        abort(400, str(err))
    ids = [r.external_id for r in batch.recordings]
    params = {
        "wid": g.workspace_id, "uid": g.user.id, "source": batch.source, "ids": ids,
        "starts": [r.started_at for r in batch.recordings],
        "durations": [r.duration_seconds for r in batch.recordings],
        "titles": [r.title for r in batch.recordings],
        "folders": [r.folder for r in batch.recordings],
    }
    with connection() as conn:
        counts = conn.execute(
            """
            with incoming as (
              select * from unnest(%(ids)s::text[], %(starts)s::timestamptz[], %(durations)s::int[],
                                   %(titles)s::text[], %(folders)s::text[])
                as t(external_id, started_at, duration_seconds, title, folder)
            ), saved as (
              insert into clockifai_private.recordings as r
                (workspace_id, user_id, source, external_id, started_at, duration_seconds, title, folder)
              select %(wid)s, %(uid)s, %(source)s, external_id, started_at, duration_seconds, title, folder
                from incoming
              on conflict (workspace_id, user_id, source, external_id) do update
                 set started_at = excluded.started_at, duration_seconds = excluded.duration_seconds,
                     title = excluded.title, folder = excluded.folder, deleted_at = null
               where (r.started_at, r.duration_seconds, r.title, r.folder)
                     is distinct from (excluded.started_at, excluded.duration_seconds, excluded.title, excluded.folder)
                  or r.deleted_at is not null
              returning (xmax = 0) as inserted
            )
            select count(*) filter (where inserted) as created, count(*) filter (where not inserted) as updated
              from saved
            """,
            params,
        ).fetchone()
        deleted = 0
        if batch.since is not None:
            deleted = conn.execute(
                """
                update clockifai_private.recordings set deleted_at = now()
                 where workspace_id = %(wid)s and user_id = %(uid)s and source = %(source)s and deleted_at is null
                   and started_at >= %(since)s and external_id <> all(%(ids)s::text[])
                """,
                {**params, "since": batch.since},
            ).rowcount
        conn.commit()
    return jsonify(created=counts["created"], updated=counts["updated"], deleted=deleted)


def load_mappings(workspace_id: str, user_id: str) -> dict[str, dict[str, dict]]:
    """Correspondances encore valables (projet ni supprimé ni archivé ; tâche du même projet, non supprimée), par
    source puis par dossier."""
    rows = fetch_all(
        """
        select f.source, f.folder, f.project_id::text as project_id,
               case when t.id is not null then f.task_id::text end as task_id
          from clockifai_private.recording_folders f
          join public.projects p on p.id = f.project_id and p.deleted_at is null and not p.archived
          left join public.tasks t on t.id = f.task_id and t.project_id = f.project_id and t.deleted_at is null
         where f.workspace_id = %s and f.user_id = %s
        """,
        (workspace_id, user_id),
    )
    out: dict[str, dict[str, dict]] = {}
    for r in rows:
        out.setdefault(r["source"], {})[r["folder"]] = {
            "folder": r["folder"], "project_id": r["project_id"], "task_id": r["task_id"],
        }
    return out


@bp.get("/folders")
@require_user
@require_workspace()
def folders():
    seen = fetch_all(
        """
        select source, folder, count(*)::int as recordings, max(started_at) as last_started_at
          from clockifai_private.recordings
         where workspace_id = %s and user_id = %s and deleted_at is null and folder <> ''
         group by source, folder
        """,
        (g.workspace_id, g.user.id),
    )
    mappings = load_mappings(g.workspace_id, g.user.id)
    out: dict[tuple[str, str], dict] = {}
    for s in seen:
        out[(s["source"], s["folder"].casefold())] = {
            "source": s["source"], "folder": s["folder"], "recordings": s["recordings"],
            "last_started_at": s["last_started_at"].isoformat(),
            "mapping": rec.resolve_folder(s["folder"], mappings.get(s["source"], {})),
        }
    for source, by_folder in mappings.items():
        for folder, mapping in by_folder.items():
            out.setdefault((source, folder.casefold()), {
                "source": source, "folder": folder, "recordings": 0, "last_started_at": None, "mapping": mapping,
            })
    return jsonify(folders=sorted(out.values(), key=lambda f: (f["source"], f["folder"].casefold())))


def _source_and_folder(values) -> tuple[str, str]:
    source = values.get("source")
    if source not in rec.SOURCES:
        abort(400, f"source must be one of {sorted(rec.SOURCES)}")
    folder = rec.normalize_folder(values.get("folder"))
    if not folder:
        abort(400, "folder is required")
    return source, folder


@bp.put("/folders")
@require_user
@require_workspace()
def put_folder():
    body = request.get_json(silent=True) or {}
    source, folder = _source_and_folder(body)
    project = fetch_one(
        "select id from public.projects where id::text = %s and workspace_id = %s and deleted_at is null and not archived",
        (str(body.get("project_id") or ""), g.workspace_id),
    )
    if project is None:
        abort(400, "project_id must be an active project of the workspace")
    task_id = body.get("task_id")
    if task_id is not None and fetch_one(
        "select 1 from public.tasks where id::text = %s and project_id = %s and deleted_at is null",
        (str(task_id), project["id"]),
    ) is None:
        abort(400, "task_id must be a task of the project")
    with connection() as conn:
        conn.execute(
            """
            insert into clockifai_private.recording_folders (workspace_id, user_id, source, folder, project_id, task_id)
            values (%s, %s, %s, %s, %s, %s)
            on conflict (workspace_id, user_id, source, lower(folder)) do update
               set folder = excluded.folder, project_id = excluded.project_id, task_id = excluded.task_id
            """,
            (g.workspace_id, g.user.id, source, folder, project["id"], task_id),
        )
        conn.commit()
    return jsonify(source=source, folder=folder, project_id=str(project["id"]), task_id=task_id)


@bp.delete("/folders")
@require_user
@require_workspace()
def delete_folder():
    source, folder = _source_and_folder(request.args)
    with connection() as conn:
        conn.execute(
            """
            delete from clockifai_private.recording_folders
             where workspace_id = %s and user_id = %s and source = %s and lower(folder) = lower(%s)
            """,
            (g.workspace_id, g.user.id, source, folder),
        )
        conn.commit()
    return "", 204
