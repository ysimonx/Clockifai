-- 0037 — Page « Suivi de budget » d'un client (plans/24-suivi-de-budget.md, lot 2). Exécuté en tant que supabase_admin.
--
-- Un rapport enregistré est soit un rapport (`report`, plan 18), soit le suivi de budget d'un client (`budget`) : son
-- lien public montre les budgets des projets du client, ses tickets et, en option, le détail des entrées de la
-- période. Il exige `filters.client_id`, un client et non « Sans client ».
alter table clockifai_private.saved_reports add column if not exists kind text not null default 'report'
  check (kind in ('report', 'budget'));
alter table clockifai_private.saved_reports drop constraint if exists saved_reports_budget_client;
alter table clockifai_private.saved_reports add constraint saved_reports_budget_client
  check (kind <> 'budget' or coalesce(filters->>'client_id', 'none') <> 'none');
