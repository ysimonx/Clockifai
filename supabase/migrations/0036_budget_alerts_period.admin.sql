-- 0036 — Alertes de budget par période (plans/24-suivi-de-budget.md, lot 1). Exécuté en tant que supabase_admin.
--
-- Un forfait mensuel se réarme chaque mois : le mois (`yyyy-MM`) entre dans la clé de l'alerte ; vide pour une
-- enveloppe, un carnet d'heures (dont chaque recharge change la valeur du budget, donc réarme) ou une estimation.
-- Le budget d'un carnet est compté avec la métrique `prepaid`.
alter table clockifai_private.budget_alerts add column if not exists period text not null default '';
alter table clockifai_private.budget_alerts drop constraint if exists budget_alerts_pkey;
alter table clockifai_private.budget_alerts add primary key (target_id, metric, threshold, budget, period);
alter table clockifai_private.budget_alerts drop constraint if exists budget_alerts_metric_check;
alter table clockifai_private.budget_alerts add constraint budget_alerts_metric_check
  check (metric in ('hours', 'amount', 'estimate', 'prepaid'));
