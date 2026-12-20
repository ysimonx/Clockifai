"""Jetons d'API personnels (plan 10, D5) : un par poste, pour les hooks Claude Code, l'extension VSCode et le MCP.

  POST   /api/tokens          {workspace_id, name, scopes?}  → {id, name, scopes, token, agent_id}  (affiché une fois)
  GET    /api/tokens?workspace_id=…                 → ses jetons actifs (tous ceux du workspace pour un admin)
  DELETE /api/tokens/<id>?workspace_id=…            → révocation (le sien, ou n'importe lequel pour un admin)

Créer un jeton `["full"]` (défaut) crée aussi, s'il manque, l'agent Claude du pilote dans ce workspace (D14). L'app ne
s'en sert plus pour connecter un poste : c'est le lien de /api/claude/link (plans/21-installation-simple-du-plugin.md).
Elle crée en revanche les jetons `["tasks:read"]` d'un outil qui ne fait que lire les tâches (ticket #4), sans agent.
"""

from __future__ import annotations

from flask import Blueprint, abort, g, jsonify, request

from ..auth import ADMIN_ROLES, TOKEN_SCOPES, clean_scopes, require_user, require_workspace
from ..db import connection, fetch_all
from ..services.agents import issue_token

bp = Blueprint("tokens", __name__)


@bp.post("")
@require_user
@require_workspace()
def create_token():
    body = request.get_json(silent=True) or {}
    scopes = clean_scopes(body.get("scopes", ["full"]))
    if scopes is None:
        abort(400, f"scopes must be a non-empty list of {', '.join(TOKEN_SCOPES)} (full alone)")
    name = (body.get("name") or ("Poste" if scopes == ["full"] else "Lecture des tâches")).strip()[:80]
    with connection() as conn:
        issued = issue_token(conn, g.workspace_id, g.user.id, name, scopes)
        conn.commit()
    return jsonify(issued), 201


@bp.get("")
@require_user
@require_workspace()
def list_tokens():
    everyone = g.workspace_role in ADMIN_ROLES
    rows = fetch_all(
        """
        select t.id, t.name, t.scopes, t.user_id, m.display_name as user_name, t.created_at, t.last_used_at
          from clockifai_private.api_tokens t
          left join public.workspace_members m on m.workspace_id = t.workspace_id and m.user_id = t.user_id
         where t.workspace_id = %(wid)s and t.revoked_at is null and (%(everyone)s or t.user_id = %(uid)s)
         order by t.created_at
        """,
        {"wid": g.workspace_id, "uid": g.user.id, "everyone": everyone},
    )
    return jsonify(tokens=[{
        **r, "id": str(r["id"]), "user_id": str(r["user_id"]),
        "created_at": r["created_at"].isoformat(),
        "last_used_at": r["last_used_at"].isoformat() if r["last_used_at"] else None,
    } for r in rows])


@bp.delete("/<token_id>")
@require_user
@require_workspace()
def revoke_token(token_id: str):
    everyone = g.workspace_role in ADMIN_ROLES
    with connection() as conn:
        n = conn.execute(
            "update clockifai_private.api_tokens set revoked_at = now() "
            "where id = %(id)s and workspace_id = %(wid)s and revoked_at is null and (%(everyone)s or user_id = %(uid)s)",
            {"id": token_id, "wid": g.workspace_id, "uid": g.user.id, "everyone": everyone},
        ).rowcount
        conn.commit()
    if not n:
        abort(404, "token not found")
    return jsonify(revoked=True)
