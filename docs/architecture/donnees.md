# Données, synchronisation et droits

Schéma Postgres issu de `supabase/migrations/` (0000 à 0013), Sync Streams de `powersync/sync-config.yaml`, droits
appliqués par la RLS et les triggers. `app/lib/core/team_rights.dart` (`TeamRights`) reproduit les règles d'équipe
pour l'affichage ; la RLS reste la seule vraie barrière. Composants : [composants.md](composants.md).

## Conventions

- Toutes les tables métier sont dans `public`, portent `workspace_id` (→ `workspaces`), `created_at`, `updated_at`
  (trigger `set_updated_at` ou équivalent) et, sauf exception ci-dessous, `deleted_at` (soft delete). `user_id`
  référence toujours `auth.users`.
- Suppression physique (pas de `deleted_at`) : `time_entry_tags`, `task_tags`, `user_group_members`,
  `team_manager_assignments`, `invoice_entries`. `team_scope` est une table dérivée, écrite seulement par `refresh_team_scope()`.
- Les lignes soft-deleted sortent des Sync Streams (donc des bases locales) ; Flask les purge après 30 jours
  (`purge_soft_deleted`, voir [composants.md](composants.md)).
- Toutes les tables de `public` sont dans la publication logique `powersync` et lisibles par `powersync_role`
  (`BYPASSRLS`) : le filtrage par utilisateur se fait dans les Sync Streams.

## Schéma relationnel

### Comptes, référentiel et temps

```mermaid
erDiagram
  auth_users ||--|| profiles : "profil"
  auth_users ||--o{ workspace_members : "adhésions"
  workspaces ||--o{ workspace_members : "membres"
  workspaces ||--o{ clients : ""
  workspaces ||--o{ projects : ""
  clients |o--o{ projects : "client"
  projects ||--o{ tasks : "tâches"
  tasks |o--o{ tasks : "sous-tâches"
  auth_users |o--o{ tasks : "assignée à"
  workspaces ||--o{ tags : ""
  workspaces ||--o{ time_entries : ""
  auth_users ||--o{ time_entries : "temps de"
  projects |o--o{ time_entries : "projet"
  tasks |o--o{ time_entries : "tâche"
  time_entries ||--o{ time_entry_tags : ""
  tags ||--o{ time_entry_tags : ""
  tasks ||--o{ task_tags : ""
  tags ||--o{ task_tags : ""

  auth_users["auth.users"] {
    uuid id PK
    text email
  }
  profiles {
    uuid id PK "= auth.users.id"
    text display_name
    text timezone "Europe/Paris par défaut"
    uuid default_workspace_id
    text claude_tasks "subject | session | off"
    text day_start "journée type : 08:30, nulle = déduite"
    text lunch_start
    text lunch_end
    text day_end
  }
  workspaces {
    uuid id PK
    text name
    date lock_entries_before
    smallint rounding_minutes
    text rounding_mode "nearest | minimum (par séance)"
    smallint auto_stop_after_hours
    text time_for_others "admins | admins_and_team_managers"
    text task_creation "everyone | managers"
    smallint max_running_timers "1 ; 0 = illimité"
    text agent_billing "like_humans | never"
    text presence_rounding "NULL ou actual | planning"
    text task_key_prefix "CLK : clés de tâche CLK-42 (0032)"
    boolean agent_plans "plans de Claude joints aux tâches (0034), false"
    uuid created_by
  }
  workspace_members {
    uuid id PK
    uuid workspace_id FK
    uuid user_id FK
    text role "owner | admin | manager | member"
    text status "active | inactive"
    text kind "human | agent"
    uuid agent_owner_id "pilote d'un agent"
    int hourly_rate_cents
    int cost_rate_cents
  }
  clients {
    uuid id PK
    uuid workspace_id FK
    text name
    bool archived
  }
  projects {
    uuid id PK
    uuid workspace_id FK
    uuid client_id FK
    text name
    int hourly_rate_cents
    int budget_hours
    int budget_amount_cents
    text budget_period "total | month (forfait) | prepaid (carnet), 0035"
    bool agent_billable "NULL = comme le workspace"
    bool billed_by_ticket "Claude Code demande le ticket (0028)"
    float site_lat "chantier : position, rayon (m)"
    float site_lng
    int site_radius
    bool archived
  }
  tasks {
    uuid id PK
    uuid project_id FK
    uuid parent_id FK "sous-tâche (0021) : un niveau"
    int number "clé CLK-42 : posé par le serveur, immuable (0032)"
    text name
    text status "active | done ; Claude : done après 7 jours sans temps (plan 20)"
    int estimate_seconds
    text ticket_url "ticket du client, Jira, Linear, GitHub (0027)"
    text ticket_key "clé du ticket, ENG-123 : retrouve la tâche"
    text description "Markdown, 20 000 caractères (0033)"
    text stage "todo | in_progress, nulle : à faire (0033)"
    uuid assignee_id FK "un humain du workspace, jamais un agent (0038)"
    text priority "low | medium | high | urgent, nulle : sans priorité (0038)"
    date due_on "échéance (0038)"
    timestamptz closed_at "fermeture, posée par le serveur, hors app (0044)"
    uuid created_by
  }
  tags {
    uuid id PK
    uuid workspace_id FK
    text name
  }
  time_entries {
    uuid id PK
    uuid workspace_id FK
    uuid user_id FK
    uuid project_id FK
    uuid task_id FK
    timestamptz start_at
    timestamptz end_at "NULL = chronomètre en cours"
    int duration_seconds "calculée par trigger"
    int hourly_rate_cents "taux à la saisie, posé par le serveur hors managers ; NULL = taux actuel du projet, sinon du membre"
    bool locked
    text source "NULL = app | kiosk | activity | agent | recording"
    text source_ref "recording : plaud:<identifiant> de l'enregistrement"
    uuid created_by "posé depuis le JWT"
    uuid updated_by "posé depuis le JWT"
  }
  time_entry_tags {
    uuid id PK
    uuid time_entry_id FK
    uuid tag_id FK
    uuid user_id "dénormalisé"
  }
  task_tags {
    uuid id PK
    uuid task_id FK
    uuid tag_id FK "même catalogue que les entrées (plan 27)"
  }
```

