-- 0039 — Enregistrements de réunions et d'appels (plans/26-enregistrements-plaud.md, lot 1). Exécuté en tant que
-- supabase_admin : tables du schéma privé.
--
-- Plaud est lu sur le Mac de la personne par `plaud_oauth` (API interne de web.plaud.ai), qui envoie à
-- `POST /api/recordings` le début, la durée, le titre et le dossier de ses enregistrements : ni audio, ni
-- transcription, ni résumé. Hors API et hors réplication : les titres ne descendent sur aucun appareil, ni chez les
-- managers ; `GET /api/traces` les rend à leur seul propriétaire, et l'app en tire des propositions dans
-- « Aujourd'hui ». Un enregistrement n'est gardé qu'une fois par workspace, personne et source, même renommé ou
-- déplacé ; absent d'un envoi qui couvre sa date, il est marqué supprimé, et rétabli s'il revient.
create table if not exists clockifai_private.recordings (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  source text not null check (source ~ '^[a-z][a-z0-9_-]{1,30}$'),
  external_id text not null check (char_length(external_id) between 1 and 200),
  started_at timestamptz not null,
  duration_seconds integer not null check (duration_seconds between 0 and 86400),
  title text not null default '' check (char_length(title) <= 500),
  folder text not null default '' check (char_length(folder) <= 500),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (workspace_id, user_id, source, external_id)
);
create index if not exists recordings_day_idx on clockifai_private.recordings(workspace_id, user_id, started_at)
  where deleted_at is null;

alter table clockifai_private.recordings owner to postgres;
revoke all on clockifai_private.recordings from public, anon, authenticated, powersync_role;
alter table clockifai_private.recordings enable row level security;

drop trigger if exists recordings_updated_at on clockifai_private.recordings;
create trigger recordings_updated_at before update on clockifai_private.recordings
  for each row execute function public.set_updated_at();

-- Dossier de l'enregistreur → projet (et tâche), tenu par la personne (`/api/traces/recording-folders`). Le dossier
-- le plus précis l'emporte (`Prospection/Aqc`, sinon `Prospection`) ; sans correspondance, la proposition n'a pas de
-- projet : rien n'est deviné. Un dossier vide (enregistrements non classés) ne se range pas.
create table if not exists clockifai_private.recording_folders (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  source text not null check (source ~ '^[a-z][a-z0-9_-]{1,30}$'),
  folder text not null check (char_length(folder) between 1 and 500),
  project_id uuid not null references public.projects(id) on delete cascade,
  task_id uuid references public.tasks(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
-- Un dossier renommé sur l'enregistreur en changeant seulement de casse (`fidwork` → `Fidwork`) garde sa correspondance.
create unique index if not exists recording_folders_folder_key
  on clockifai_private.recording_folders(workspace_id, user_id, source, lower(folder));

alter table clockifai_private.recording_folders owner to postgres;
revoke all on clockifai_private.recording_folders from public, anon, authenticated, powersync_role;
alter table clockifai_private.recording_folders enable row level security;

drop trigger if exists recording_folders_updated_at on clockifai_private.recording_folders;
create trigger recording_folders_updated_at before update on clockifai_private.recording_folders
  for each row execute function public.set_updated_at();
