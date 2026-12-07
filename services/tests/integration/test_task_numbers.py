"""Numéro de tâche « CLK-42 » (migration 0032, plans/04-tickets.md §3) : posé par le serveur, immuable, sans trou."""

from __future__ import annotations

import pytest

from .test_backend import rest, signup, upsert
from .test_task_creation import _add_member, _project, _task

pytestmark = pytest.mark.skipif(__import__("os").environ.get("INTEGRATION") != "1", reason="INTEGRATION=1 requis")


@pytest.fixture(scope="module")
def ws():
    """Un workspace neuf (numéros à partir de 1) : « numa » owner, « nils » simple membre."""
    owner_t, _ = signup("numa")
    _, rows = rest("GET", "workspace_members?select=workspace_id", owner_t)
    wid = rows[0]["workspace_id"]
    nils_t, nils = signup("nils")
    _add_member(owner_t, wid, nils, "nils")
    return {"wid": wid, "owner": owner_t, "nils": nils_t, "pid": _project(owner_t, wid), "other": _project(owner_t, wid)}


def _number(ws, task_id: str) -> int | None:
    _, rows = rest("GET", f"tasks?id=eq.{task_id}&select=number", ws["owner"])
    return rows[0]["number"]


def test_numbers_follow_each_other_whatever_the_client_sends(ws):
    first, second = _task(ws["wid"], ws["pid"]), _task(ws["wid"], ws["pid"], number=999)
    assert upsert("tasks", ws["nils"], first)[0] == 201
    assert upsert("tasks", ws["owner"], second)[0] == 201
    assert (_number(ws, first["id"]), _number(ws, second["id"])) == (1, 2)
    _, rows = rest("GET", f"workspaces?id=eq.{ws['wid']}&select=task_key_prefix", ws["owner"])
    assert rows == [{"task_key_prefix": "CLK"}]


def test_a_replayed_upsert_keeps_its_number_without_a_gap(ws):
    body = _task(ws["wid"], ws["pid"])
    assert upsert("tasks", ws["nils"], body)[0] == 201
    n = _number(ws, body["id"])
    # Rejeu par PowerSync (réponse perdue), même avec un numéro dans la ligne locale.
    assert upsert("tasks", ws["nils"], body)[0] == 200
    assert upsert("tasks", ws["nils"], {**body, "number": 1})[0] == 200
    assert _number(ws, body["id"]) == n
    after = _task(ws["wid"], ws["pid"])
    assert upsert("tasks", ws["nils"], after)[0] == 201
    assert _number(ws, after["id"]) == n + 1


def test_the_number_never_changes_and_follows_a_moved_task(ws):
    body = _task(ws["wid"], ws["pid"])
    assert upsert("tasks", ws["owner"], body)[0] == 201
    n = _number(ws, body["id"])
    status, rows = rest("PATCH", f"tasks?id=eq.{body['id']}", ws["owner"], {"number": 7, "project_id": ws["other"]})
    assert status == 200 and (rows[0]["number"], rows[0]["project_id"]) == (n, ws["other"])


def test_the_prefix_is_checked(ws):
    for bad in ("clk", "C", "1CLK", "CLK-", "ABCDEFGHIJK"):
        status, err = rest("PATCH", f"workspaces?id=eq.{ws['wid']}", ws["owner"], {"task_key_prefix": bad})
        assert status >= 400 and err["code"] == "23514", bad
    status, rows = rest("PATCH", f"workspaces?id=eq.{ws['wid']}", ws["owner"], {"task_key_prefix": "ACME"})
    assert status == 200 and rows[0]["task_key_prefix"] == "ACME"
    # Un membre ne change pas le préfixe (workspaces_update : admins).
    status, rows = rest("PATCH", f"workspaces?id=eq.{ws['wid']}", ws["nils"], {"task_key_prefix": "NILS"})
    assert status == 200 and rows == []


def test_workspaces_are_numbered_separately(ws):
    other_t, _ = signup("numo")
    _, rows = rest("GET", "workspace_members?select=workspace_id", other_t)
    wid = rows[0]["workspace_id"]
    body = _task(wid, _project(other_t, wid))
    assert upsert("tasks", other_t, body)[0] == 201
    _, rows = rest("GET", f"tasks?id=eq.{body['id']}&select=number", other_t)
    assert rows == [{"number": 1}]
