-- 0044 — Date de fermeture d'une tâche (plans/28-lecture-des-taches-par-une-ia.md, lot 5 ; issue GitHub #6).
-- Exécuté en tant que postgres.
--
-- `closed_at` : moment où la tâche a été fermée, terminée (`status = 'done'`) ou supprimée (`deleted_at`), pour
-- `GET /api/tasks?closed_since=…`. `updated_at` ne le dit pas : une migration ou un job le change aussi. Posée
-- seulement par le trigger ci-dessous, jamais par l'app (absente du schéma du client) : nulle pour une tâche ouverte,
-- l'heure du serveur à chaque fermeture (terminée, supprimée, ou restaurée encore terminée).
--
-- Tâches déjà fermées : supprimées, la date de suppression ; terminées, la fin de la dernière entrée de temps de la
-- tâche ou de ses sous-tâches (à défaut `updated_at`), faute de mieux. `set_updated_at` est suspendu le temps de ce
-- rattrapage, pour ne pas dater ces tâches d'aujourd'hui.

begin;

alter table public.tasks add column if not exists closed_at timestamptz;

alter table public.tasks disable trigger tasks_updated_at;
update public.tasks t
   set closed_at = coalesce(
         t.deleted_at,
         (select max(coalesce(e.end_at, e.start_at)) from public.time_entries e
           where e.deleted_at is null
             and (e.task_id = t.id or e.task_id in (select s.id from public.tasks s where s.parent_id = t.id))),
         t.updated_at)
 where t.closed_at is null and (t.status = 'done' or t.deleted_at is not null);
alter table public.tasks enable trigger tasks_updated_at;

-- `clock_timestamp()` plutôt que `now()` : le job de clôture ferme plusieurs tâches dans une même transaction, et la
-- liste se lit par pages dans l'ordre de `closed_at`.
create or replace function public.tasks_closed_at()
returns trigger language plpgsql set search_path = public as $$
declare
  closed constant boolean := new.status = 'done' or new.deleted_at is not null;
begin
  if not closed then
    new.closed_at := null;
  elsif tg_op = 'INSERT'
     or (old.status = 'done') is distinct from (new.status = 'done')
     or (old.deleted_at is null) is distinct from (new.deleted_at is null) then
    new.closed_at := clock_timestamp();
  else
    new.closed_at := old.closed_at;
  end if;
  return new;
end $$;

drop trigger if exists tasks_closed_at on public.tasks;
create trigger tasks_closed_at before insert or update on public.tasks
  for each row execute function public.tasks_closed_at();

create index if not exists tasks_closed_idx on public.tasks (project_id, closed_at)
  where parent_id is null and closed_at is not null;

commit;
