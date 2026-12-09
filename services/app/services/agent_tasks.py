"""Tâches des agents Claude (plan 10, D18 ; plan 16) : le sujet que Claude nomme devient une tâche du projet de
l'entrée, son étape une sous-tâche ; « préciser = renommer » plutôt qu'ajouter une tâche. Réglage « Tâches de
Claude » du pilote (`profiles.claude_tasks`). Appelé par process_session (activity.py), dans sa transaction.
"""

from __future__ import annotations

from dataclasses import dataclass
from datetime import datetime
from zoneinfo import ZoneInfo

from .profiles import DEFAULT_TZ, zone
from .task_keys import task_number
from .tickets import Ticket, ticket_task_name

TASK_NAME_MAX = 80


def task_name(payload: dict) -> str | None:
    """Nom de tâche donné par Claude (`session_task`, D18), espaces réduits et longueur bornée."""
    name = " ".join(str(payload.get("task_name") or "").split())[:TASK_NAME_MAX]
    return name or None


# Sujet d'une entrée : l'objectif, et l'étape s'il y en a une (plans/16-sous-taches.md). Le chronomètre (agent_clock)
# compare des sujets entiers : une nouvelle étape commence une nouvelle entrée, sur la sous-tâche de l'étape.
_STEP_SEP = "\u241f"


def session_subject(payload: dict) -> str | None:
    """Objectif et étape donnés par Claude (`session_task` `{task_name, step_name}`), en un seul sujet."""
    name = task_name(payload)
    step = " ".join(str(payload.get("step_name") or "").split())[:TASK_NAME_MAX]
    return f"{name}{_STEP_SEP}{step}" if name and step else name


def split_subject(subject: str | None) -> tuple[str | None, str | None]:
    """(objectif, étape) d'un sujet ; l'étape vaut None quand Claude n'en a pas donné."""
    if not subject:
        return None, None
    name, _, step = subject.partition(_STEP_SEP)
    return name, step or None


def subject_label(subject: str | None) -> str | None:
    """« Objectif · étape », pour décrire une entrée sans tâche possible."""
    name, step = split_subject(subject)
    return f"{name} · {step}" if step else name


_MONTHS = {"fr": ("janv.", "févr.", "mars", "avr.", "mai", "juin", "juil.", "août", "sept.", "oct.", "nov.", "déc."),
           "en": ("Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec")}


@dataclass(frozen=True)
class TaskPrefs:
    """Réglage « Tâches de Claude » du pilote (profiles.claude_tasks : subject, session, off), avec le fuseau et la
    langue des noms datés (D18)."""

    mode: str = "subject"
    tz: ZoneInfo = DEFAULT_TZ
    locale: str = "fr"


def task_prefs(conn, pilot_id: str) -> TaskPrefs:
    row = conn.execute("select claude_tasks, timezone, locale from public.profiles where id = %s", (pilot_id,)).fetchone()
    if not row:
        return TaskPrefs()
    return TaskPrefs(row["claude_tasks"] or "subject", zone(row["timezone"]),
                     "en" if (row["locale"] or "").startswith("en") else "fr")


def _lock_name(conn, project_id: str, name: str) -> None:
    """Deux sessions qui nomment le même sujet en même temps ne font qu'une tâche."""
    conn.execute("select pg_advisory_xact_lock(hashtextextended('task:' || %s || ':' || lower(%s), 0))",
                 (project_id, name))


def _task_named(conn, workspace_id: str, project_id: str, name: str, *, exclude: str | None = None,
                parent_id: str | None = None) -> str | None:
    """Tâche de ce nom au premier niveau du projet, ou sous-tâche de ce nom sous [parent_id] ; active de préférence,
    sinon terminée : reprendre un sujet le rouvre (reopen_task) plutôt que de le doubler (plan 20)."""
    row = conn.execute(
        "select id from public.tasks where workspace_id = %s and project_id = %s and lower(name) = lower(%s) "
        "and deleted_at is null and id is distinct from %s::uuid and parent_id is not distinct from %s::uuid "
        "order by status = 'active' desc, created_at limit 1",
        (workspace_id, project_id, name, exclude, parent_id),
    ).fetchone()
    return str(row["id"]) if row else None


