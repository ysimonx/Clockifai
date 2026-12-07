"""Règle de durée du workspace (plans/22-minimum-facture.md), mêmes cas que `app/test/billing_time_test.dart`."""

from __future__ import annotations

from datetime import UTC, datetime, timedelta

from app.services.billing_time import apply_rule, round_seconds, rule_note

NINE = datetime(2026, 11, 24, 9, tzinfo=UTC)


def work(start: int, end: int, *, client: str = "gotrust", user: str = "moi", billable: bool = True) -> dict:
    """Une ligne de rapport, en minutes depuis 9 h."""
    return {"user_id": user, "client_id": client, "billable": billable, "start_at": NINE + timedelta(minutes=start),
            "end_at": NINE + timedelta(minutes=end), "duration_seconds": (end - start) * 60}


def minutes(rows: list[dict]) -> list[int]:
    apply_rule(rows, 10, "minimum")
    return [r["duration_seconds"] // 60 for r in rows]


def test_rounding_like_the_app():
    assert [round_seconds(m * 60, 15) for m in (7, 8, 22, 23)] == [0, 900, 900, 1800]
    assert round_seconds(1234, 0) == 1234
    rows = [work(0, 4), work(10, 22)]
    apply_rule(rows, 10, "nearest")
    assert [r["duration_seconds"] // 60 for r in rows] == [0, 10]


def test_minimum_per_session():
    assert minutes([work(0, 2)]) == [10]
    assert minutes([work(0, 12)]) == [12]
    assert sum(minutes([work(0, 4), work(4, 8), work(8, 12)])) == 12
    assert minutes([work(0, 2), work(5, 9)]) == [6, 4], "2 min, pause 3, 4 min : 10 min, le complément à la première"
    assert sum(minutes([work(0, 1), work(8, 20)])) == 13
    assert sum(minutes([work(0, 12), work(13, 15)])) == 14
    assert sum(minutes([work(i * 9, i * 9 + 2) for i in range(7)])) == 14, "les pauses ne sont jamais comptées"
    assert minutes([work(0, 2), work(17, 19)]) == [10, 10], "une pause de plus de 10 min ouvre une séance"


def test_each_client_and_person_on_its_own():
    assert minutes([work(0, 2), work(0, 2, client="autre")]) == [10, 10]
    assert minutes([work(0, 2), work(1, 3, user="claude")]) == [10, 10]
    assert minutes([work(0, 2, billable=False)]) == [2], "le temps non facturable garde sa durée"


def test_rule_note():
    assert rule_note("fr", 0, "minimum") is None
    assert rule_note("fr", 10, "minimum").startswith("Chaque séance de travail pour un client compte au moins 10 min")
    assert "pause de plus de 10 min" in rule_note("fr", 10, "minimum")
    assert rule_note("en", 15, None).startswith("Durations rounded to the nearest multiple of 15 min")