### Modules : approbations, absences, planning, factures, équipes, kiosque

```mermaid
erDiagram
  workspaces ||--o{ timesheet_submissions : ""
  workspaces ||--o{ reminders : "relances"
  workspaces ||--o{ time_off_policies : ""
  time_off_policies ||--o{ time_off_requests : "demandes"
  time_off_policies ||--o{ time_off_allowances : "soldes"
  workspaces ||--o{ holidays : ""
  workspaces ||--o{ schedule_assignments : ""
  projects |o--o{ schedule_assignments : "projet"
  projects ||--o{ budget_credits : "recharges du carnet"
  workspaces ||--o{ invoices : ""
  clients |o--o{ invoices : "client"
  invoices ||--o{ invoice_items : "lignes"
  invoices ||--o{ invoice_entries : "temps facturé"
  time_entries ||--o{ invoice_entries : ""
  workspaces ||--o{ user_groups : ""
  user_groups ||--o{ user_group_members : "membres"
  user_groups |o--o{ team_manager_assignments : "groupe encadré"
  workspaces ||--o{ team_manager_assignments : ""
  workspaces ||--o{ team_scope : "périmètre dérivé"
  workspaces ||--o{ kiosk_devices : ""

  budget_credits {
    uuid id PK
    uuid project_id FK
    date credited_on
    int seconds "heures achetées"
    bigint amount_cents "prix payé, facultatif"
    text note
  }
  reminders {
    uuid id PK
    uuid user_id FK "la personne relancée"
    date period_start "semaine visée"
    uuid created_by "posé par le serveur"
    timestamptz seen_at
  }
  timesheet_submissions {
    uuid id PK
    uuid user_id FK
    date period_start "unique par workspace et utilisateur"
    date period_end
    text status "submitted | approved | rejected | withdrawn"
    uuid decided_by
  }
  time_off_policies {
    uuid id PK
    text name
    text unit "days | hours"
    numeric annual_allowance "NULL = illimité"
    bool requires_approval
    text approvers "managers | managers_and_team_managers"
  }
  time_off_requests {
    uuid id PK
    uuid user_id FK
    uuid policy_id FK
    date start_date
    date end_date
    numeric amount
    text status "pending | approved | rejected | cancelled"
  }
  time_off_allowances {
    uuid id PK
    uuid user_id FK
    uuid policy_id FK
    int year
    numeric allowance
  }
  holidays {
    uuid id PK
    text name
    date date
  }
  schedule_assignments {
    uuid id PK
    uuid user_id FK
    uuid project_id FK
    date start_date
    date end_date
    numeric hours_per_day
  }
  invoices {
    uuid id PK
    uuid client_id FK
    text number "attribué par le serveur"
    text status "draft | sent | paid | void"
    date issue_date
    bigint total_cents "calculé par trigger"
  }
  invoice_items {
    uuid id PK
    uuid invoice_id FK
    numeric quantity
    bigint unit_price_cents
    bigint amount_cents "calculé par trigger"
  }
  invoice_entries {
    uuid id PK
    uuid invoice_id FK
    uuid time_entry_id FK
  }
  user_groups {
    uuid id PK
    text name
  }
  user_group_members {
    uuid id PK
    uuid group_id FK
    uuid user_id FK
  }
  team_manager_assignments {
    uuid id PK
    uuid manager_id FK
    uuid user_id FK "ou group_id, exactement un"
    uuid group_id FK
  }
  team_scope {
    uuid id PK
    uuid manager_id FK
    uuid user_id FK "jamais le chef lui-même"
  }
  kiosk_devices {
    uuid id PK
    text name
    text token_hash "SHA-256 du jeton"
    timestamptz last_seen_at
  }
```

