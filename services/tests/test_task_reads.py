"""Lecture des tâches par une IA (plans/28-lecture-des-taches-par-une-ia.md) : filtres de la liste et référence
d'une tâche, sans base."""

from __future__ import annotations

from datetime import UTC, datetime

import pytest

from app.services.task_reads import (
    LIMIT_DEFAULT,
    LIMIT_MAX,
    Filters,
    ReadError,
    as_uuid,
    parse_filters,
    parse_moment,
    parse_ref,
)

TASK_ID = "6f1c2b8e-9d3a-4e5f-8a7b-0c1d2e3f4a5b"


def test_no_filter_gives_the_defaults():
    assert parse_filters({}) == Filters(project=None, remote_key=None, cwd=None, assignee=None, tag=None, stage=None,
                                        limit=LIMIT_DEFAULT)


@pytest.mark.parametrize("raw, expected", [
    ("2026-12-01", datetime(2026, 12, 1, tzinfo=UTC)),
    ("2026-12-01T08:30:00", datetime(2026, 12, 1, 8, 30, tzinfo=UTC)),
    ("2026-12-01T08:30:00Z", datetime(2026, 12, 1, 8, 30, tzinfo=UTC)),
    ("2026-12-01T08:30:00+01:00", datetime(2026, 12, 1, 7, 30, tzinfo=UTC)),
    ("2026-12-01T08:30:00.123456+00:00", datetime(2026, 12, 1, 8, 30, 0, 123456, tzinfo=UTC)),
])
def test_closed_since_is_an_iso_moment_in_utc(raw, expected):
    assert parse_moment(raw) == expected
    assert parse_filters({"closed_since": f" {raw} "}).closed_since == expected


@pytest.mark.parametrize("raw", ["hier", "2026-13-01", "01/12/2026", "2026-12-01T25:00"])
def test_other_moments_are_refused(raw):
    with pytest.raises(ReadError, match="closed_since"):
        parse_filters({"closed_since": raw})


def test_closed_tasks_have_no_stage_filter():
    assert parse_filters({"closed_since": ""}).closed_since is None
    with pytest.raises(ReadError, match="open tasks"):
        parse_filters({"closed_since": "2026-12-01", "stage": "todo"})


def test_filters_are_trimmed_and_blank_ones_ignored():
    f = parse_filters({"project": "  Appli  ", "tag": " Confiable à une IA ", "assignee": "  ", "stage": "",
                       "remote_key": "github.com/acme/appli", "cwd": "/Users/y/dev/appli"})
    assert (f.project, f.tag, f.assignee, f.stage) == ("Appli", "Confiable à une IA", None, None)
    assert (f.remote_key, f.cwd) == ("github.com/acme/appli", "/Users/y/dev/appli")


@pytest.mark.parametrize(("raw", "expected"), [("me", "me"), ("ME", "me"), ("None", "none"), ("Marc", "Marc"),
                                               ("marc@acme.fr", "marc@acme.fr")])
def test_assignee_keywords_are_normalized_names_are_kept(raw, expected):
    assert parse_filters({"assignee": raw}).assignee == expected


@pytest.mark.parametrize("stage", ["todo", "in_progress"])
def test_known_stages(stage):
    assert parse_filters({"stage": stage}).stage == stage


@pytest.mark.parametrize("stage", ["done", "TODO", "en cours"])
def test_other_stages_are_refused(stage):
    with pytest.raises(ReadError, match="stage"):
        parse_filters({"stage": stage})


@pytest.mark.parametrize(("raw", "expected"), [("1", 1), ("20", 20), (str(LIMIT_MAX), LIMIT_MAX)])
def test_limit(raw, expected):
    assert parse_filters({"limit": raw}).limit == expected


@pytest.mark.parametrize("raw", ["0", str(LIMIT_MAX + 1), "-1", "dix", "2.5"])
def test_limit_out_of_range_is_refused(raw):
    with pytest.raises(ReadError, match="limit"):
        parse_filters({"limit": raw})


def test_too_long_values_are_refused():
    with pytest.raises(ReadError, match="tag too long"):
        parse_filters({"tag": "x" * 201})
    with pytest.raises(ReadError, match="cwd too long"):
        parse_filters({"cwd": "/" + "x" * 1000})
    assert parse_filters({"cwd": "/" + "x" * 999}).cwd


@pytest.mark.parametrize(("ref", "expected"), [
    ("CLK-42", ("number", 42)),
    ("clk-7", ("number", 7)),
    (" CLK-42 ", ("number", 42)),
    (TASK_ID, ("id", TASK_ID)),
    (TASK_ID.upper(), ("id", TASK_ID)),
])
def test_a_task_is_read_by_key_or_id(ref, expected):
    assert parse_ref(ref, "CLK") == expected


@pytest.mark.parametrize("ref", ["", "42", "ENG-42", "XCLK-42", "CLK-", "CLK-42-export",
                                 "https://github.com/acme/appli/issues/42"])
def test_anything_else_is_no_task(ref):
    assert parse_ref(ref, "CLK") is None


def test_the_key_follows_the_prefix_of_the_workspace():
    assert parse_ref("ENG-42", "ENG") == ("number", 42)
    assert parse_ref("CLK-42", "ENG") is None


def test_as_uuid():
    assert as_uuid(TASK_ID) == TASK_ID
    assert as_uuid("Appli") is None
    assert as_uuid(None) is None