def reopen_task(conn, task_id: str | None) -> None:
    """Claude reprend une tâche terminée, à la main ou après une semaine sans temps (plans/20-cloture-des-taches.md) :
    elle se rouvre, avec sa tâche si c'est une sous-tâche. N'écrit rien quand tout est déjà ouvert."""
    if task_id:
        conn.execute(
            "update public.tasks set status = 'active' where status = 'done' and deleted_at is null "
            "and id in (select %s::uuid union select parent_id from public.tasks where id = %s::uuid)",
            (task_id, task_id),
        )


def _create_task(conn, workspace_id: str, project_id: str, session_id: str, name: str,
                 parent_id: str | None = None, ticket: Ticket | None = None, *, pilot_id: str | None = None) -> str | None:
    """Nouvelle tâche (ou sous-tâche de [parent_id]), si le workspace laisse tout le monde en créer ; notée dans
    agent_tasks pour la session. [ticket] : la tâche d'un ticket client (plans/19-tickets-clients.md). Assignée au
    pilote de la session [pilot_id] s'il est toujours membre du workspace (plans/25-assignation-priorite-echeance.md)."""
    ws = conn.execute("select task_creation from public.workspaces where id = %s", (workspace_id,)).fetchone()
    if not ws or (ws["task_creation"] or "everyone") != "everyone":
        return None
    row = conn.execute(
        "insert into public.tasks (workspace_id, project_id, name, parent_id, ticket_url, ticket_key, assignee_id) "
        "select %(wid)s, id, %(name)s, %(parent)s, %(url)s, %(key)s, "
        "(select m.user_id from public.workspace_members m where m.workspace_id = %(wid)s and m.user_id = %(pilot)s "
        "and m.kind <> 'agent' and m.deleted_at is null) "
        "from public.projects where id = %(pid)s and workspace_id = %(wid)s and deleted_at is null returning id",
        {"wid": workspace_id, "name": name, "parent": parent_id, "url": ticket.url if ticket else None,
         "key": ticket.key if ticket else None, "pilot": pilot_id, "pid": project_id},
    ).fetchone()
    if row is None:
        return None
    conn.execute("insert into clockifai_private.agent_tasks (task_id, workspace_id, session_id, name) "
                 "values (%s, %s, %s, %s)", (row["id"], workspace_id, session_id, name))
    return str(row["id"])


def _own_task(conn, workspace_id: str, session_id: str, task_id: str | None, *, entry_id: str | None,
              whole_session: bool) -> dict | None:
    """La tâche [task_id] si le serveur l'a créée pour cette session, que personne ne l'a renommée, et qu'aucune autre
    entrée ne l'utilise (aucune entrée d'une autre session, en mode « une tâche par session »)."""
    if not task_id:
        return None
    row = conn.execute(
        "select t.id, t.project_id, a.name from clockifai_private.agent_tasks a join public.tasks t on t.id = a.task_id "
        "where a.task_id = %s and a.session_id = %s and a.workspace_id = %s and t.deleted_at is null and t.name = a.name",
        (task_id, session_id, workspace_id),
    ).fetchone()
    if row is None:
        return None
    if whole_session:
        used = conn.execute(
            "select 1 from public.time_entries te left join clockifai_private.agent_entries ae on ae.time_entry_id = te.id "
            "where te.task_id in (select id from public.tasks where id = %s or parent_id = %s) and te.deleted_at is null "
            "and ae.session_id is distinct from %s limit 1",
            (task_id, task_id, session_id),
        ).fetchone()
    else:
        used = conn.execute(
            "select 1 from public.time_entries where task_id in (select id from public.tasks where id = %s or parent_id = %s) "
            "and deleted_at is null and id is distinct from %s::uuid limit 1", (task_id, task_id, entry_id),
        ).fetchone()
    return None if used else row


