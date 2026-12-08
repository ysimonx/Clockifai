# Plan 23 — Fiche de tâche : numéro, description, étape, commits et plans de Claude

> Statut : **fait** (8 décembre 2026 ; lots 0 et 1 faits le 7 décembre, lots 2 et 3 le 8). Demandé par Yannick : « il ne manque pas grand
> chose pour ajouter les fonctionnalités de Linear ou de Jira ici ; et comme nous utilisons une IA type Claude, on
> pourrait y stocker le plan, les références aux éventuels commits ». Puis : « je voudrais être sûr que cet outil de
> ticketing interne pourra être utilisé si je n'utilise pas déjà un autre outil comme Jira ou Linear ».

## Constat

| Sujet | État | Où |
|---|---|---|
| Tâches | Projet › Tâche › Sous-tâche, statut `active` / `done`, estimation, ticket du client (URL et clé) | `0001`, `0021`, `0027` |
| Tâches de Claude | Claude nomme l'objectif (tâche) et l'étape (sous-tâche) ; un ticket du client devient la tâche | plans 10 (D18), 16, 19 |
| Commits | Vus sur le poste et rattachés à l'entrée d'agent de la session (`code_commits.time_entry_id`), mais montrés nulle part sur une tâche | `0013`, plan 10 (D13) |
| Fiche de tâche | Aucune : la tâche n'est qu'une ligne de la page Projets | `features/projects/projects_page.dart` |
| Numéro lisible | Validé depuis le 23 octobre (plan 04, lot 0), pas fait | `04-tickets.md` §3 |
| Plans de Claude | Restent sur le poste (`~/.claude/plans/`) ou dans le dépôt (`plans/`) ; le plugin n'envoie aucun contenu (D6) | plan 10 |

## Décisions (7 décembre 2026)

1. **Fiche de tâche d'abord**, pas un Linear complet : ni kanban, ni sprints, ni workflows personnalisables, ni
   notifications (plan 04 : « L+ à éviter »). Personne assignée, priorité, échéance et commentaires restent au plan
   04 (lots S et M), si le besoin vient.
2. **Autonome, sans Jira ni Linear** : les tickets sont les tâches de Clockifai elles-mêmes. On les crée dans l'app
   (ou Claude les crée), on les numérote (`CLK-42`), on les liste, et Claude reprend une tâche par sa clé. Le ticket
   d'un client (plan 19) reste un lien facultatif, pour les clients qui ont déjà leur outil : Clockifai ne lit ni
   n'écrit rien dans Jira ou Linear, qui font foi pour le client.
3. **Claude envoie le plan**, par un outil du plugin qu'il appelle quand un plan est validé. Nouvelle exception à la
   liste blanche D6 du plan 10, sur le modèle de D18 : seul le fichier désigné quitte le poste, et seulement si un
   admin l'a permis pour le workspace (désactivé par défaut).
4. **Une clé seule** (`CLK-42`) passée à `set_current_task` désigne la tâche Clockifai si elle a le préfixe du
   workspace : la session va dans la tâche de ce numéro, et une clé de ce préfixe au numéro inconnu est ignorée.
   Une clé d'un autre préfixe est celle d'un ticket client (plan 19). Une URL est toujours le ticket d'un client.

## Lot 0 — Numéro de tâche `CLK-42` (plan 04, lot 0)

Le plan 04 (§3) est repris tel quel :
- préfixe par workspace, `workspaces.task_key_prefix` (défaut `CLK`, 2 à 10 lettres majuscules ou chiffres,
  commençant par une lettre), modifiable par un admin (Paramètres › Paramètres du workspace › Préfixe des tâches) ;
- numéro par workspace, posé par le trigger `tasks_number` depuis `clockifai_private.task_counters` ; une valeur
  envoyée par un client est ignorée, à la création comme ensuite ; un upsert rejoué garde son numéro ; une tâche
  déplacée garde sa clé ; les tâches existantes sont numérotées par ordre de création (migration 0032) ;
- une tâche créée hors ligne n'a pas de clé avant son envoi ;
- un seul analyseur, `services/app/services/task_keys.py` et `app/lib/core/task_keys.dart` (mêmes cas de test) :
  clé seule, clés citées dans un texte (bornées : ni `XCLK-42`, ni `CLK-420` pour `CLK-42`), nom de branche proposé
  `clk-42-<titre>`.

