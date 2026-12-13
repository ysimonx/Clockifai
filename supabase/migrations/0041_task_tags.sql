-- 0041 — Étiquettes des tâches (plans/27-etiquettes-des-taches.md, ticket #1).
--
-- Les tâches prennent les étiquettes des entrées de temps (`tags`) : un seul catalogue par workspace. Tout membre pose
-- ou retire une étiquette sur une tâche, et en crée une nouvelle en la tapant ; renommer, recolorer, archiver et
-- supprimer restent aux managers (`tags_write`). Liaison supprimée physiquement, comme `time_entry_tags`.
create table if not exists public.task_tags (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces(id) on delete cascade,
  task_id uuid not null references public.tasks(id) on delete cascade,
  tag_id uuid not null references public.tags(id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (task_id, tag_id)
);
create index if not exists task_tags_workspace_idx on public.task_tags(workspace_id);
create index if not exists task_tags_tag_idx on public.task_tags(tag_id);

drop trigger if exists task_tags_updated_at on public.task_tags;
create trigger task_tags_updated_at before update on public.task_tags
  for each row execute function public.set_updated_at();

alter table public.task_tags enable row level security;

drop policy if exists task_tags_select on public.task_tags;
create policy task_tags_select on public.task_tags for select to authenticated
  using (public.is_member(workspace_id));

-- Une tâche et une étiquette non supprimées du même workspace (l'upsert du connecteur passe par ces deux contrôles).
drop policy if exists task_tags_write on public.task_tags;
create policy task_tags_write on public.task_tags for all to authenticated
  using (public.is_member(workspace_id))
  with check (
    public.is_member(workspace_id)
    and exists (select 1 from public.tasks t
                 where t.id = task_id and t.workspace_id = task_tags.workspace_id and t.deleted_at is null)
    and exists (select 1 from public.tags g
                 where g.id = tag_id and g.workspace_id = task_tags.workspace_id and g.deleted_at is null));

-- Un membre crée une étiquette active ; la modifier ou la supprimer reste aux managers. Réutiliser l'identifiant d'une
-- étiquette existante ferait passer l'upsert par la mise à jour : refusé.
drop policy if exists tags_insert_members on public.tags;
create policy tags_insert_members on public.tags for insert to authenticated
  with check (public.is_member(workspace_id) and not archived and deleted_at is null);

grant select, insert, update, delete on public.task_tags to authenticated;
grant select on public.task_tags to powersync_role;
grant all on public.task_tags to service_role;
