"""Portées demandées pour un jeton personnel (ticket #4) : une liste, validée par Flask (la base n'exige qu'une liste
non vide, pour qu'une portée nouvelle ne demande aucune migration)."""

from app.auth import clean_scopes


def test_scopes_are_a_list_of_known_values():
    assert clean_scopes(["tasks:read"]) == ["tasks:read"]
    assert clean_scopes(["full"]) == ["full"]
    assert clean_scopes(["tasks:read", "tasks:read"]) == ["tasks:read"], "sans doublon"


def test_invalid_scopes_are_refused():
    for bad in ([], "tasks:read", None, ["admin"], [1], ["full", "tasks:read"], {"tasks:read": True}):
        assert clean_scopes(bad) is None, bad
