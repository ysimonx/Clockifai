"""Enregistrements de réunions et d'appels (plans/26-enregistrements-plaud.md).

L'enregistreur (Plaud) est lu sur le Mac de la personne par `plaud_oauth`, qui envoie le début, la durée, le titre et
le dossier de chaque enregistrement (`POST /api/recordings`) : ni audio, ni transcription, ni résumé. Ce module, sans
base, valide un envoi, range un enregistrement d'après les correspondances dossier → projet de la personne, et tire
de son titre la description proposée. Le titre est une donnée : il est nettoyé, jamais interprété.
"""

from __future__ import annotations

import re
import unicodedata
from dataclasses import dataclass
from datetime import UTC, datetime, timedelta

SOURCES = frozenset({"plaud"})
MAX_BATCH = 2000
MAX_TITLE = 500
MAX_FOLDER = 500
MAX_DURATION = 86400
# Un envoi avec `since` marque supprimés les enregistrements absents depuis cette date : pas plus d'un an en arrière.
MAX_SINCE = timedelta(days=366)

_CONTROL = re.compile(r"[\x00-\x1f\x7f]+")
_LEADING_GROUP = re.compile(r"^\s*\[([^\[\]]*)\]")
_DATE = re.compile(r"^\d{4}-\d{2}-\d{2}$")


class RecordingError(ValueError):
    """Envoi refusé (400)."""


@dataclass(frozen=True)
class Recording:
    external_id: str
    started_at: datetime
    duration_seconds: int
    title: str
    folder: str


@dataclass(frozen=True)
class Batch:
    source: str
    since: datetime | None
    recordings: list[Recording]


def _text(value, limit: int) -> str:
    text = unicodedata.normalize("NFC", str(value or ""))
    return _CONTROL.sub(" ", text).strip()[:limit]


def normalize_folder(value) -> str:
    """Chemin « Projets/Fidwork » : segments nettoyés (NFC, espaces), sans barre au début, à la fin ni en double."""
    parts = [_text(p, MAX_FOLDER) for p in str(value or "").split("/")]
    return "/".join(p for p in parts if p)[:MAX_FOLDER]


def _instant(value, field: str) -> datetime:
    if not isinstance(value, str):
        raise RecordingError(f"{field} must be an ISO 8601 date-time")
    try:
        parsed = datetime.fromisoformat(value)
    except ValueError:
        raise RecordingError(f"{field} must be an ISO 8601 date-time") from None
    if parsed.tzinfo is None:
        raise RecordingError(f"{field} must carry a time zone")
    return parsed.astimezone(UTC)


def parse_batch(body: dict, now: datetime | None = None) -> Batch:
    """Valide un envoi : `{source, since?, recordings: [{id, started_at, duration_seconds, title?, folder?}]}`.

    Un identifiant répété garde sa dernière version. Lève RecordingError si l'envoi est invalide."""
    now = now or datetime.now(UTC)
    if not isinstance(body, dict):
        raise RecordingError("a JSON object is required")
    source = body.get("source")
    if source not in SOURCES:
        raise RecordingError(f"source must be one of {sorted(SOURCES)}")
    since = None
    if body.get("since") is not None:
        since = _instant(body["since"], "since")
        if since < now - MAX_SINCE or since > now:
            raise RecordingError("since must be within the last year")
    raw = body.get("recordings")
    if not isinstance(raw, list):
        raise RecordingError("recordings must be a list")
    if len(raw) > MAX_BATCH:
        raise RecordingError(f"at most {MAX_BATCH} recordings per request")
    found: dict[str, Recording] = {}
    for i, item in enumerate(raw):
        if not isinstance(item, dict):
            raise RecordingError(f"recordings[{i}] must be an object")
        external_id = _text(item.get("id"), 201)
        if not external_id or len(external_id) > 200:
            raise RecordingError(f"recordings[{i}].id must hold 1 to 200 characters")
        duration = item.get("duration_seconds")
        if isinstance(duration, bool) or not isinstance(duration, (int, float)) or not 0 <= duration <= MAX_DURATION:
            raise RecordingError(f"recordings[{i}].duration_seconds must be between 0 and {MAX_DURATION}")
        found[external_id] = Recording(
            external_id=external_id,
            started_at=_instant(item.get("started_at"), f"recordings[{i}].started_at"),
            duration_seconds=round(duration),
            title=_text(item.get("title"), MAX_TITLE),
            folder=normalize_folder(item.get("folder")),
        )
    return Batch(source=source, since=since, recordings=list(found.values()))


def resolve_folder(folder: str, mappings: dict[str, dict]) -> dict | None:
    """Correspondance du dossier le plus précis : `Prospection/Aqc`, sinon `Prospection`. Aucune pour un dossier vide.

    Les clés de [mappings] sont des chemins normalisés ; la casse et les accents composés sont ignorés."""
    by_key = {normalize_folder(k).casefold(): v for k, v in mappings.items()}
    parts = normalize_folder(folder).split("/") if folder else []
    while parts:
        hit = by_key.get("/".join(parts).casefold())
        if hit is not None:
            return hit
        parts.pop()
    return None


def description_of(title: str, folder: str) -> str:
    """Titre sans les préfixes posés par la routine de rangement : `[Dossier][AAAA-MM-JJ][Interlocuteur] Sujet` donne
    `[Interlocuteur] Sujet`. Un groupe est retiré s'il porte le nom d'un des dossiers du chemin ou une date ; le
    premier qui n'est ni l'un ni l'autre (l'interlocuteur) arrête le nettoyage. Rien d'autre n'est touché."""
    names = {p.casefold() for p in normalize_folder(folder).split("/") if p}
    rest = _text(title, MAX_TITLE)
    while m := _LEADING_GROUP.match(rest):
        inner = _text(m.group(1), MAX_TITLE)
        if inner.casefold() not in names and not _DATE.match(inner):
            break
        rest = rest[m.end():].lstrip()
    return rest or _text(title, MAX_TITLE)


def ref_of(source: str, external_id: str) -> str:
    """Référence portée par l'entrée confirmée (`time_entries.source_ref`) : `plaud:<identifiant>`."""
    return f"{source}:{external_id}"
