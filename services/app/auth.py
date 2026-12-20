"""Vérification du JWT Supabase et contrôle d'appartenance au workspace.

Le client Flutter envoie `Authorization: Bearer <access_token Supabase>`.
On vérifie la signature (HS256 secret partagé, ou JWKS si clés asymétriques),
puis l'appartenance active au workspace visé via workspace_members.

Les hooks Claude Code, l'extension VSCode et le MCP envoient à la place un jeton personnel
`Authorization: Bearer clk_…` (plan 10, D5), lié à un utilisateur et un workspace. Ses portées (`api_tokens.scopes`,
ticket #4) : `{full}` pour un poste, `{tasks:read}` pour un outil qui ne fait que lire les tâches.
"""

from __future__ import annotations

import hashlib
import secrets
from dataclasses import dataclass
from functools import wraps

import jwt
from flask import abort, current_app, g, request

from .db import connection, fetch_one

API_TOKEN_PREFIX = "clk_"

# Portées d'un jeton personnel (ticket #4), une liste par jeton : en ajouter une (`tasks:write`…) ne touche ni la base
# ni les jetons existants. `full`, le jeton d'un poste, ne se combine avec aucune autre. Une route n'accepte que
# `full`, sauf si elle en admet d'autres.
TOKEN_SCOPES = ("full", "tasks:read")
READ_TASKS = ("full", "tasks:read")


def clean_scopes(value) -> list[str] | None:
    """Portées demandées pour un nouveau jeton, ou None si invalides : une liste non vide de portées connues, sans
    doublon ; `full` seule."""
    if not isinstance(value, list) or not value or not all(isinstance(s, str) and s in TOKEN_SCOPES for s in value):
        return None
    scopes = sorted(set(value))
    if "full" in scopes and len(scopes) > 1:
        return None
    return scopes

MANAGER_ROLES = ("owner", "admin", "manager")
ADMIN_ROLES = ("owner", "admin")


@dataclass(frozen=True)
class CurrentUser:
    id: str
    email: str | None
    role: str  # rôle Supabase (authenticated / service_role)


def decode_token(token: str) -> dict:
    secret = current_app.config["SUPABASE_JWT_SECRET"]
    options = {"require": ["exp", "sub"]}
    if secret:
        return jwt.decode(token, secret, algorithms=["HS256"], audience="authenticated", options=options)
    jwks_client = jwt.PyJWKClient(current_app.config["SUPABASE_JWKS_URL"])
    key = jwks_client.get_signing_key_from_jwt(token).key
    return jwt.decode(token, key, algorithms=["ES256", "RS256", "EdDSA"], audience="authenticated", options=options)


def require_user(fn):
    """Décorateur : exige un JWT Supabase valide ; expose g.user."""

    @wraps(fn)
    def wrapper(*args, **kwargs):
        header = request.headers.get("Authorization", "")
        if not header.startswith("Bearer "):
            abort(401, "missing bearer token")
        try:
            claims = decode_token(header[7:].strip())
        except jwt.PyJWTError as exc:
            abort(401, f"invalid token: {exc}")
        g.user = CurrentUser(id=claims["sub"], email=claims.get("email"), role=claims.get("role", "authenticated"))
        return fn(*args, **kwargs)

    return wrapper


def workspace_role(workspace_id: str, user_id: str) -> str | None:
    row = fetch_one(
        """
        select role from public.workspace_members
         where workspace_id = %(wid)s and user_id = %(uid)s and status = 'active' and deleted_at is null
        """,
        {"wid": workspace_id, "uid": user_id},
    )
    return row["role"] if row else None


def readable_user_ids(conn, workspace_id: str, user_id: str) -> list[str]:
    """Personnes dont un membre (hors managers) lit le temps, comme la RLS : lui-même, son équipe s'il est chef
    d'équipe (team_scope) et son agent Claude (pilots_agent)."""
    rows = conn.execute(
        """
        select user_id::text as id from public.team_scope where workspace_id = %(wid)s and manager_id = %(uid)s
        union
        select user_id::text from public.workspace_members
         where workspace_id = %(wid)s and kind = 'agent' and agent_owner_id = %(uid)s and deleted_at is null
        """,
        {"wid": workspace_id, "uid": user_id},
    ).fetchall()
    return sorted({user_id, *(r["id"] for r in rows)})


