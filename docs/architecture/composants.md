# Composants et flux

État actuel de la pile Clockifai. Déploiement local et production : [deploiement.md](deploiement.md) ;
tables, Sync Streams et droits : [donnees.md](donnees.md).

## Vue d'ensemble

```mermaid
flowchart TB
  subgraph clients["Clients : une seule app Flutter, base SQLite locale (Drift sur PowerSync)"]
    direction LR
    web["Navigateur<br/>app web"]
    mac["macOS<br/>+ icône de barre de menus"]
    mob["iOS, Android"]
    kio["Tablette kiosque<br/>écran Kiosque, sans compte"]
  end

  cc["Postes de développement<br/>Claude Code + plugin clockifai (hooks)"]

  edge["Reverse proxy partagé ~/edge<br/>Caddy, TLS Let's Encrypt<br/>(serveur partagé ; sinon clockifai-web fait le TLS)"]

  subgraph pile["Pile Clockifai : Docker Compose, réseau interne"]
    caddy["clockifai-web<br/>Caddy : routage par nom d'hôte<br/>+ build Flutter web"]
    subgraph supa["Supabase (copie épinglée de docker/ v1.26.08)"]
      kong["Kong<br/>passerelle des API"]
      auth["Auth (GoTrue)<br/>comptes, JWT"]
      rest["PostgREST<br/>API REST + RPC"]
      unused["Realtime, Storage, Functions<br/>(présents, non utilisés)"]
      studio["Studio + postgres-meta<br/>console d'administration"]
      db[("Postgres 17<br/>base postgres")]
      pooler["Supavisor<br/>pool de connexions"]
    end
    ps["PowerSync<br/>Open Edition"]
    psdb[("base powersync_storage<br/>même instance Postgres")]
    flask["Flask services<br/>gunicorn 1 worker + APScheduler"]
    migrate["migrate<br/>one-shot à chaque démarrage"]
    backup["backup<br/>pg_dump quotidien"]
  end

  smtp["Serveur SMTP<br/>(facultatif)"]
  ical["Agendas des personnes<br/>adresses iCal privées (https)"]
  claudeapi["API Anthropic (Claude)<br/>assistant, facultatif"]
  fidwork["Fidwork<br/>(plan 02 en attente, non branché)"]

  web & mac & mob & kio -->|"HTTPS"| edge
  cc -->|"HTTPS, jeton clk_…<br/>APP_DOMAIN /api/activity, /api/claude"| edge
  edge -->|"HTTP, réseau Docker edge"| caddy
  caddy -->|"APP_DOMAIN /api/*"| flask
  caddy -->|"SUPABASE_DOMAIN /auth/v1, /rest/v1…"| kong
  caddy -->|"SUPABASE_DOMAIN autres chemins<br/>basic auth"| studio
  caddy -->|"SYNC_DOMAIN"| ps
  kong --> auth
  kong --> rest
  kong --> unused
  auth -->|"schéma auth"| db
  rest -->|"SQL sous RLS<br/>rôle authenticated"| db
  studio --> db
  pooler -->|"accès depuis l'hôte"| db
  db -->|"réplication logique<br/>publication powersync"| ps
  ps --> psdb
  flask -->|"psycopg, rôle postgres<br/>hors RLS"| db
  flask -->|"API admin GoTrue<br/>invitations, agents"| kong
  flask -->|"emails d'invitation"| smtp
  flask -->|"lecture des agendas reliés<br/>https public seulement"| ical
  flask -->|"questions de l'assistant<br/>totaux seulement"| claudeapi
  auth -->|"emails de connexion"| smtp
  migrate -->|"supabase/migrations/*.sql"| db
  backup -->|"pg_dump"| db
  fidwork -.->|"outbox partner_calls"| flask
```

Les trois noms DNS (`APP_DOMAIN`, `SUPABASE_DOMAIN`, `SYNC_DOMAIN`) arrivent tous sur `clockifai-web`, qui route
selon l'hôte (`deploy/Caddyfile`) :

