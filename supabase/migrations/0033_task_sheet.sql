-- 0033 — Fiche de tâche : description et étape (plans/23-fiche-de-tache.md, lot 2). Exécuté en tant que postgres.
--
-- `description` : texte Markdown, 20 000 caractères au plus. `stage` : étape d'une tâche ouverte, `todo` ou
-- `in_progress` (nulle = pas encore précisée, affichée « À faire ») ; le statut `active` / `done` ne change pas
-- (plans/04-tickets.md §4), « Terminée » reste `status = 'done'`, posé par un manager.
-- Colonnes nullables : rien à « toucher » pour PowerSync, elles valent nul partout.

alter table public.tasks
  add column if not exists description text check (char_length(description) <= 20000),
  add column if not exists stage text check (stage in ('todo', 'in_progress'));

-- Tout membre change la description et l'étape de n'importe quelle tâche du workspace ; la garde ci-dessous limite
-- les colonnes. Les politiques s'additionnent : managers (`tasks_write`) et créateur (`tasks_update_creator`) gardent
-- leurs droits.
drop policy if exists tasks_update_members on public.tasks;
create policy tasks_update_members on public.tasks for update to authenticated
  using (public.is_member(workspace_id)) with check (public.is_member(workspace_id));

-- Garde (remplace 0022) : mêmes règles, et un membre qui n'est ni manager ni le créateur de la tâche (sur un
-- projet où il peut créer des tâches, comme `tasks_update_creator`) ne change que la description et l'étape.
-- `number` est écarté de la comparaison : le trigger `tasks_number`, qui passe après, remet sa valeur. Une tâche
-- créée par le serveur (Claude, import) n'a pas d'auteur (`created_by` nul) : personne n'en est le créateur.
create or replace function public.tasks_guard()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  free constant text[] := array['description', 'stage', 'number', 'updated_at'];
begin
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
    raise exception 'insufficient_privilege: members only change the description and stage of a task'
      using errcode = '42501';
  end if;
  return new;
end $$;
