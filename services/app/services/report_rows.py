"""Lignes des rapports détaillés : exports (`routes/exports.py`) et rapports partagés (`services/shared_reports.py`)."""

from __future__ import annotations

from datetime import date, datetime, time, timedelta, tzinfo

from .billing_time import apply_rule

# Valeur des filtres project_id et client_id pour « Sans projet » / « Sans client » (comme `noneFilter` de l'app).
NONE = "none"


def detailed_rows(conn, workspace_id: str, start: date, end: date, tz: tzinfo, filters: dict) -> list[dict]:
    """Une ligne par entrée terminée du workspace, du jour [start] au jour [end] inclus (minuits du fuseau [tz]),
    avec personne, client, projet, tâche et sous-tâche, ticket du client de la tâche, tags et usage IA. [filters] : user_id, user_ids, project_id,
    client_id, billable (« true » / « false »), member_kind (« human » / « agent »). project_id [NONE] : entrées sans projet ;
    client_id [NONE] : entrées sans client (sans projet, ou projet sans client)."""
    sql = """
        select te.id, te.user_id, te.project_id, p.client_id, te.start_at, te.end_at, te.duration_seconds,
               te.description, te.billable,
               -- Entrée saisie avant que son projet ou son membre ait un taux : le taux actuel (catalog.entryRate).
               coalesce(te.hourly_rate_cents, p.hourly_rate_cents, wm.hourly_rate_cents) as hourly_rate_cents,
               wm.display_name as user_name, wm.email as user_email,
               wm.kind as user_kind,
               -- Tâche de premier niveau, et sous-tâche s'il y a lieu (plans/16-sous-taches.md).
               p.name as project_name, c.name as client_name, coalesce(pt.name, t.name) as task_name,
               case when pt.id is not null then t.name end as subtask_name,
               -- Ticket du client de la tâche de premier niveau (plans/19-tickets-clients.md).
               case when pt.id is not null then pt.ticket_url else t.ticket_url end as ticket_url,
               case when pt.id is not null then pt.ticket_key else t.ticket_key end as ticket_key,
               coalesce(string_agg(tg.name, ', ' order by tg.name), '') as tags,
               -- Usage IA des entrées d'agent (plan 10, D17) : tokens et coût estimé, en millionièmes de dollar.
               -- sum() d'entiers rend un numeric (Decimal en Python) : ramené en bigint pour les calculs en float.
               (select sum(au.input_tokens + au.output_tokens + au.cache_write_5m_tokens + au.cache_write_1h_tokens
                           + au.cache_read_tokens)::bigint
                  from public.agent_usage au where au.time_entry_id = te.id and au.deleted_at is null) as ai_tokens,
               (select sum(au.cost_micros)::bigint
                  from public.agent_usage au where au.time_entry_id = te.id and au.deleted_at is null) as ai_cost_micros
          from public.time_entries te
          left join public.workspace_members wm on wm.workspace_id = te.workspace_id and wm.user_id = te.user_id
          left join public.projects p on p.id = te.project_id
          left join public.clients c on c.id = p.client_id
          left join public.tasks t on t.id = te.task_id
          left join public.tasks pt on pt.id = t.parent_id
          left join public.time_entry_tags tet on tet.time_entry_id = te.id
          left join public.tags tg on tg.id = tet.tag_id
         where te.workspace_id = %(wid)s and te.deleted_at is null and te.end_at is not null
           and te.start_at >= %(start)s and te.start_at < %(end)s
    """
    # Bornes au minuit du fuseau de la personne, pas à celui de la session Postgres.
    params: dict = {"wid": workspace_id, "start": datetime.combine(start, time.min, tz),
                    "end": datetime.combine(end + timedelta(days=1), time.min, tz)}
    if filters.get("user_id"):
        sql += " and te.user_id = %(user_id)s"
        params["user_id"] = filters["user_id"]
    if filters.get("project_id") == NONE:
        sql += " and te.project_id is null"
    elif filters.get("project_id"):
        sql += " and te.project_id = %(project_id)s"
        params["project_id"] = filters["project_id"]
    if filters.get("user_ids"):
        sql += " and te.user_id = any(%(user_ids)s::uuid[])"
        params["user_ids"] = filters["user_ids"]
    if filters.get("client_id") == NONE:
        sql += " and p.client_id is null"
    elif filters.get("client_id"):
        sql += " and p.client_id = %(client_id)s"
        params["client_id"] = filters["client_id"]
    if filters.get("billable") in ("true", "false"):
        sql += " and te.billable = %(billable)s"
        params["billable"] = filters["billable"] == "true"
    if filters.get("member_kind") in ("human", "agent"):
        sql += " and wm.kind = %(member_kind)s"
        params["member_kind"] = filters["member_kind"]
    sql += (" group by te.id, wm.display_name, wm.email, wm.kind, wm.hourly_rate_cents, p.name, p.client_id, p.hourly_rate_cents,"
            " c.name, t.name, t.ticket_url, t.ticket_key, pt.id, pt.name, pt.ticket_url, pt.ticket_key"
            " order by te.start_at")
    return conn.execute(sql, params).fetchall()


def billed_rows(conn, workspace_id: str, start: date, end: date, tz: tzinfo, filters: dict, *, minutes: int,
                mode: str | None) -> list[dict]:
    """[detailed_rows], durées selon la règle de durée du workspace (`billing_time.apply_rule`). Un filtre par projet ne
    coupe pas une séance du minimum : les séances se forment sur tout le client, puis le filtre s'applique."""
    project = filters.get("project_id")
    if minutes > 0 and mode == "minimum" and project:
        rows = detailed_rows(conn, workspace_id, start, end, tz, {k: v for k, v in filters.items() if k != "project_id"})
        apply_rule(rows, minutes, mode)
        if project == NONE:
            return [r for r in rows if r["project_id"] is None]
        return [r for r in rows if str(r["project_id"]) == str(project)]
    rows = detailed_rows(conn, workspace_id, start, end, tz, filters)
    apply_rule(rows, minutes, mode)
    return rows