| Domaine | Chemin | Destination |
|---|---|---|
| `APP_DOMAIN` | `/api/*` | Flask (`services:5000`) |
| `APP_DOMAIN` | `/guide/*` | guide utilisateur (`docs/guide` monté en lecture seule sur `/srv/guide`, vidéos comprises) |
| `APP_DOMAIN` | le reste | build Flutter web (`/srv/web`, repli sur `index.html`) |
| `SUPABASE_DOMAIN` | `/auth/v1/*`, `/rest/v1/*`, `/graphql/v1`, `/realtime/v1/*`, `/storage/v1/*`, `/functions/v1/*`, `/mcp`, `/sso/*` | Kong (`kong:8000`) |
| `SUPABASE_DOMAIN` | le reste | Studio (`studio:3000`), réseau local seulement (`STUDIO_ALLOWED_IPS`, sinon 403), puis basic auth `DASHBOARD_USERNAME` / `DASHBOARD_PASSWORD` |
| `SYNC_DOMAIN` | tout | PowerSync (`powersync:8080`) |

L'app web appelle Flask sur sa propre origine (`SERVICES_URL` vide dans l'image) ; les apps natives utilisent
`https://<APP_DOMAIN>` (`make app-config-prod`).

## Composants

| Composant | Conteneur | Image / version | Rôle | Port interne | Exposé |
|---|---|---|---|---|---|
| Caddy + app web | `clockifai-web` | `caddy:2-alpine` ; app web compilée sur le poste par `make deploy`, montée depuis `app/build/web-prod` | TLS (ou HTTP derrière `~/edge`), routage par hôte, fichiers du build web et du guide | 80, 443 | profil prod : 80/443 sur l'hôte, ou réseau `edge` |
| Kong | `supabase-kong` | `kong/kong:3.9.3`, 2 processus nginx (`deploy/supabase.override.yml`) | passerelle des API Supabase (clés `anon` / `service_role`) ; en local, Studio sur `/` en basic auth | 8000, 8443 | local : 8000, 8443 |
| Auth | `supabase-auth` | `supabase/gotrue:v2.189.0` | comptes, JWT HS256, liens d'invitation, emails | 9999 | via Kong `/auth/v1` |
| PostgREST | `supabase-rest` | `postgrest/postgrest:v14.12` | API REST sur le schéma `public` : écritures des clients (upsert), RPC `set_kiosk_pin` | 3000 | via Kong `/rest/v1` |
| Realtime | `realtime-dev.supabase-realtime` | `supabase/realtime:v2.102.3` | fourni avec Supabase, non utilisé par l'app | 4000 | via Kong |
| Storage, imgproxy | `supabase-storage`, `supabase-imgproxy` | `supabase/storage-api:v1.60.4`, `darthsim/imgproxy:v3.30.1` | non utilisés par l'app | 5000 | via Kong |
| Edge Functions | `supabase-edge-functions` | `supabase/edge-runtime:v1.74.0` | non utilisé | 9000 | via Kong |
| Studio, meta | `supabase-studio`, `supabase-meta` | `supabase/studio:2026.08.03-sha-022b374`, `supabase/postgres-meta:v0.96.6` | console : comptes, données, SQL | 3000, 8080 | local : Kong `/` ; prod : `SUPABASE_DOMAIN` hors API |
| Postgres | `supabase-db` | `supabase/postgres:17.6.1.136` | bases `postgres` (schéma, RLS, triggers) et `powersync_storage` ; `wal_level = logical` | 5432 | non publié |
| Supavisor | `supabase-pooler` | `supabase/supavisor:2.9.5` | pool pour les connexions depuis l'hôte (session 5432, transaction 6543) | 5432, 6543 | local : 5432, 6543 |
| PowerSync | `clockifai-powersync` | `journeyapps/powersync-service:1.26.1` (`POWERSYNC_VERSION`) | réplication logique → buckets → clients ; Sync Streams de `powersync/sync-config.yaml` | 8080 | local : 8080 ; prod : `SYNC_DOMAIN` |
| Flask | `clockifai-services` | construite par `services/Dockerfile` (`python:3.12-slim-bookworm`, uv, gunicorn) | exports, factures PDF (WeasyPrint), invitations, kiosque, jetons personnels et temps des agents Claude, marketplace du plugin Claude Code (copié depuis `integrations/`), tâches planifiées | 5000 | local : 5050 ; prod : `APP_DOMAIN/api` |
| migrate | `clockifai-migrate` | `postgres:17-alpine` | rejoue `supabase/migrations/` (suivi `clockifai_meta.schema_migrations`) avant PowerSync et Flask | — | — |
| backup | `clockifai-backup` | `postgres:17-alpine` | profil prod : `pg_dump` quotidien à `BACKUP_HOUR`, rétention `BACKUP_KEEP_DAYS` (14 j), dans `deploy/backups/` | — | — |

