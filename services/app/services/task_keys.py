"""Clés de tâche « CLK-42 » (plans/04-tickets.md §3, plans/23-fiche-de-tache.md) : préfixe du workspace
(`workspaces.task_key_prefix`) et numéro posé par le serveur (`tasks.number`). Même analyse que dans l'app
(app/lib/core/task_keys.dart, mêmes cas de test).
"""

from __future__ import annotations

import re


def task_key(prefix: str, number: int) -> str:
    return f"{prefix}-{number}"


def _pattern(prefix: str) -> re.Pattern:
    # Bornée : « XCLK-42 » n'est pas « CLK-42 », « CLK-420 » non plus ; « clk-42-ajout-export » (branche) l'est.
    return re.compile(rf"(?<![A-Za-z0-9]){re.escape(prefix)}-(\d{{1,9}})(?!\d)", re.IGNORECASE)


def task_numbers(text: str | None, prefix: str) -> list[int]:
    """Numéros des clés citées dans [text] (message de commit, nom de branche, titre), sans doublon, dans l'ordre."""
    seen: list[int] = []
    for m in _pattern(prefix).finditer(text or ""):
        n = int(m.group(1))
        if n not in seen:
            seen.append(n)
    return seen


def task_number(key: str | None, prefix: str) -> int | None:
    """Numéro d'une clé donnée seule (« CLK-42 », « clk-42 ») ; None pour toute autre chose, une URL comprise."""
    m = re.fullmatch(rf"{re.escape(prefix)}-(\d{{1,9}})", (key or "").strip(), re.IGNORECASE)
    return int(m.group(1)) if m else None
