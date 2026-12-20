-- 0042 — Temps offert sur le suivi d'un client (plans/24-suivi-de-budget.md, lot 5). Exécuté en tant que supabase_admin.
--
-- En option pour chaque suivi (`kind = 'budget'`) : les entrées non facturables du client sur la période paraissent à
-- part, « offertes », avec leur durée réelle et sans montant. Désactivé par défaut : le temps non facturable peut être
-- du travail interne que le client n'a pas à voir.
alter table clockifai_private.saved_reports add column if not exists show_offered boolean not null default false;
