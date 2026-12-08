-- 0035 — Modes de budget et carnet d'heures (plans/24-suivi-de-budget.md, lot 1). Exécuté en tant que postgres.
--
-- `projects.budget_period` : comment lire le budget du projet.
--   total   : l'enveloppe, heures et montant pour toute la durée du projet (le comportement d'avant) ;
--   month   : forfait mensuel, les mêmes champs valent pour chaque mois civil, sans report ;
--   prepaid : carnet d'heures, le budget est la somme des recharges (`budget_credits`), le solde peut passer sous zéro.
-- La migration « touche » les lignes pour que la colonne soit répliquée ; côté app, la colonne Drift reste nullable.
alter table public.projects add column if not exists budget_period text not null default 'total'
  check (budget_period in ('total', 'month', 'prepaid'));
update public.projects set budget_period = budget_period;

-- Recharges d'un carnet d'heures : la date, les heures achetées (en secondes) et, pour mémoire, le prix payé. Gérées
-- par les managers, comme les budgets ; synchronisées par le flux `team_data`.
create table if not exists public.budget_credits (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces(id) on delete cascade,
  project_id uuid not null references public.projects(id) on delete cascade,
  credited_on date not null default current_date,
  seconds integer not null check (seconds > 0 and seconds <= 360000000),
  amount_cents bigint check (amount_cents >= 0),
  note text check (char_length(note) <= 500),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);
create index if not exists budget_credits_project_idx on public.budget_credits(workspace_id, project_id);
drop trigger if exists budget_credits_updated_at on public.budget_credits;
create trigger budget_credits_updated_at before update on public.budget_credits
  for each row execute function public.set_updated_at();

-- Une recharge reste sur un projet de son workspace, et ne change ni de workspace ni de projet.
create or replace function public.budget_credits_guard()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'UPDATE' and (new.workspace_id is distinct from old.workspace_id
                           or new.project_id is distinct from old.project_id) then
    raise exception 'invalid_operation: a budget credit cannot change workspace or project' using errcode = '42501';
  end if;
  if not exists (select 1 from public.projects p where p.id = new.project_id and p.workspace_id = new.workspace_id) then
    raise exception 'invalid_operation: project outside the workspace' using errcode = '42501';
  end if;
  return new;
end $$;
drop trigger if exists budget_credits_a_guard on public.budget_credits;
create trigger budget_credits_a_guard before insert or update on public.budget_credits
  for each row execute function public.budget_credits_guard();

-- Managers seulement, en lecture comme en écriture (les écritures du client passent par upsert : la politique SELECT
-- accepte la nouvelle ligne, cf. 0005).
alter table public.budget_credits enable row level security;
drop policy if exists budget_credits_select on public.budget_credits;
create policy budget_credits_select on public.budget_credits for select to authenticated
  using (public.is_manager(workspace_id));
drop policy if exists budget_credits_insert on public.budget_credits;
create policy budget_credits_insert on public.budget_credits for insert to authenticated
  with check (public.is_manager(workspace_id));
drop policy if exists budget_credits_update on public.budget_credits;
create policy budget_credits_update on public.budget_credits for update to authenticated
  using (public.is_manager(workspace_id)) with check (public.is_manager(workspace_id));

grant select, insert, update on public.budget_credits to authenticated;
grant select on public.budget_credits to powersync_role;
grant all on public.budget_credits to service_role;
