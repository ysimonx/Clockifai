-- 0038 — Tâches : personne assignée, priorité, échéance (plans/25-assignation-priorite-echeance.md). Exécuté en tant
-- que postgres.
--
-- `assignee_id` : un humain du workspace (jamais un agent), nul = personne. `priority` : `low`, `medium`, `high` ou
-- `urgent`, nulle = sans priorité. `due_on` : échéance (date sans heure). Colonnes nullables : rien à « toucher »
-- pour PowerSync, elles valent nul partout.

alter table public.tasks
  add column if not exists assignee_id uuid references auth.users(id) on delete set null,
  add column if not exists priority text check (priority in ('low', 'medium', 'high', 'urgent')),
  add column if not exists due_on date;

create index if not exists tasks_assignee_idx on public.tasks (workspace_id, assignee_id)
  where assignee_id is not null and deleted_at is null;

-- Garde (remplace 0033) : mêmes règles ; un membre change aussi la personne assignée, la priorité et l'échéance de
-- n'importe quelle tâche. La personne assignée doit être un humain du workspace, pour tout le monde (managers et
-- serveur compris) : vérifiée avant le retour anticipé.
create or replace function public.tasks_guard()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  free constant text[] := array['description', 'stage', 'assignee_id', 'priority', 'due_on', 'number', 'updated_at'];
begin
  if new.assignee_id is not null
     and (tg_op = 'INSERT' or new.assignee_id is distinct from old.assignee_id)
     and not exists (select 1 from public.workspace_members m
                      where m.workspace_id = new.workspace_id and m.user_id = new.assignee_id
                        and m.kind <> 'agent' and m.deleted_at is null) then
    raise exception 'check_violation: a task is assigned to a person of its workspace'
      using errcode = '23514';
  end if;
  if auth.uid() is null or public.is_manager(new.workspace_id) then
    return new; -- service_role / triggers internes / managers
  end if;
  if tg_op = 'INSERT' then
    if new.status <> 'active' or new.estimate_seconds is not null or new.deleted_at is not null then
      raise exception 'insufficient_privilege: members create active tasks without estimate'
        using errcode = '42501';
    end if;
  elsif new.workspace_id is distinct from old.workspace_id
     or new.project_id is distinct from old.project_id
     or new.parent_id is distinct from old.parent_id
     or new.estimate_seconds is distinct from old.estimate_seconds
     or new.status is distinct from old.status
     or new.deleted_at is distinct from old.deleted_at
     or new.created_by is distinct from old.created_by then
    raise exception 'insufficient_privilege: only managers can move, estimate, close or delete a task'
      using errcode = '42501';
  elsif not (old.created_by is not distinct from auth.uid() and public.can_create_task(old.workspace_id, old.project_id))
     and (to_jsonb(new) - free) is distinct from (to_jsonb(old) - free) then
    raise exception 'insufficient_privilege: members only change the description, stage, assignee, priority and due date of a task'
      using errcode = '42501';
  end if;
  return new;
end $$;
