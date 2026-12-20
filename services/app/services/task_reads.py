"""Lecture des tâches par une IA (plans/28-lecture-des-taches-par-une-ia.md) : filtres de la liste des tâches ouvertes
(ou fermées depuis une date, issue #6) d'un projet et référence d'une tâche (clé « CLK-42 » ou id). Fonctions pures,
testées sans base ; les requêtes sont dans routes/tasks.py.
"""

from __future__ import annotations

import uuid
from collections.abc import Mapping
from dataclasses import dataclass
from datetime import UTC, datetime

from .task_keys import task_number

STAGES = ("todo", "in_progress")
LIMIT_DEFAULT = 50
LIMIT_MAX = 100
TEXT_MAX = 200  # nom de projet, de personne ou de tag, dossier ; clé du dépôt
PATH_MAX = 1000


class ReadError(ValueError):
    """Paramètre refusé : 400, avec ce message."""


@dataclass(frozen=True)
class Filters:
    project: str | None  # nom (sans casse) ou id
    remote_key: str | None
    cwd: str | None
    assignee: str | None  # « me », « none », ou nom ou email d'un membre
    tag: str | None  # nom, sans casse
    stage: str | None  # « todo » (étape vide comprise) ou « in_progress »
    limit: int
    closed_since: datetime | None = None  # fermées (terminées ou supprimées) depuis ce moment, au lieu des ouvertes


def _text(args: Mapping[str, str], name: str, size: int = TEXT_MAX) -> str | None:
    value = (args.get(name) or "").strip()
    if len(value) > size:
        raise ReadError(f"{name} too long")
    return value or None


def parse_filters(args: Mapping[str, str]) -> Filters:
    stage = _text(args, "stage")
    if stage is not None and stage not in STAGES:
        raise ReadError("stage must be todo or in_progress")
    raw_limit = _text(args, "limit")
    limit = LIMIT_DEFAULT
    if raw_limit is not None:
        if not raw_limit.isdigit() or not 1 <= int(raw_limit) <= LIMIT_MAX:
            raise ReadError(f"limit must be between 1 and {LIMIT_MAX}")
        limit = int(raw_limit)
    assignee = _text(args, "assignee")
    if assignee is not None and assignee.lower() in ("me", "none"):
        assignee = assignee.lower()
    closed_since = parse_moment(_text(args, "closed_since"))
    if closed_since is not None and stage is not None:
        raise ReadError("stage only applies to open tasks")
    return Filters(project=_text(args, "project"), remote_key=_text(args, "remote_key"),
                   cwd=_text(args, "cwd", PATH_MAX), assignee=assignee, tag=_text(args, "tag"), stage=stage,
                   limit=limit, closed_since=closed_since)


def parse_moment(value: str | None) -> datetime | None:
    """Date ISO (« 2026-12-01 », minuit UTC) ou date et heure ISO (« 2026-12-01T08:00:00+01:00 » ; sans décalage,
    UTC), rendue en UTC."""
    if value is None:
        return None
    try:
        moment = datetime.fromisoformat(value)
    except ValueError:
        raise ReadError("closed_since must be an ISO date or date-time") from None
    return (moment if moment.tzinfo else moment.replace(tzinfo=UTC)).astimezone(UTC)


def as_uuid(value: str | None) -> str | None:
    try:
        return str(uuid.UUID(value or ""))
    except ValueError:
        return None


def parse_ref(ref: str, prefix: str) -> tuple[str, str | int] | None:
    """(« id », uuid) ou (« number », 42) pour « CLK-42 » au préfixe du workspace ; None pour toute autre chose."""
    ref = (ref or "").strip()
    if (task_id := as_uuid(ref)) is not None:
        return "id", task_id
    number = task_number(ref, prefix)
    return ("number", number) if number is not None else None
