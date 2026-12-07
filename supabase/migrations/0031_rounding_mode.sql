-- 0031 — Mode de l'arrondi des durées (exécuté en tant que postgres).
-- Plan : plans/22-minimum-facture.md.
--
-- `nearest` : chaque entrée arrondie au plus proche multiple de `rounding_minutes` (comportement d'origine).
-- `minimum` : chaque séance de travail d'une personne pour un client compte au moins `rounding_minutes`, puis son
-- temps réel ; une pause de plus de `rounding_minutes` ouvre une nouvelle séance. Réglé par les admins (politiques
-- des workspaces inchangées).
alter table public.workspaces add column if not exists rounding_mode text not null default 'nearest';
alter table public.workspaces drop constraint if exists workspaces_rounding_mode_check;
alter table public.workspaces add constraint workspaces_rounding_mode_check check (rounding_mode in ('nearest', 'minimum'));
-- Les colonnes ajoutées ne sont répliquées par PowerSync qu'au prochain changement de ligne.
update public.workspaces set rounding_mode = rounding_mode;