def _rename(conn, task_id: str, name: str) -> None:
    conn.execute("update public.tasks set name = %s where id = %s", (name, task_id))
    conn.execute("update clockifai_private.agent_tasks set name = %s where task_id = %s", (name, task_id))


def _dated(conn, workspace_id: str, project_id: str, name: str, started_at: datetime, prefs: TaskPrefs,
           exclude: str | None = None) -> str:
    """Nom libre dans le projet : « Export PDF », sinon « Export PDF (25 oct.) », puis « Export PDF (25 oct., 2) »…"""
    if not _task_named(conn, workspace_id, project_id, name, exclude=exclude):
        return name
    day = started_at.astimezone(prefs.tz)
    month = _MONTHS[prefs.locale][day.month - 1]
    label = f"{month} {day.day}" if prefs.locale == "en" else f"{day.day} {month}"
    candidate, n = f"{name} ({label})", 2
    while _task_named(conn, workspace_id, project_id, candidate, exclude=exclude):
        candidate, n = f"{name} ({label}, {n})", n + 1
    return candidate


def subject_task(conn, workspace_id: str, session_id: str, project_id: str | None, name: str | None,
                 current_task_id: str | None, prefs: TaskPrefs, started_at: datetime, *,
                 entry_id: str | None = None, pilot_id: str | None = None) -> tuple[str | None, str | None]:
    """Tâche de l'entrée pour le sujet [name] nommé par Claude (D18), et tâche devenue vide à supprimer une fois
    l'entrée écrite. (None, None) sans projet, sans nom, en mode « off » ou sans droit de création : le nom décrit
    alors l'entrée. [entry_id] : entrée existante, dont la tâche peut être renommée (« préciser = renommer »)."""
    if not project_id or not name or prefs.mode == "off":
        return None, None
    _lock_name(conn, project_id, name)
    if prefs.mode == "session":
        # Une tâche par session, toujours nouvelle ; un nom plus précis la renomme.
        row = conn.execute(
            "select a.task_id from clockifai_private.agent_tasks a join public.tasks t on t.id = a.task_id "
            "where a.session_id = %s and a.workspace_id = %s and t.project_id = %s and t.deleted_at is null "
            "and t.parent_id is null order by a.created_at desc, t.created_at desc limit 1",
            (session_id, workspace_id, project_id),
        ).fetchone()
        if row:
            own = _own_task(conn, workspace_id, session_id, str(row["task_id"]), entry_id=entry_id, whole_session=True)
            if own and own["name"].casefold() != name.casefold():
                _rename(conn, str(own["id"]), _dated(conn, workspace_id, project_id, name, started_at, prefs,
                                                     exclude=str(own["id"])))
            return str(row["task_id"]), None
        return _create_task(conn, workspace_id, project_id, session_id,
                            _dated(conn, workspace_id, project_id, name, started_at, prefs), pilot_id=pilot_id), None

    # Une tâche par sujet : préciser le nom renomme la tâche créée pour cette entrée plutôt que d'en ajouter une.
    if entry_id and current_task_id and conn.execute(
        "select 1 from clockifai_private.agent_tasks a join public.tasks t on t.id = a.task_id "
        "where a.task_id = %s and a.session_id = %s and t.name <> a.name", (current_task_id, session_id),
    ).fetchone():
        return current_task_id, None  # tâche de l'entrée renommée à la main : c'est un choix humain, elle reste
    own = _own_task(conn, workspace_id, session_id, current_task_id, entry_id=entry_id,
                    whole_session=False) if entry_id else None
    existing = _task_named(conn, workspace_id, project_id, name)
    if own and own["name"].casefold() != name.casefold():
        if existing:
            return existing, str(own["id"])  # le sujet a déjà sa tâche : celle de l'entrée, vide, disparaît
        _rename(conn, str(own["id"]), name)
        return str(own["id"]), None
    if existing:
        return existing, None
    return _create_task(conn, workspace_id, project_id, session_id, name, pilot_id=pilot_id), None