def new_api_token() -> str:
    """`clk_` + 32 caractères hexadécimaux : le préfixe permet de repérer un jeton qui fuit dans un dépôt."""
    return API_TOKEN_PREFIX + secrets.token_hex(16)


def hash_token(token: str) -> str:
    return hashlib.sha256(token.encode()).hexdigest()


def require_user_or_token(fn=None, *, scopes: tuple[str, ...] = ("full",)):
    """JWT Supabase (l'app) ou jeton personnel `clk_…` (hooks, extension, MCP). Expose g.user et g.workspace_id.

    Avec un JWT, le workspace vient du paramètre `workspace_id` (query ou JSON), dont l'utilisateur doit être
    membre actif. Avec un jeton, c'est celui du jeton, et son propriétaire doit en être encore membre actif ; sa
    portée doit être dans [scopes] (`full` seulement par défaut : une route nouvelle est fermée aux jetons restreints),
    sinon 403 avant toute lecture, sans dire si la ressource existe : il passe si l'une de ses portées est admise.
    `@require_user_or_token` ou `@require_user_or_token(scopes=READ_TASKS)`."""
    if fn is None:
        return lambda f: require_user_or_token(f, scopes=scopes)

    @wraps(fn)
    def wrapper(*args, **kwargs):
        header = request.headers.get("Authorization", "")
        if not header.startswith("Bearer "):
            abort(401, "missing bearer token")
        token = header[7:].strip()
        g.token_id = None
        if token.startswith(API_TOKEN_PREFIX):
            with connection() as conn:
                row = conn.execute(
                    """
                    select t.id, t.user_id, t.workspace_id, t.scopes, m.role
                      from clockifai_private.api_tokens t
                      join public.workspace_members m on m.workspace_id = t.workspace_id and m.user_id = t.user_id
                     where t.token_hash = %s and t.revoked_at is null
                       and m.status = 'active' and m.deleted_at is null and m.kind = 'human'
                    """,
                    (hash_token(token),),
                ).fetchone()
                if row is None:
                    abort(401, "invalid or revoked token")
                if not set(row["scopes"]) & set(scopes):
                    abort(403, "token scope does not allow this")
                conn.execute("update clockifai_private.api_tokens set last_used_at = now() where id = %s", (row["id"],))
                conn.commit()
            g.user = CurrentUser(id=str(row["user_id"]), email=None, role="api_token")
            g.workspace_id, g.workspace_role, g.token_id = str(row["workspace_id"]), row["role"], str(row["id"])
            return fn(*args, **kwargs)
        try:
            claims = decode_token(token)
        except jwt.PyJWTError as exc:
            abort(401, f"invalid token: {exc}")
        g.user = CurrentUser(id=claims["sub"], email=claims.get("email"), role=claims.get("role", "authenticated"))
        wid = request.args.get("workspace_id") or (request.get_json(silent=True) or {}).get("workspace_id")
        if not wid:
            abort(400, "workspace_id is required")
        role = workspace_role(wid, g.user.id)
        if role is None:
            abort(403, "not a member of this workspace")
        g.workspace_id, g.workspace_role = wid, role
        return fn(*args, **kwargs)

    return wrapper


def require_workspace(min_role: str = "member"):
    """Vérifie que g.user appartient au workspace passé en paramètre `workspace_id` (query ou JSON)."""

    def decorator(fn):
        @wraps(fn)
        def wrapper(*args, **kwargs):
            wid = request.args.get("workspace_id") or (request.get_json(silent=True) or {}).get("workspace_id")
            if not wid:
                abort(400, "workspace_id is required")
            role = workspace_role(wid, g.user.id)
            if role is None:
                abort(403, "not a member of this workspace")
            if min_role == "manager" and role not in MANAGER_ROLES:
                abort(403, "manager role required")
            if min_role == "admin" and role not in ADMIN_ROLES:
                abort(403, "admin role required")
            g.workspace_id = wid
            g.workspace_role = role
            return fn(*args, **kwargs)

        return wrapper

    return decorator
