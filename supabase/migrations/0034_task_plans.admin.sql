-- 0034 — Plans de Claude (plans/23-fiche-de-tache.md, lot 3). Exécuté en tant que supabase_admin : table du schéma
-- privé.
--
-- Réglage du workspace `agent_plans` (admins, désactivé par défaut) : Claude envoie le plan qu'il a fait valider
-- (outil `save_plan` du plugin), et Flask ne le garde que si le réglage est activé. La migration « touche » les lignes
-- pour que la colonne soit répliquée (petite table) ; côté app, la colonne Drift reste nullable.
alter table public.workspaces add column if not exists agent_plans boolean not null default false;
update public.workspaces set agent_plans = agent_plans;

-- Le texte des plans : hors API, hors réplication, lu et supprimé par Flask seulement (`GET /api/tasks/<id>/plans`,
-- `DELETE /api/task-plans/<id>`). Rattaché comme un commit à l'entrée d'agent de la session qui couvre l'heure
-- (`time_entry_id`, recalculé à chaque passage de la session) : il suit la tâche de l'entrée, même nommée après coup.
-- Un plan réenregistré dans la même session (même fichier) remplace le précédent. Supprimé avec son entrée (purge des
-- entrées effacées) ; un plan jamais rattaché part avec les événements bruts, après 30 jours.
create table if not exists clockifai_private.task_plans (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces(id) on delete cascade,
  pilot_user_id uuid not null references auth.users(id) on delete cascade,
  session_id text not null check (char_length(session_id) between 1 and 200),
  time_entry_id uuid references public.time_entries(id) on delete cascade,
  file_name text not null check (char_length(file_name) between 1 and 255),
  title text check (char_length(title) <= 120),
  content text not null check (octet_length(content) <= 200000),
  saved_at timestamptz not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (workspace_id, pilot_user_id, session_id, file_name)
);
create index if not exists task_plans_entry_idx on clockifai_private.task_plans(time_entry_id);

alter table clockifai_private.task_plans owner to postgres;
revoke all on clockifai_private.task_plans from public, anon, authenticated, powersync_role;
alter table clockifai_private.task_plans enable row level security;

drop trigger if exists task_plans_updated_at on clockifai_private.task_plans;
create trigger task_plans_updated_at before update on clockifai_private.task_plans
  for each row execute function public.set_updated_at();

-- L'événement brut `session_plan` ne garde que le nom du fichier et le titre (vides si le réglage est désactivé).
alter table clockifai_private.activity_events drop constraint if exists activity_events_kind_check;
alter table clockifai_private.activity_events add constraint activity_events_kind_check check (kind in (
  'prompt', 'agent_tool', 'agent_stop', 'agent_wait', 'session_start', 'session_end', 'session_task',
  'session_description', 'agent_usage', 'session_plan', 'focus_start', 'focus_alive', 'focus_end', 'edit', 'terminal',
  'commit', 'presence'));
