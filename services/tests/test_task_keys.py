"""Clés de tâche « CLK-42 » (plans/04-tickets.md §3) : mêmes cas que app/test/task_keys_test.dart."""

from app.services.task_keys import task_key, task_number, task_numbers


def test_key():
    assert task_key("CLK", 42) == "CLK-42"


def test_numbers_in_text():
    assert task_numbers("CLK-42 : export, voir aussi clk-7", "CLK") == [42, 7]
    assert task_numbers("clk-42-ajout-export", "CLK") == [42], "nom de branche"
    assert task_numbers("yannick/CLK-42", "CLK") == [42]
    assert task_numbers("XCLK-42 CLK-420 CLK42 CLK-", "CLK") == [420], "bornes"
    assert task_numbers("CLK-42 puis CLK-42", "CLK") == [42]
    assert task_numbers(None, "CLK") == []
    assert task_numbers("ACME-3 et CLK-3", "ACME") == [3]


def test_key_alone():
    assert task_number("CLK-42", "CLK") == 42
    assert task_number(" clk-42 ", "CLK") == 42
    for other in ("CLK-42a", "ENG-42", "https://acme.atlassian.net/browse/CLK-42", "CLK-", "", None, "CLK-1234567890"):
        assert task_number(other, "CLK") is None