### Agents Claude et activité de code (0012, 0013, 0016)

Le temps de Claude est celui d'un membre `kind = 'agent'`, un par pilote (`agent_owner_id`), dont les entrées sont
des `time_entries` ordinaires (`source = 'agent'`) écrites par le serveur seulement
([plan 10](../../plans/10-suivi-claude-code.md)).

```mermaid
erDiagram
  workspaces ||--o{ code_repositories : ""
  code_repositories ||--o{ code_commits : "commits"
  projects |o--o{ code_repositories : "projet du dépôt"
  time_entries |o--o{ code_commits : "entrée d'agent"
  auth_users ||--o{ activity_rules : "règles de"
  projects ||--o{ activity_rules : "mène à"
  time_entries ||--o{ agent_usage : "usage IA"

  code_repositories {
    uuid id PK
    text remote_key "hôte/chemin, ou local:dossier ; unique par workspace"
    text name
    uuid project_id "règle de workspace"
  }
  code_commits {
    uuid id PK
    uuid repository_id FK
    text sha "unique par dépôt"
    text branch
    text subject "première ligne"
    text session_id "ou window_id"
    uuid time_entry_id "SET NULL à la purge"
  }
  activity_rules {
    uuid id PK
    uuid user_id FK
    text match_kind "repo | path_prefix"
    text pattern
    uuid project_id FK
    uuid task_id FK
  }
  agent_usage {
    uuid id PK
    uuid time_entry_id FK "CASCADE"
    uuid user_id "l'agent"
    text model "claude-opus-5-5…"
    text effort "low … max, NULL inconnu"
    text speed "standard | fast"
    int requests
    bigint input_tokens
    bigint output_tokens
    bigint cache_write_5m_tokens
    bigint cache_write_1h_tokens
    bigint cache_read_tokens
    bigint cost_micros "millionièmes de dollar, NULL sans tarif"
  }
```

`code_repositories` et `code_commits` sont lisibles par les membres, écrites par le serveur seulement.
`activity_rules` sont personnelles : créées par le serveur, le client ne peut que les retirer (`deleted_at`).

`agent_usage` cumule, par entrée d'agent et par (modèle, effort, vitesse), l'usage de l'API que le plugin lit dans la
transcription de Claude Code (unique `nulls not distinct (time_entry_id, model, effort, speed)`). Flask le recalcule
à chaque événement de la session et pose le coût estimé au tarif de `ai_model_prices` : prix publics d'Anthropic en
dollars par million de tokens (entrée, sortie, écriture en cache à 5 minutes et à 1 heure, lecture du cache,
multiplicateur du mode rapide), sans workspace, mis à jour par migration et lus par Flask seulement. `agent_usage` se
lit comme l'entrée (`user_id = auth.uid() or manages(workspace_id, user_id)`) et n'est écrit que par le serveur.

### Hors du schéma `public`