La clé s'affiche devant le nom des tâches dans la page Projets.

## Lot 1 — Fiche de tâche (lecture) et liste des tâches

- Route `/tasks/:id`, ouverte depuis une ligne de tâche de la page Projets. Hors ligne : chemin Projet › Tâche, clé,
  lien du ticket du client, statut, temps des humains et de Claude (entrées visibles par l'utilisateur), sous-tâches
  et leur temps, nom de branche à copier.
- En ligne, les **commits** : `GET /api/tasks/<id>/code` (nom du plan 09, qui y ajoutera branches et demandes de
  fusion) : commits dont l'entrée porte sur la tâche ou l'une de ses sous-tâches ; lien vers la forge déduit de
  `remote_key` (GitHub, GitLab). Lisibles par tout membre du workspace (plan 09, §10).
- Onglet **Tâches** dans Projets et clients : tâches ouvertes de tous les projets (clé, nom, projet, étape, dernier
  temps passé), filtres par projet et par étape, recherche par clé ou par nom, « Nouvelle tâche ». Hors ligne.

Fait le 7 décembre 2026 (`app/lib/features/tasks/`, `services/app/routes/tasks.py`), avec ces précisions :
- la fiche s'ouvre aussi par `/tasks/<id>?from=…` (le retour ramène à la page d'origine) ; une sous-tâche a sa
  propre fiche, avec un lien vers sa tâche ;
- le temps porte sur les entrées présentes sur l'appareil ; les 20 entrées les plus récentes s'ouvrent pour être
  corrigées ;
- liens des commits : GitHub, GitLab (`gitlab.com` ou hôte `gitlab.…`) et Bitbucket ; aucun pour un dépôt local ;
  une tâche inconnue, supprimée ou d'un autre workspace répond 404 ;
- la liste trie par dernière activité (sous-tâches comprises), puis les plus récentes ; la recherche trouve aussi
  les sous-tâches et les tâches des projets archivés, par clé, par numéro seul (« 42 ») ou par nom sans accents ;
- le filtre par étape attend le lot 2 ; « Nouvelle tâche » suit le réglage Création de tâches, l'estimation reste
  aux managers ;
- les actions des managers (terminer, rouvrir, modifier) sont aussi sur la fiche.

## Lot 2 — Description et étape

- `tasks.description` (Markdown, 20 000 caractères au plus) et `tasks.stage` (`todo` | `in_progress`, nullable).
  `status` ne change pas (plan 04, §4) : l'app montre un seul sélecteur « À faire / En cours / Terminée », la
  dernière valeur écrivant `status = 'done'` (managers, comme aujourd'hui).
- Tout membre change la description et l'étape de n'importe quelle tâche (nouvelle politique d'update, colonnes
  permises dans `tasks_guard`) ; le reste des droits ne change pas.
- Claude passe la tâche « en cours » quand il y écrit une entrée (`agent_entry_write`), si l'étape est vide ou
  « à faire ».

Fait le 8 décembre 2026 (migration `0033_task_sheet.sql`), avec ces précisions :
- « Tout membre » : nouvelle politique `tasks_update_members` ; `tasks_guard` compare la ligne sans `description`,
  `stage`, `number` et `updated_at`. Une tâche créée par le serveur (Claude) n'a pas d'auteur : personne ne la
  renomme hors managers. Le créateur garde ses droits d'avant (renommer, ticket) tant que la création est ouverte ;
- Claude pose l'étape dans `write_agent_entry` (`services/activity.py`), côté Flask, pour la tâche et sa tâche
  parente, seulement pour une entrée en cours ou finie depuis moins d'une heure : un recalcul ou une règle appliquée
  après coup ne remet pas « en cours » une tâche qu'on a repassée « à faire » ;
- Markdown rendu par `flutter_markdown_plus` (éditeur foresightmobile.com) ; les images ne sont jamais chargées (une
  adresse externe saurait qui ouvre la fiche), leur texte de remplacement s'affiche ; seuls les liens http(s)
  s'ouvrent ;
- la description se saisit aussi dans le dialogue de tâche (création et modification) ; la liste filtre par étape
  et montre l'étape de chaque tâche, comme la page Projets (icône).

## Lot 3 — Plans de Claude, et reprise d'une tâche par sa clé

- Réglage `workspaces.agent_plans` (admins, désactivé par défaut) : désactivé, le serveur jette le plan reçu.
- Outil `save_plan {path, title?}` du serveur MCP local : Claude ne passe que le chemin (pas de tokens en plus). Le
  hook lit le fichier (`.md`, 200 Ko au plus, sous le dossier de la session ou `~/.claude/plans`, liens symboliques
  résolus) et l'envoie dans l'événement `session_plan`.
- Table `task_plans` (non synchronisée) : rattachée comme un commit à l'entrée d'agent qui couvre l'heure, donc à
  sa tâche même nommée après coup ; un plan réenregistré dans la même session remplace le précédent. Lecture par le
  pilote, les managers et ses chefs d'équipe (`GET /api/tasks/<id>/plans`), suppression par le pilote ou un manager.
  Jamais dans les rapports partagés, les factures, les exports ni l'assistant.
- `set_current_task` accepte `CLK-42` dans `ticket` : la session va dans cette tâche, l'objectif devenant sa
  sous-tâche (comme un ticket client, plan 19).

Fait le 8 décembre 2026 (migration `0034_task_plans.admin.sql`, `services/app/routes/tasks.py`, plugin), avec ces
précisions :
- **rien ne quitte le poste si le réglage est désactivé** : au `save_plan`, le hook demande d'abord le réglage au
  serveur (réponse `agent_plans` de `POST /api/activity/events`, lot vide au besoin) et ne lit le fichier que s'il
  est activé ; instance injoignable, rien ne part. Flask jette encore un plan reçu si le réglage a changé entre-temps ;
- `task_plans` est dans `clockifai_private` (hors API, hors réplication), comme les autres données que seul Flask
  lit ; unique par pilote, session et nom de fichier ; une version plus ancienne rejouée par la file locale ne
  remplace pas la plus récente ; l'événement brut ne garde que le nom du fichier et le titre (rien si le réglage
  est désactivé) ;