Ports « exposés » ci-dessus : publiés sur l'hôte par les fichiers compose de base. Derrière `~/edge`, l'override
`docker-compose.edge.yml` les retire tous (voir [deploiement.md](deploiement.md)).

## Plugin Claude Code

`integrations/claude-code/` : hooks Claude Code (script Python 3.9, bibliothèque standard) installés sur les postes
de développement. Ils envoient les événements des sessions à `POST /api/activity/events` avec un jeton personnel ;
Flask en tire les entrées de l'agent du pilote ([séquence](../api/sequences/claude-code.md)).

- **Distribution** : l'image `services` embarque le plugin (contexte de build nommé `integrations`,
  `deploy/docker-compose.yml`) et le sert comme marketplace : `https://<APP_DOMAIN>/api/claude/marketplace.json`
  référence un zip dont l'adresse de l'instance est la valeur par défaut, et dont l'empreinte SHA-256 tient lieu
  de version. Claude Code refuse une archive en `http://` ou sur `localhost` : en local, la marketplace
  `clockifai-dev` est le dossier `integrations/` du dépôt.
- **Sur le poste** : état dans `~/.cache/clockifai/` (dernier HEAD vu par dossier de travail, file d'attente
  `spool.jsonl` quand l'instance ne répond pas, journal des échecs `hook.log`).

Tâches planifiées de Flask (`services/app/jobs/`, un seul worker donc un seul scheduler) :

- `auto_stop_long_timers` toutes les `JOB_AUTOSTOP_INTERVAL_MIN` minutes (5) : arrête à `start_at + auto_stop_after_hours`
  les chronomètres qui dépassent la limite du workspace (0 = jamais) ;
- `purge_soft_deleted` chaque jour à 04:15 UTC : supprime physiquement les lignes soft-deleted depuis plus de
  `JOB_PURGE_DELETED_AFTER_DAYS` jours (30) dans `time_entries`, `tasks`, `projects`, `clients`, `tags`,
  `workspace_members`, `workspaces` ;
- `close_idle_agent_entries` chaque minute : recalcule les sessions Claude Code dont une entrée d'agent tourne
  sans activité depuis 10 minutes, ce qui la ferme à sa dernière activité ;
- `close_idle_agent_tasks` chaque jour à 04:00 UTC : termine (`status = 'done'`) les tâches et sous-tâches créées
  pour un agent (`clockifai_private.agent_tasks`) sans temps depuis `JOB_CLOSE_IDLE_TASKS_AFTER_DAYS` jours (7 ;
  0 = jamais), sous-tâches comprises, entrée en cours exceptée ; Claude qui reprend le sujet les rouvre ;
- `purge_activity_events` chaque jour à 04:30 UTC : supprime les événements bruts reçus il y a plus de 30 jours ;
- `budget_alerts` chaque heure (à la 7e minute) : projets et tâches qui franchissent 80 puis 100 % de leur budget
  (heures, montant) ou de leur estimation ; chaque seuil est noté une fois dans `clockifai_private.budget_alerts`, et
  les managers actifs reçoivent un email (SMTP), dans la langue de leur profil ;
- `send_scheduled_reports` toutes les 15 minutes : rapports partagés planifiés dont la semaine ou le mois vient de
  finir (8 h dans le fuseau de leur auteur), PDF en pièce jointe ; la période envoyée est notée, jamais deux fois.
  Rien sans SMTP.

## Chemin d'une écriture

```mermaid
flowchart LR
  ui["Écran Flutter"] -->|"dépôt (repositories/)"| local[("SQLite locale<br/>vues PowerSync")]
  local -->|"file CRUD locale"| conn["SupabaseConnector.uploadData"]
  conn -->|"upsert / update / delete<br/>JWT de l'utilisateur"| rest["PostgREST"]
  rest -->|"RLS + triggers"| db[("Postgres")]
  db -->|"réplication logique"| ps["PowerSync"]
  ps -->|"Sync Streams"| others["Base locale de chaque appareil concerné<br/>(dont l'appareil d'origine)"]
```

1. L'UI ne parle jamais à Supabase pour les données : elle écrit dans la base locale par les dépôts de
   `app/lib/data/repositories/`, ce qui fonctionne hors ligne.
2. PowerSync met l'opération en file ; `SupabaseConnector.uploadData` la rejoue par PostgREST, une transaction à la
   fois : insertion en `upsert` (sans les `null` ni les colonnes serveur `updated_at`, `duration_seconds`), mise à jour
   en `update`, suppression en `delete`.
3. Postgres applique la RLS puis les triggers (verrouillage, limite de chronomètres, garde des rôles, approbations,
   numérotation de facture…, voir [donnees.md](donnees.md)). Un refus définitif (codes `22…`, `23…`, `42501`) est
   abandonné et signalé à l'utilisateur ; la donnée locale est corrigée par la synchronisation suivante. Une erreur
   réseau ou serveur temporaire est réessayée.
4. Le changement validé part dans la réplication logique (publication `powersync`, rôle `powersync_role`
   `BYPASSRLS`) ; PowerSync recalcule les buckets et le redescend à tous les clients dont les Sync Streams
   couvrent la ligne. Une ligne soft-deleted sort des flux et disparaît des bases locales.
5. Le flux de PowerSync n'a pas de délai de lecture : après une mise en veille, il peut rester ouvert sans plus rien
   recevoir, et l'app montre des données figées. `SyncService` le reconnecte quand il se dit connecté sans avoir
   terminé de point de contrôle depuis 10 minutes (vérifié chaque minute), ou depuis 2 minutes au retour de l'app au
   premier plan. Une reconnexion coûte un point de contrôle, qui rafraîchit aussi `lastSyncedAt` ; au-delà de
   15 minutes, le pied du menu affiche l'âge de la dernière synchro.

Flask n'écrit pas par ce chemin : il se connecte directement à Postgres (rôle `postgres`, hors RLS). Sans JWT,
`auth.uid()` est nul et les gardes des triggers laissent passer ; Flask fait donc ses propres contrôles
(`require_workspace`, PIN du kiosque). Les triggers qui ne dépendent pas de l'utilisateur (limite de chronomètres,
calcul des durées, numérotation) s'appliquent quand même.