| Schéma | Table | Contenu | Accès |
|---|---|---|---|
| `clockifai_private` | `member_pins` | PIN kiosque haché (bcrypt) par `(workspace_id, user_id)` | RPC `set_kiosk_pin` / `has_kiosk_pin` (security definer) et Flask ; ni PostgREST, ni réplication |
| `clockifai_private` | `invoice_counters` | dernier numéro de facture par `(workspace_id, year)` | trigger `invoices_before_write` |
| `clockifai_private` | `task_counters` | dernier numéro de tâche par workspace (clé `CLK-42`) | trigger `tasks_number` |
| `clockifai_private` | `api_tokens` | jetons personnels `clk_…` hachés (SHA-256), pour un utilisateur et un workspace ; portées `scopes` (une liste, validée par Flask : une portée nouvelle ne demande aucune migration) : `{full}` (un poste) ou `{tasks:read}` (un outil qui ne fait que lire les tâches, ticket #4) | Flask |
| `clockifai_private` | `device_links` | liens de connexion d'un poste, supprimés au retrait du jeton ou à expiration : empreintes SHA-256 de `code` et `poll`, machine, et une fois validé utilisateur, workspace et nom | Flask (`/api/claude/link`) |
| `clockifai_private` | `activity_events` | événements bruts des hooks Claude Code et de l'extension VSCode, sans contenu de prompt ni de fichier ; purgés après 30 jours | Flask |
| `clockifai_private` | `agent_entries` | par entrée d'agent : session, dépôt, dernière activité, et valeurs écrites par le serveur (pour repérer ce qu'un humain a retouché) | Flask |
| `clockifai_private` | `agent_tasks` | tâches créées par le serveur pour une session de Claude (assignées à son pilote), avec le nom qu'il leur a donné : un nom plus précis les renomme au lieu d'en créer d'autres ; une tâche renommée à la main n'est plus touchée | Flask |
| `clockifai_private` | `budget_alerts` | seuils d'alerte de budget déjà signalés (projet ou tâche, heures, montant, carnet ou estimation, 80 ou 100 %, valeur du budget et mois d'un forfait : un budget relevé, une recharge ou un nouveau mois réarment) | Flask (job `budget_alerts`) |
| `clockifai_private` | `saved_reports` | rapports enregistrés par un manager (période, filtres, options), ou suivis de budget d'un client (`kind = budget`, `filters.client_id`, plan 24 ; `show_offered` : son temps non facturable montré « offert »), jeton de leur lien public, lisible tant que l'auteur est manager actif, et envoi par email (fréquence, destinataires, dernière période envoyée) | Flask (`/api/reports`, job `send_scheduled_reports`) |
| `clockifai_private` | `task_plans` | plans de Claude (Markdown, 200 Ko au plus) envoyés par l'outil `save_plan` du plugin si le workspace les accepte (`agent_plans`) : pilote, session, nom du fichier, titre, texte, heure ; rattachés à l'entrée d'agent qui couvre leur heure (`time_entry_id`, recalculé à chaque passage de la session), donc à sa tâche ; un par fichier et par session ; supprimés avec leur entrée, ou après 30 jours s'ils n'ont jamais été rattachés | Flask (`/api/tasks/<id>/plans`, `/api/task-plans/<id>`) |
| `clockifai_private` | `calendar_sources` | adresse iCal privée de l'agenda d'une personne (un secret : qui la connaît lit l'agenda) ; seul l'hôte est renvoyé à l'app | Flask (`/api/traces`) |
| `clockifai_private` | `recordings` | enregistrements de réunions et d'appels d'une personne (plan 26), envoyés par `plaud_oauth` : source, identifiant, début, durée, titre, dossier ; ni audio, ni transcription, ni résumé ; un par `(workspace, personne, source, identifiant)`, mis à jour s'il est renommé ou déplacé, marqué supprimé s'il manque à un envoi qui couvre sa date ; lus par leur seul propriétaire | Flask (`/api/recordings`, `/api/traces`) |
| `clockifai_private` | `recording_folders` | correspondances dossier → projet (et tâche) d'une personne pour ses enregistrements, une par dossier à la casse près ; le dossier le plus précis l'emporte, rien n'est deviné sans correspondance | Flask (`/api/recordings/folders`, `/api/traces`) |
| `clockifai_meta` | `schema_migrations` | migrations appliquées | `deploy/migrate.sh` |

Les tables privées se créent par une migration `*.admin.sql` : `postgres` n'a que `usage` sur `clockifai_private`.

`profiles` est créé par trigger à l'inscription (`handle_new_user` sur `auth.users`), avec un workspace personnel
« Espace de <nom> » dont l'utilisateur devient propriétaire (`workspaces_after_insert`). Un compte d'agent
(`kind = 'agent'` dans ses métadonnées) n'a qu'un profil, pas de workspace personnel. Un changement de nom ou
d'email du profil est recopié dans ses adhésions (`profiles_after_update`).

## Sync Streams

Ce que chaque utilisateur connecté reçoit dans sa base locale. Toutes les requêtes excluent `deleted_at` non nul.
« Membre actif » = ligne `workspace_members` avec `status = 'active'` et `deleted_at` nul.

| Flux | Souscription | Priorité | Tables | Filtre |
|---|---|---|---|---|
| `my_profile` | automatique | 0 | `profiles` | sa propre ligne |
| `workspace_core` | automatique | 1 | `workspaces`, `workspace_members`, `clients`, `projects`, `tasks`, `tags`, `task_tags`, `time_off_policies`, `holidays`, `user_groups`, `user_group_members`, `team_manager_assignments`, `team_scope` | tous les workspaces où l'on est membre actif |
| `my_time_entries` | automatique | 2 | `time_entries`, `time_entry_tags`, `timesheet_submissions`, `time_off_requests`, `time_off_allowances`, `schedule_assignments`, `reminders` | `user_id` = soi, dans tous ses workspaces |
| `managed_team` | automatique | 3 | `time_entries`, `time_entry_tags`, `agent_usage`, `timesheet_submissions`, `time_off_requests`, `time_off_allowances`, `schedule_assignments`, `reminders` | lignes des collaborateurs encadrés : jointure sur `team_scope` par `(workspace_id, user_id)` avec `manager_id` = soi, rien d'un autre workspace du collaborateur |
| `team_data` | à la demande, paramètre `workspace_id` | 3 | `time_entries`, `time_entry_tags`, `agent_usage`, `timesheet_submissions`, `time_off_requests`, `time_off_allowances`, `schedule_assignments`, `reminders`, `invoices`, `invoice_items`, `invoice_entries`, `budget_credits` | tout le workspace demandé, si l'on y a un rôle autre que `member` |

Présence chantier (plan 13, lot 13) : `projects.site_lat`, `site_lng`, `site_radius` (saisis par un manager)
descendent avec `workspace_core` ; le téléphone de qui a activé le réglage y compare sa propre position et ne
garde que des heures d'arrivée et de départ par projet, dans ses préférences locales (`presence_log:<user_id>`,
quatorze jours, effacé à la déconnexion). Aucune position ni heure de présence ne remonte au serveur : seules les
entrées confirmées depuis « Aujourd'hui » partent, comme les autres.