def step_task(conn, workspace_id: str, session_id: str, project_id: str | None, parent_id: str | None,
              step: str | None, current_task_id: str | None, *, entry_id: str | None = None,
              pilot_id: str | None = None) -> tuple[str | None, str | None]:
    """Sous-tâche de l'étape [step] sous l'objectif [parent_id] (plans/16-sous-taches.md), reprise par son nom ou créée,
    et sous-tâche devenue vide à supprimer. Comme pour l'objectif, préciser l'étape renomme la sous-tâche créée pour
    cette entrée. (None, None) sans étape ou sans droit de création : l'entrée reste sur l'objectif."""
    if not project_id or not parent_id or not step:
        return None, None
    if conn.execute("select 1 from public.tasks where id = %s and parent_id is not null", (parent_id,)).fetchone():
        return None, None  # sous-tâche donnée par sa clé (« CLK-43 ») : un seul niveau, l'entrée y reste
    _lock_name(conn, parent_id, step)
    own = None
    if entry_id and current_task_id and current_task_id != parent_id:
        row = conn.execute(
            "select t.parent_id, t.name <> a.name as renamed from public.tasks t left join clockifai_private.agent_tasks a "
            "on a.task_id = t.id and a.session_id = %s where t.id = %s", (session_id, current_task_id),
        ).fetchone()
        if row and row["parent_id"] and str(row["parent_id"]) == parent_id:
            if row["renamed"]:
                return current_task_id, None  # sous-tâche renommée à la main : un choix humain, elle reste
            own = _own_task(conn, workspace_id, session_id, current_task_id, entry_id=entry_id, whole_session=False)
    existing = _task_named(conn, workspace_id, project_id, step, parent_id=parent_id)
    if own and own["name"].casefold() != step.casefold():
        if existing:
            return existing, str(own["id"])
        _rename(conn, str(own["id"]), step)
        return str(own["id"]), None
    if existing:
        return existing, None
    return _create_task(conn, workspace_id, project_id, session_id, step, parent_id=parent_id, pilot_id=pilot_id), None


def _ticket_row(conn, workspace_id: str, ticket: Ticket, project_id: str | None) -> dict | None:
    """Tâche de premier niveau du ticket (par sa clé, sinon par son URL), dans [project_id] ou dans tout l'espace
    (projets actifs) : active de préférence, sinon terminée (rouverte par reopen_task, plan 20), la plus ancienne
    d'abord."""
    match = "lower(t.ticket_key) = lower(%s)" if ticket.key else "t.ticket_url = %s"
    return conn.execute(
        "select t.id, t.project_id, t.name, t.ticket_url, a.name as agent_name from public.tasks t "
        "join public.projects p on p.id = t.project_id and p.deleted_at is null and not p.archived "
        "left join clockifai_private.agent_tasks a on a.task_id = t.id "
        f"where t.workspace_id = %s and t.parent_id is null and t.deleted_at is null and {match} "
        "and (%s::uuid is null or t.project_id = %s::uuid) order by t.status = 'active' desc, t.created_at limit 1",
        (workspace_id, ticket.key or ticket.url, project_id, project_id),
    ).fetchone()


def key_number(conn, workspace_id: str, ticket: Ticket) -> int | None:
    """Numéro d'une clé seule au préfixe du workspace (« CLK-42 », plans/23-fiche-de-tache.md) : elle désigne une tâche
    Clockifai, pas le ticket d'un client. None pour une URL ou une clé d'un autre préfixe."""
    if ticket.url or not ticket.key:
        return None
    row = conn.execute("select task_key_prefix from public.workspaces where id = %s", (workspace_id,)).fetchone()
    return task_number(ticket.key, row["task_key_prefix"]) if row else None


