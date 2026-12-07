"""Liens vers la forge d'un dépôt, déduits de sa clé (`remote_key`, plan 10 D9 : `hôte/chemin` en minuscules).

Plan 23, lot 1 (commits d'une tâche) ; le plan 09 y ajoutera branches et demandes de fusion.
"""

from __future__ import annotations

import re

_SHA = re.compile(r"^[0-9a-f]{7,64}$")


def commit_url(remote_key: str | None, sha: str | None) -> str | None:
    """Page du commit sur GitHub, GitLab (y compris auto-hébergé, hôte `gitlab.…`) ou Bitbucket ; None
    pour un dépôt local (`local:…`) ou une forge inconnue."""
    if not remote_key or not sha or not _SHA.match(sha.lower()) or remote_key.startswith("local:"):
        return None
    host, _, path = remote_key.partition("/")
    if not path:
        return None
    if host == "github.com":
        return f"https://{host}/{path}/commit/{sha}"
    if host == "bitbucket.org":
        return f"https://{host}/{path}/commits/{sha}"
    if host.startswith("gitlab."):
        return f"https://{host}/{path}/-/commit/{sha}"
    return None