- le plan va à l'entrée de la session qui couvre son heure, sinon à la dernière commencée avant ; recalculé à chaque
  passage de la session. Il part avec son entrée (purge des entrées effacées) ; un plan jamais rattaché est purgé
  après 30 jours, avec les événements bruts. La suppression depuis la fiche est définitive ; désactiver le réglage
  n'efface pas les plans déjà reçus ;
- lecture : le pilote, ses chefs d'équipe, les managers ; suppression : le pilote ou un manager (un chef d'équipe
  reçoit 403) ;
- titre : celui que donne Claude, sinon le premier titre `# …` du texte, sinon le nom du fichier ; dossiers lus :
  celui de la session, `~/.claude/plans` et `$CLAUDE_CONFIG_DIR/plans` ;
- reprise par la clé : aussi par le nom de la branche (`clk-42-…`, plan 10, D9) ; la clé d'une sous-tâche y range
  l'entrée directement (un seul niveau) ; une tâche d'un autre projet emmène la session, sauf projet choisi à la main
  pour l'entrée ; une tâche terminée se rouvre, comme pour un ticket ;
- fiche : volet « Plans de Claude », le plus récent déplié, rendu Markdown (`MarkdownText`), Copier et Supprimer ;
  caché quand le workspace n'accepte pas les plans et qu'il n'y en a aucun ; réglage dans Paramètres du workspace.

## Lots

| Lot | Contenu | Taille | État |
|---|---|---|---|
| 0 Numéro de tâche | Migration 0032 (préfixe, compteur, trigger), analyseurs Python et Dart, clé dans la page Projets, réglage du préfixe | S | fait (7 décembre 2026) |
| 1 Fiche et liste | Fiche `/tasks/:id`, commits par `GET /api/tasks/<id>/code`, onglet Tâches | M | fait (7 décembre 2026) |
| 2 Description et étape | Colonnes, garde, sélecteur, étape posée par Claude | S | fait (8 décembre 2026) |
| 3 Plans et reprise | Réglage, outil `save_plan`, hook, `task_plans`, routes, volet Plans ; `CLK-42` dans `set_current_task` | M | fait (8 décembre 2026) |

## Hors de ce plan

- Claude relit le plan et la description quand il reprend une tâche : il faudrait un hook synchrone ou un accès
  réseau du serveur MCP local.
- Commits des humains rattachés par contexte, branches, demandes de fusion : plan 09.
