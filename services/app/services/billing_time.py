"""Règle de durée du workspace (Paramètres › Arrondi des durées), comme `core/billing_time.dart` de l'app : arrondi au
plus proche entrée par entrée, ou minimum par séance de travail (plans/22-minimum-facture.md). Chaque client est
facturé pour lui-même (docs/architecture/donnees.md, « Temps facturé »)."""

from __future__ import annotations

from collections import defaultdict

_NOTES = {
    "fr": {
        "nearest": "Durées arrondies au plus proche multiple de {minutes} min, entrée par entrée : une entrée très "
                   "courte peut compter 0.",
        "minimum": "Chaque séance de travail pour un client compte au moins {minutes} min, puis son temps réel : "
                   "2 min comptent {minutes} min. Une séance, c'est le travail d'une personne ou d'un agent Claude "
                   "pour ce client, sans pause de plus de {minutes} min.",
    },
    "en": {
        "nearest": "Durations rounded to the nearest multiple of {minutes} min, entry by entry: a very short entry may "
                   "count as 0.",
        "minimum": "Each work session for a client counts at least {minutes} min, then its actual time: 2 min count "
                   "as {minutes} min. A session is one person's or Claude agent's work for that client, with no break "
                   "longer than {minutes} min.",
    },
}


def round_seconds(seconds: int, minutes: int) -> int:
    """Arrondi au pas du workspace, à la demi-valeur supérieure (comme `roundSeconds` de l'app)."""
    if minutes <= 0:
        return seconds
    step = minutes * 60
    return (seconds + step // 2) // step * step


def rule_note(lang: str, minutes: int, mode: str | None) -> str | None:
    """La règle appliquée, en une phrase pour les rapports ; None sans arrondi."""
    if minutes <= 0:
        return None
    notes = _NOTES.get(lang, _NOTES["fr"])
    return notes["minimum" if mode == "minimum" else "nearest"].format(minutes=minutes)


def apply_rule(rows: list[dict], minutes: int, mode: str | None) -> None:
    """Remplace `duration_seconds` des lignes de `report_rows.detailed_rows` par la durée retenue.

    Au plus proche : chaque entrée arrondie. Minimum : par personne et par client, les entrées facturables triées par
    début forment des séances ; une entrée qui commence plus de [minutes] après la fin des précédentes en ouvre une
    nouvelle. Une séance compte au moins [minutes], sinon la somme de ses durées ; le complément va à sa première
    entrée. Le temps non facturable garde sa durée."""
    if minutes <= 0:
        return
    if mode != "minimum":
        for r in rows:
            r["duration_seconds"] = round_seconds(r["duration_seconds"] or 0, minutes)
        return
    step = minutes * 60
    groups: dict[tuple, list[dict]] = defaultdict(list)
    for r in rows:
        if r["billable"]:
            groups[(r["user_id"], r["client_id"])].append(r)
    for group in groups.values():
        group.sort(key=lambda r: r["start_at"])
        sessions: list[list[dict]] = []
        end = None
        for r in group:
            if not sessions or (r["start_at"] - end).total_seconds() > step:
                sessions.append([])
                end = r["end_at"]
            sessions[-1].append(r)
            end = max(end, r["end_at"])
        for session in sessions:
            total = sum(r["duration_seconds"] or 0 for r in session)
            if 0 < total < step:
                session[0]["duration_seconds"] = (session[0]["duration_seconds"] or 0) + step - total
