-- 0032 — Numéro de tâche « CLK-42 » (exécuté en tant que supabase_admin : compteur dans le schéma privé).
-- Plans : plans/04-tickets.md (lot 0, §3) et plans/23-fiche-de-tache.md.
--
-- Préfixe par workspace (`workspaces.task_key_prefix`), numéro par workspace (une tâche déplacée d'un projet à
-- l'autre garde sa clé). Le numéro est toujours posé par le serveur : une valeur envoyée par un client est ignorée, à
-- la création comme ensuite, pour tout le monde. Une tâche créée hors ligne n'a pas de numéro avant son envoi.

-- 1. Préfixe : 2 à 10 lettres majuscules ou chiffres, commençant par une lettre. La migration « touche » les lignes
--    pour que la colonne soit répliquée (petite table).
alter table public.workspaces add column if not exists task_key_prefix text not null default 'CLK'
  check (task_key_prefix ~ '^[A-Z][A-Z0-9]{1,9}$');
update public.workspaces set task_key_prefix = task_key_prefix;

-- 2. Compteur par workspace, sur le modèle de invoice_counters (0008) : hors API, hors réplication.
create table if not exists clockifai_private.task_counters (
  workspace_id uuid primary key references public.workspaces(id) on delete cascade,
  last_value integer not null
);
alter table clockifai_private.task_counters owner to postgres;
revoke all on clockifai_private.task_counters from public, anon, authenticated, powersync_role;

-- 3. Numéro des tâches existantes, par ordre de création, workspace par workspace (effacées comprises : elles gardent
--    le leur). La mise à jour les resynchronise une fois.
alter table public.tasks add column if not exists number integer;
with n as (
  select id, row_number() over (partition by workspace_id order by created_at, id) as rn from public.tasks
)
update public.tasks t set number = n.rn from n where n.id = t.id and t.number is null;

insert into clockifai_private.task_counters (workspace_id, last_value)
select workspace_id, max(number) from public.tasks group by workspace_id
on conflict (workspace_id) do update set last_value = greatest(task_counters.last_value, excluded.last_value);

create unique index if not exists tasks_number_idx on public.tasks (workspace_id, number);

-- 4. Attribution. Un upsert rejoué par PowerSync passe aussi par le « before insert » : si la tâche existe déjà, elle
--    reprend son numéro au lieu d'en consommer un nouveau (pas de trou). Ensuite, le numéro ne change plus.
create or replace function public.tasks_number()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  n integer;
begin
  if tg_op = 'UPDATE' and old.number is not null then
    new.number := old.number;
    return new;
  end if;
  if tg_op = 'INSERT' then
    select t.number into n from public.tasks t where t.id = new.id;
    if n is not null then
      new.number := n;
      return new;
    end if;
  end if;
  insert into clockifai_private.task_counters (workspace_id, last_value) values (new.workspace_id, 1)
  on conflict (workspace_id) do update set last_value = task_counters.last_value + 1
  returning last_value into n;
  new.number := n;
  return new;
end $$;
alter function public.tasks_number() owner to postgres;

drop trigger if exists tasks_number on public.tasks;
create trigger tasks_number before insert or update on public.tasks
  for each row execute function public.tasks_number();
