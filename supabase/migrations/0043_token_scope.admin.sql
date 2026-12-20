-- 0043 — Portées des jetons personnels (ticket GitHub #4, plans/28-lecture-des-taches-par-une-ia.md, lot 4). Exécuté en
-- tant que supabase_admin.
--
-- Une liste, pour qu'une portée nouvelle (`tasks:write`…) ne demande aucune migration : Flask valide les valeurs
-- (`auth.TOKEN_SCOPES`), la base exige seulement une liste non vide.
-- `{full}` (défaut, les jetons existants ne changent pas) : le jeton d'un poste, accepté partout où un jeton l'est
-- (activité, règles, enregistrements, tâches). `{tasks:read}` : un outil tiers qui ne fait que lire les tâches du
-- workspace (`GET /api/tasks`, `GET /api/tasks/<ref>`), refusé ailleurs (403), sans agent Claude.
alter table clockifai_private.api_tokens add column if not exists scopes text[] not null default '{full}'
  check (cardinality(scopes) > 0);
