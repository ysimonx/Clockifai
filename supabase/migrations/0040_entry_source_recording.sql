-- 0040 — Entrée de temps venue d'un enregistrement (plans/26-enregistrements-plaud.md, lot 1).
--
-- Une proposition de « Aujourd'hui » tirée d'un enregistrement (réunion, appel) devient, une fois confirmée, une
-- entrée `source = 'recording'`, posée par l'app comme `app` et `activity`. `source_ref` (`plaud:<identifiant>`) la
-- relie à son enregistrement : il n'est plus proposé, même si l'entrée est déplacée ou raccourcie. L'entrée se
-- corrige comme une autre ; sa source, elle, ne change plus (garde). Colonne nulle partout ailleurs : rien à toucher.
alter table public.time_entries drop constraint if exists time_entries_source_check;
alter table public.time_entries add constraint time_entries_source_check
  check (source in ('app', 'kiosk', 'activity', 'agent', 'recording'));
alter table public.time_entries add column if not exists source_ref text
  check (source_ref is null or char_length(source_ref) between 1 and 200);

-- Garde (remplace 0013) : l'app pose aussi la source `recording`.
create or replace function public.time_entries_guard()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  lock_date date;
  wid uuid;
  uid uuid;
  result public.time_entries;
begin
  if tg_op = 'DELETE' then
    result := old; wid := old.workspace_id; uid := old.user_id;
  else
    result := new; wid := new.workspace_id; uid := new.user_id;
  end if;

  if auth.uid() is null or public.guard_bypassed() then
    return result;
  end if;

  if tg_op = 'UPDATE' and (new.user_id is distinct from old.user_id or new.workspace_id is distinct from old.workspace_id) then
    raise exception 'invalid_operation: an entry cannot move to another person or workspace' using errcode = '42501';
  end if;
  if tg_op = 'INSERT' and public.is_agent_member(new.workspace_id, new.user_id) then
    raise exception 'insufficient_privilege: agent time is recorded by the server only' using errcode = '42501';
  end if;
  if tg_op = 'INSERT' and new.source is not null and new.source not in ('app', 'activity', 'recording') then
    raise exception 'insufficient_privilege: source % is set by the server only', new.source using errcode = '42501';
  end if;
  if tg_op = 'UPDATE' and new.source is distinct from old.source then
    raise exception 'insufficient_privilege: the source of an entry cannot change' using errcode = '42501';
  end if;

  if tg_op in ('INSERT', 'UPDATE') and new.user_id <> auth.uid()
     and new.end_at is null and new.deleted_at is null
     and (tg_op = 'INSERT' or old.end_at is not null) then
    raise exception 'timer_for_others: a timer cannot be started for someone else' using errcode = '42501';
  end if;

  if public.is_admin(wid) then
    return result;
  end if;

  if tg_op in ('UPDATE', 'DELETE') and old.locked then
    raise exception 'locked_entry: this time entry is locked' using errcode = '42501';
  end if;
  if tg_op = 'UPDATE' and new.locked is distinct from old.locked then
    raise exception 'insufficient_privilege: only admins can lock entries' using errcode = '42501';
  end if;
  if tg_op = 'INSERT' and new.locked then
    raise exception 'insufficient_privilege: only admins can lock entries' using errcode = '42501';
  end if;

  select lock_entries_before into lock_date from public.workspaces where id = wid;
  if lock_date is not null then
    if tg_op in ('UPDATE', 'DELETE') and public.user_local_date(old.start_at, old.user_id) < lock_date then
      raise exception 'locked_period: entries before % are locked', lock_date using errcode = '42501';
    end if;
    if tg_op in ('INSERT', 'UPDATE') and public.user_local_date(new.start_at, new.user_id) < lock_date then
      raise exception 'locked_period: entries before % are locked', lock_date using errcode = '42501';
    end if;
  end if;

  -- Pas d'ajout ni de déplacement d'entrée dans une période déjà approuvée (de la personne visée).
  if tg_op in ('INSERT', 'UPDATE') and exists (
    select 1 from public.timesheet_submissions s
     where s.workspace_id = wid and s.user_id = uid and s.status = 'approved' and s.deleted_at is null
       and public.user_local_date(new.start_at, uid) between s.period_start and s.period_end) then
    raise exception 'approved_period: this period has been approved' using errcode = '42501';
  end if;

  -- Une entrée facturée (facture non annulée) n'est plus modifiable.
  if tg_op in ('UPDATE', 'DELETE') and exists (
    select 1 from public.invoice_entries ie join public.invoices i on i.id = ie.invoice_id
     where ie.time_entry_id = old.id and i.status <> 'void' and i.deleted_at is null) then
    raise exception 'invoiced_entry: this entry has been invoiced' using errcode = '42501';
  end if;

  return result;
end $$;