`SessionController` souscrit `team_data` pour le workspace courant quand le rôle est owner, admin ou manager, et
change de souscription avec le workspace. Ne sont jamais synchronisés : `kiosk_devices` (géré par Flask),
`code_repositories` et `code_commits` (lus en ligne), `ai_model_prices` (lu par Flask), les schémas
`clockifai_private` et `clockifai_meta`, `auth.*`.

## Matrice des droits

« Chef d'équipe » n'est pas un rôle : c'est un membre (de rôle quelconque) qui encadre des personnes ou des groupes
(`team_manager_assignments`), son périmètre étant matérialisé dans `team_scope` (membres actifs, jamais lui-même).
La colonne « Chef d'équipe » décrit ce qu'il gagne sur son périmètre en plus de son rôle. Helpers SQL :
`is_member`, `is_manager` (owner, admin, manager), `is_admin` (owner, admin), `manages(wid, uid)` (manager+ ou
`team_scope`), `can_edit_others_time`, `can_decide_time_off`, `can_create_task`.

| Action | Membre | Chef d'équipe (son périmètre) | Manager | Admin | Propriétaire |
|---|---|---|---|---|---|
| Lire le référentiel (membres, projets, tâches, clients, tags, politiques d'absence, jours fériés, groupes, chefs d'équipe) | oui | oui | oui | oui | oui |
| Voir les taux horaires et de coût des membres | oui ¹ | oui | oui | oui | oui |
| Saisir et modifier son propre temps | oui, hors verrous ² | oui, hors verrous | oui, hors verrous | oui, verrous ignorés | oui, verrous ignorés |
| Démarrer un chronomètre pour quelqu'un d'autre | non | non | non | non ³ | non ³ |
| Voir le temps, les feuilles, absences et soldes des autres | non | oui | tout le workspace | tout le workspace | tout le workspace |
| Saisir et modifier le temps des autres | non | si `time_for_others = admins_and_team_managers` | tout le workspace, si `admins_and_team_managers` | oui | oui |
| Poser ou retirer le verrou d'une entrée (`locked`) | non | non | non | oui | oui |
| Approuver, refuser, rouvrir une feuille de temps | non (soumettre, retirer la sienne) | oui, jamais la sienne | oui, la sienne comprise | oui | oui |
| Demander une absence | pour soi | pour soi | pour n'importe qui | pour n'importe qui | pour n'importe qui |
| Approuver ou refuser une absence | non (modifier ou annuler la sienne en attente) | si la politique a `approvers = managers_and_team_managers` | oui, les siennes comprises | oui | oui |
| Créer une tâche sur un projet actif | si `task_creation = everyone`, puis la renommer seulement | idem | oui | oui | oui |
| Changer la description et l'étape d'une tâche (`À faire`, `En cours`) | oui, toute tâche | oui | oui | oui | oui |
| Assigner une tâche (à un humain du workspace), changer sa priorité et son échéance | oui, toute tâche | oui | oui | oui | oui |
| Poser ou retirer un tag sur une tâche (`task_tags`, tâche et tag du même workspace) ; créer un tag actif (`tags_insert_members`) | oui, toute tâche | oui | oui | oui | oui |
| Lire les plans de Claude d'une tâche (Flask) | ceux de son agent | + ceux des agents de son équipe | tous | tous | tous |
| Supprimer un plan de Claude | les siens | les siens | tous | tous | tous |
| Gérer clients, projets, tâches, tags (renommer, recolorer, archiver, supprimer un tag) | non | non | oui | oui | oui |
| Planning : voir | ses affectations | ses affectations | tout | tout | tout |
| Planning : affecter | non | non | oui | oui | oui |
| Factures : voir, créer, PDF | non | non | oui | oui | oui |
| Recharges d'un carnet d'heures (`budget_credits`) : voir, ajouter, retirer | non | non | oui | oui | oui |
| Exporter un rapport (`/api/exports/report`) | ses données | + son périmètre | tout | tout | tout |
| Politiques d'absence, soldes, jours fériés | non | non | non | oui | oui |
| Groupes et chefs d'équipe | non | non | non | oui | oui |
| Membres : inviter, rôle, statut, taux, retrait | non (nom affiché sur sa propre ligne) | non | non | oui | oui |
| Paramètres du workspace (verrouillage, arrondi, règles…) | non | non | non | oui | oui |
| Appareils kiosque, déclenchement de l'arrêt automatique | non | non | non | oui | oui |
| Supprimer définitivement le workspace (`DELETE`) | non | non | non | non | oui |