## Authentification

- **Comptes** : Supabase Auth (email + mot de passe, ou lien reçu par email). Le JWT d'accès (HS256, secret
  `JWT_SECRET`, audience `authenticated`) sert partout :
  - PostgREST l'applique à la RLS (`auth.uid()`) ;
  - PowerSync l'accepte tel quel (`client_auth.supabase`, `powersync/service.yaml`) : `fetchCredentials` renvoie le
    jeton de la session Supabase ;
  - Flask le vérifie (`services/app/auth.py`, HS256 ou JWKS), puis contrôle l'appartenance active au workspace
    demandé et le rôle minimal (`require_workspace`).
- **Kiosque** : la tablette n'a pas de compte. Un admin crée un appareil (`POST /api/kiosk/devices`) ; le jeton
  `kio_…` est affiché une seule fois, seul son SHA-256 est stocké (`kiosk_devices.token_hash`). L'appareil envoie
  `X-Kiosk-Token` ; chaque pointage exige le PIN du membre (4 à 8 chiffres, haché bcrypt dans
  `clockifai_private.member_pins`, posé par la RPC `set_kiosk_pin`). Anti force brute en mémoire : 5 échecs bloquent
  le couple (appareil, membre) 5 minutes.
- **Studio** : basic auth (`DASHBOARD_USERNAME` / `DASHBOARD_PASSWORD`), par Kong en local, par Caddy en prod,
  où il n'est en plus accessible que depuis le réseau local (`STUDIO_ALLOWED_IPS`).
- **Jeton personnel** : `Authorization: Bearer clk_…`, créé pour un poste quand son hook le retire après validation
  d'un lien par un membre (`/api/claude/link`, routes sans compte pour le poste) ou par `POST /api/tokens`, et
  utilisé par les hooks Claude Code, l'extension VSCode et le serveur MCP du plugin (lecture des tâches,
  `GET /api/tasks`, plan 28). Le poste le garde dans le dossier de données du plugin (droits `0600`). Seul son SHA-256 est stocké
  (`clockifai_private.api_tokens`) ; il porte un workspace, et il est refusé s'il est révoqué ou si son
  propriétaire n'est plus membre actif. Les routes `/api/activity/*` acceptent aussi le JWT de l'app.
- **Service** : Flask appelle l'API admin GoTrue avec la clé `service_role` (invitations, comptes des agents
  Claude) ; la route `POST /api/jobs/purge-deleted` n'accepte qu'un JWT `service_role`.
- **Barre de menus macOS** : le panneau natif SwiftUI n'a accès à aucune donnée ni à aucun jeton ; il reçoit l'état
  et renvoie ses commandes par le canal `clockifai/menu_bar`, exécutées par l'app Flutter sur la base locale.