def numbered_task(conn, workspace_id: str, number: int) -> dict | None:
    """Tâche (ou sous-tâche) de ce numéro, non effacée, dans un projet actif."""
    return conn.execute(
        "select t.id, t.project_id from public.tasks t "
        "join public.projects p on p.id = t.project_id and p.deleted_at is null and not p.archived "
        "where t.workspace_id = %s and t.number = %s and t.deleted_at is null",
        (workspace_id, number),
    ).fetchone()


def ticket_task(conn, workspace_id: str, session_id: str, project_id: str | None, ticket: Ticket,
                title: str | None, *, may_move: bool = True, pilot_id: str | None = None) -> tuple[str, str] | None:
    """(projet, tâche) du ticket d'une session (plans/19-tickets-clients.md) : la tâche du ticket dans le projet de
    l'entrée, sinon (si [may_move]) celle d'un autre projet de l'espace, sinon une nouvelle dans le projet, nommée
    « ENG-123 · Titre ». Un titre donné après coup complète le nom de la tâche créée par le serveur (« ENG-123 »),
    jamais celui d'une tâche nommée à la main. None sans projet ni tâche existante, ou sans droit de création.
    Une clé au préfixe du workspace (« CLK-42 ») désigne la tâche Clockifai de ce numéro, sans en créer : inconnue, ou
    dans un autre projet que celui choisi à la main pour l'entrée, elle est ignorée (None)."""
    number = key_number(conn, workspace_id, ticket)
    if number is not None:
        row = numbered_task(conn, workspace_id, number)
        if row is None or (not may_move and project_id and str(row["project_id"]) != project_id):
            return None
        return str(row["project_id"]), str(row["id"])
    conn.execute("select pg_advisory_xact_lock(hashtextextended('ticket:' || %s || ':' || lower(%s), 0))",
                 (workspace_id, ticket.label))
    row = _ticket_row(conn, workspace_id, ticket, project_id) if project_id else None
    if row is None and (may_move or not project_id):
        row = _ticket_row(conn, workspace_id, ticket, None)
    if row is None:
        if not project_id:
            return None
        task_id = _create_task(conn, workspace_id, project_id, session_id, ticket_task_name(ticket, title),
                               ticket=ticket, pilot_id=pilot_id)
        return (project_id, task_id) if task_id else None
    task_id = str(row["id"])
    if ticket.url and not row["ticket_url"]:
        conn.execute("update public.tasks set ticket_url = %s where id = %s", (ticket.url, task_id))
    if title and row["name"] == ticket.label and row["agent_name"] == row["name"]:
        _rename(conn, task_id, ticket_task_name(ticket, title))
    return str(row["project_id"]), task_id


def root_task(conn, task_id: str | None) -> str | None:
    """La tâche de premier niveau : la tâche elle-même, ou le parent d'une sous-tâche."""
    if not task_id:
        return None
    row = conn.execute("select parent_id from public.tasks where id = %s", (task_id,)).fetchone()
    return str(row["parent_id"]) if row and row["parent_id"] else task_id


def valid_task(conn, workspace_id: str, project_id: str | None, task_id: str | None) -> tuple[str | None, str | None]:
    """Tâche donnée par la session (set_current_task) : le projet se déduit de la tâche ; un id inconnu est ignoré."""
    if task_id:
        row = conn.execute(
            "select project_id from public.tasks where id = %s and workspace_id = %s and deleted_at is null",
            (task_id, workspace_id),
        ).fetchone()
        if row:
            return str(row["project_id"]), task_id
    if project_id and conn.execute(
        "select 1 from public.projects where id = %s and workspace_id = %s and deleted_at is null",
        (project_id, workspace_id),
    ).fetchone():
        return project_id, None
    return None, None