¹ `members_select` autorise tout membre, et `workspace_core` synchronise `workspace_members` en entier.
² Verrous : entrée `locked`, date antérieure à `lock_entries_before`, période approuvée, entrée facturée.
³ Trigger `time_entries_guard` : refusé pour tout utilisateur connecté, admins compris.

**Agents Claude.** Un agent est un membre de rôle `member`, créé par le serveur seulement, qui ne se connecte
jamais. `team_scope` contient aussi (pilote, agent) et (chef d'équipe du pilote, agent) : le pilote et ses chefs
lisent le temps de l'agent. Le pilote le corrige et le supprime (`pilots_agent`), même si
`time_for_others = admins`, mais personne ne crée d'entrée d'agent depuis l'app, admins compris. L'agent suit son
pilote quand celui-ci est désactivé ou retiré, jamais dans l'autre sens.

`TeamRights` reproduit `manages` (`manages`), `can_edit_others_time` et `pilots_agent` (`canEditTimeOf`),
l'approbation des feuilles (`canApproveTimesheetOf` = `manages`, jamais pour un agent) et `can_decide_time_off`
(`canDecideTimeOff`) ; les autres droits affichés suivent `session.isManager` / `isAdmin`. Pour les agents :
`canCreateTimeFor` (créer, donc `editableMembers` et la saisie pour autrui) les exclut toujours, et `managed` (qui
fait le chef d'équipe) ne compte que des humains ; les agents visibles hors rôle de manager sont dans `agentsSeen`.

## Temps facturé

**Chaque client est facturé pour lui-même** (règle de Yannick, plans 19 et 22). Le temps passé en même temps pour
deux clients, par une personne et ses sessions de Claude par exemple, compte en entier pour chacun : une heure
menée en parallèle pour deux clients, c'est une heure facturée à chacun. Aucun calcul ne retire du temps à un client
parce qu'il est compté pour un autre.

| Où | Temps compté |
|---|---|
| Rapports, exports, rapports partagés | Durée réelle de chaque entrée, cumulée ; règle de durée du workspace si l'option du rapport le demande, et alors énoncée dans le rapport |
| Factures, « À facturer » (`billedSeconds`, `core/billing_time.dart`) | Durée réelle ; deux tâches menées en parallèle s'additionnent, mais deux sessions d'un même agent sur la même tâche de premier niveau ne comptent qu'une fois ; puis la règle de durée du workspace |
| Budgets : jauges, « À surveiller », alertes (`budgetUsage` dans `features/projects/budget_watch.dart`, `services/budgets.py`) | Entrées facturables seulement, règle de durée du workspace toujours appliquée ; deux sessions d'un même agent sur un même ticket comptent chacune. Montant au taux de l'entrée, sinon du projet, sinon du membre. Le « Suivi » d'un projet reste sa durée réelle, toutes entrées comprises |

**Budgets** (`projects.budget_period`, plan 24) : une enveloppe (`total`) compte depuis le début du projet ; un
forfait mensuel (`month`) compte les entrées commencées pendant le mois civil en cours (celui de l'appareil dans
l'app, du fuseau du propriétaire pour les alertes), sans report ; un carnet d'heures (`prepaid`) compare le temps
consommé depuis le début à la somme de ses recharges (`budget_credits`), et le solde peut passer sous zéro. Une
tâche compare son temps, sous-tâches comprises, à son estimation.

La règle de durée (`workspaces.rounding_minutes`, `rounding_mode` ; `DurationRule` dans `core/billing_time.dart`,
`services/billing_time.py` côté serveur) :

- **Au plus proche** (`nearest`) : chaque entrée arrondie au plus proche multiple de N minutes ; une entrée très
  courte peut compter 0.
- **Minimum par séance** (`minimum`) : par personne et par client, les entrées facturables forment des séances ; une
  entrée qui commence plus de N minutes après la fin des précédentes en ouvre une nouvelle. Une séance compte au
  moins N minutes, puis son temps réel : 2 minutes en font 10, 12 minutes restent 12, et 2 minutes, une pause de 3,
  puis 4 minutes en font 10 (N = 10). Le complément va à la première entrée de la séance. Le temps non facturable
  garde sa durée. Un filtre par projet ne coupe pas une séance : elle se forme sur tout le client.

## Règles imposées par trigger

Elles s'appliquent quel que soit le client. Les gardes ne contrôlent que les requêtes portant un JWT (`auth.uid()`
non nul) : Flask, connecté en rôle `postgres`, et les triggers internes qui posent
`set_config('clockifai.bypass_guard', 'on', true)` passent outre et font leurs propres contrôles.

| Table | Trigger | Règle |
|---|---|---|
| `time_entries` | `time_entries_a_running_limit` (0011, 0013) | au plus `max_running_timers` chronomètres en cours par `(workspace, user)` (0 = illimité) ; « le plus récent gagne » : les plus anciens sont arrêtés au début du nouveau, un chronomètre arrivé en retard et plus ancien est enregistré déjà terminé ; verrou consultatif par `(workspace, user)`. S'applique aussi sans JWT (kiosque), mais pas aux agents (une session, un chronomètre). L'ancien chronomètre est arrêté avec `bypass_guard` (0022) : verrouillé, il n'empêche pas le nouveau. Un seul chronomètre par tâche : contrôlé côté app (`sameTimerTarget`) |
| `time_entries` | `time_entries_before_write` | `duration_seconds` recalculée ; `created_by` / `updated_by` pris dans le JWT, `created_by` immuable |
| `time_entries` | `time_entries_rate` (0023) | hors managers, `hourly_rate_cents` est celui du projet, sinon du membre, à la création et au changement de projet, et ne change pas sinon (remplacé, pas refusé : une entrée hors ligne n'est pas bloquée) |
| `time_entries` | `time_entries_guard` (0013, 0040) | personne et workspace d'une entrée immuables ; aucune entrée créée pour un agent ; `source` limitée à nul, `app`, `activity` ou `recording` (proposition tirée d'un enregistrement, plan 26) à la création, puis immuable ; pas de chronomètre pour autrui ; hors admins : entrée `locked` intouchable, verrou réservé aux admins, rien avant `lock_entries_before` (date locale dans le fuseau du profil), rien dans une période approuvée, entrée d'une facture non annulée intouchable |
| `workspace_members` | `workspace_members_guard` (0022) | à l'insertion comme à la modification : aucun agent créé avec un JWT, `kind` et `agent_owner_id` immuables ; seul un propriétaire donne ou retire le rôle de propriétaire (sauf le premier membre d'un workspace) ; hors admins, sur sa propre ligne : ni rôle, ni statut, ni taux, ni capacité journalière, ni rattachement, ni `deleted_at`, et l'adresse ne fait que suivre celle du profil ; le dernier propriétaire actif ne peut pas être rétrogradé |
| `workspace_members` | `workspace_members_agents_follow` | un pilote désactivé ou retiré entraîne ses agents ; jamais l'inverse |
| `workspace_members` | `workspace_members_agent_stop` (0023) | un agent désactivé ou retiré : son entrée en cours s'arrête à sa dernière activité (`agent_entries.last_activity_at`), avec `bypass_guard` |
| `activity_rules` | `activity_rules_guard` | avec un JWT, seul `deleted_at` change |
| `tasks` | `tasks_guard` (0038) | hors managers : création d'une tâche active sans estimation, puis renommage seulement (ni projet, ni parent, ni statut) ; sur une tâche dont on n'est pas l'auteur, la description, l'étape, la personne assignée, la priorité et l'échéance seulement (politique `tasks_update_members`, 0038). Pour tous, serveur compris : la personne assignée est un humain du workspace (`23514`) |
| `tasks` | `tasks_number` (0032) | numéro de la clé `<task_key_prefix>-<n>`, continu par workspace (`clockifai_private.task_counters`) ; une valeur envoyée par un client est ignorée, un upsert rejoué garde son numéro, et le numéro ne change plus ensuite, pour personne |
| `tasks` | `tasks_closed_at` (0044) | `closed_at` : nulle pour une tâche ouverte ; l'heure du serveur quand elle est terminée ou supprimée (et quand elle est restaurée encore terminée) ; une valeur envoyée par un client est ignorée. Lue par `GET /api/tasks?closed_since=…` (issue #6) ; absente du schéma de l'app. Tâches fermées avant 0044 : date de suppression, ou fin de leur dernière entrée de temps (sous-tâches comprises) |
| `tasks` | `tasks_parent_guard` (0022), `tasks_cascade_children` (0021) | sous-tâche : parent du même projet, sans parent lui-même, et une tâche qui a des sous-tâches n'en devient pas une ; créée sous une tâche déjà supprimée (hors ligne), elle est supprimée avec elle ; supprimer ou restaurer une tâche emporte ses sous-tâches, la déplacer d'un projet aussi |
| `timesheet_submissions` | `timesheet_submissions_guard` | une feuille commence `submitted` ; période et propriétaire immuables ; sans `manages()`, seulement `submitted` / `withdrawn` et pas de retour sur une feuille approuvée ; `decided_by` / `decided_at` posés |
| `budget_credits` | `budget_credits_guard` (0035) | une recharge reste sur un projet de son workspace et ne change ni de workspace ni de projet. RLS : managers seulement, en lecture comme en écriture |
| `reminders` | `reminders_guard` (0022) | auteur posé depuis le JWT ; personne, semaine et auteur immuables ; la personne relancée ne change que `seen_at`. RLS : relancer ceux qu'on encadre (`manages()`), jamais soi ; lire les siennes et celles de son équipe ; marquer vue la sienne |
| `timesheet_submissions` | `timesheet_submissions_apply` | approuver verrouille les entrées de la période (date locale), rouvrir les déverrouille (avec `bypass_guard`) |
| `time_off_requests`, `time_off_allowances` | `*_policy` (0022) | la politique est du workspace de la ligne |
| `time_off_requests` | `time_off_requests_guard` | une demande commence `pending`, approuvée d'office si la politique n'exige pas d'approbation ; le demandeur ne peut que modifier une demande en attente ou l'annuler ; décision par `can_decide_time_off()` ; `decided_by` / `decided_at` posés |
| `invoices` | `invoices_before_write` | numéro `<invoice_prefix>-<année>-0001` continu par workspace et par année (`clockifai_private.invoice_counters`) ; échéance = émission + `invoice_due_days` ; sous-total, remise, TVA et total recalculés depuis les lignes |
| `invoice_items` | `invoice_items_before_write` / `_after_write` | montant = quantité × prix unitaire ; toute modification de ligne recalcule la facture |
| `invoice_entries`, `time_entry_tags` | `*_same_workspace` (0022) | facture, entrée et tag sont du workspace du lien ; le tag d'une entrée porte la personne de l'entrée |
| `user_group_members`, `team_manager_assignments` | `team_rows_check` | le groupe appartient au même workspace |
| `team_manager_assignments`, `user_group_members`, `user_groups`, `workspace_members` | `*_scope` | `refresh_team_scope()` : recalcul différentiel de `team_scope` (lignes inchangées conservées), un recalcul à la fois par workspace |
| `auth.users` | `on_auth_user_created` | profil + workspace personnel (profil seul pour un agent) ; le créateur d'un workspace en devient propriétaire |

Écritures du serveur sur les entrées d'agent : la fonction `agent_entry_write` (exécutable par `service_role` et
Flask seulement) reprend les contrôles de `time_entries_guard`, que Flask contourne faute de JWT. Elle refuse
d'écrire dans une entrée supprimée, verrouillée, facturée, antérieure à `lock_entries_before` ou dans une période
approuvée, et renvoie la raison.

Les écritures client passant par upsert, la politique SELECT doit accepter la nouvelle ligne : c'est pourquoi le
créateur d'un workspace peut le lire avant que son adhésion de propriétaire existe (migration 0005).
