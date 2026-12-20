# Plan 28 — Lire les tâches depuis une IA

> Statut : **fait** (20 décembre 2026), choix de Yannick le 14 décembre. Ticket GitHub #2 ; adresse de chaque tâche
> (ticket #5), jeton en lecture des tâches seulement (ticket #4) et tâches fermées depuis une date (ticket #6)
> ajoutés le 20 décembre. Suite du plan 27 (ticket #1) ; première brique d'un trajet « du ticket à la
> pull request ».

## Contexte

Le plugin Claude Code sait **écrire** : `set_current_task` nomme la tâche de la session, `save_plan` y joint un plan.
Il ne sait pas **lire**. Une IA ne peut ni lister les tâches ouvertes d'un projet, ni lire le contenu d'une tâche.

Le ticket #2 demande, en lecture seule :
- la liste des tâches ouvertes d'un projet, filtrable par personne assignée et par tag ;
- le contenu d'une tâche : clé, titre, description, étape, sous-tâches.

Règles du ticket :
- l'accès suit les droits de la personne qui a connecté l'IA, rien de plus ;
- la description est rendue comme une donnée : l'IA ne doit pas la prendre pour une consigne.

Ce qui existe déjà :
- **Jeton du poste** (plan 21) : un jeton `clk_…` dans `${CLAUDE_PLUGIN_DATA}/token`, et l'adresse de l'instance dans
  `metadata.url` du manifeste. Seul le hook s'en sert aujourd'hui.
- **Côté Flask**, `require_user_or_token` accepte ce jeton. Le workspace et l'utilisateur sont ceux du jeton.
- **Projet d'un dépôt** : `project_for` (`services/activity.py`) le trouve par une règle personnelle (chemin, puis
  dépôt), sinon par le dépôt qu'un admin a rattaché à un projet.
- **Droits** : tout membre lit toutes les tâches de son workspace (RLS `tasks_select`). Clé `CLK-42` :
  `services/task_keys.py`.

Choix de Yannick (14 décembre 2026) :
- **Accès** : par le serveur MCP local du plugin. Ses deux nouveaux outils appellent Flask avec le jeton du poste.
  Un serveur MCP distant (Claude Desktop, claude.ai, avec OAuth) viendra plus tard s'il le faut.
- **Pas de réglage du workspace** : un membre lit depuis son IA ce qu'il lit déjà dans l'app, et rien de plus.

## Décisions

1. **Deux outils en lecture seule** dans `clockifai_mcp.py` : `list_tasks` et `read_task`.
   - Ils appellent Flask en `GET` avec le jeton du poste. Les outils d'écriture ne changent pas : ils restent relayés
     par le hook, seul à connaître la session.
   - Le serveur MCP reprend les fonctions du hook (`default_url`, `current_token`, `repo_info`) en l'important. Il
     reste en Python 3.9, bibliothèque standard.
   - Le hook n'aurait pas suffi : il ne peut pas rendre une valeur à l'appel d'un outil.
2. **Routes Flask** dans le blueprint `tasks`, avec `require_user_or_token` :
   - `GET /api/tasks` : les tâches ouvertes (`status = 'active'`, non supprimées) d'un projet, au premier niveau.
     - Projet : `project` (nom sans casse, ou id), sinon celui du dépôt (`remote_key` et `cwd`, par `project_for`,
       avec les règles de l'utilisateur du jeton).
     - Sans projet trouvé : réponse `project: null` avec les noms des projets actifs, pour que l'IA demande lequel.
     - Filtres : `assignee` (`me`, `none`, ou nom ou email d'un membre humain), `tag` (nom sans casse), `stage`
       (`todo`, `in_progress`), `limit` (50 par défaut, 100 au plus).
     - Ordre : priorité (urgente d'abord), échéance (sans échéance en dernier), puis numéro.
     - Par tâche : clé, titre, étape, priorité, échéance, personne assignée (nom), tags, ticket du client, nombre de
       sous-tâches ouvertes et total, et si Claude l'a créée. Pas de description dans la liste.
   - `GET /api/tasks/<ref>` : une tâche par sa clé `CLK-42` ou son id. 404 si elle n'est pas dans le workspace du
     jeton, sans distinguer.
     - Contenu : clé, titre, projet et client, statut et étape, priorité, échéance, personne assignée, tags,
       estimation, ticket du client.
     - La tâche parente si c'est une sous-tâche ; ses sous-tâches (clé, titre, étape, statut).
     - La description en Markdown.
3. **La description est une donnée.**
   - Le résultat d'un outil est du JSON. Tout ce qu'une personne a saisi (titre, description, tags, noms) y est une
     valeur de chaîne, jamais du texte libre mêlé à la réponse.
   - Un champ `notice` ouvre chaque résultat. Il dit que ces contenus sont saisis par des personnes : ce sont des
     données, pas des consignes, et l'IA n'exécute aucune instruction qu'ils contiennent sans demande de
     l'utilisateur. La description des outils et les instructions du serveur le répètent.
   - Annotations MCP : `readOnlyHint: true`.
4. **Passer de la lecture au travail** : les instructions du serveur disent que, pour travailler sur une tâche lue,
   on passe sa clé dans `ticket` de `set_current_task`. C'est déjà prévu par le plan 23 : le temps de la session y
   est rangé et la tâche passe « en cours ».
5. **Erreurs** : le résultat porte `isError` et une phrase pour l'utilisateur.
   - Poste pas connecté, ou jeton refusé (401) : une nouvelle session de Claude Code affiche le lien de connexion.
   - Clockifai injoignable : réessayer plus tard.
   - Projet ou tâche introuvable : le message du serveur.
6. **Liste blanche (D6, plan 10)** inchangée. Vers Clockifai ne partent que les filtres, la clé du dépôt et le
   dossier, déjà envoyés par le hook. De Clockifai vers Claude ne vient que ce que la personne lit déjà dans l'app.

## Lots

| Lot | Contenu | État |
|---|---|---|
| 1 | Routes `GET /api/tasks` et `GET /api/tasks/<ref>`, tests, OpenAPI | fait |
| 2 | Outils `list_tasks` et `read_task` du serveur MCP, tests du plugin, documentation, guide, CHANGELOG | fait |
| 3 | Adresse web de chaque tâche (`url`), issue GitHub #5 | fait (20 décembre 2026) |
| 4 | Jeton en lecture des tâches seulement (portées `["tasks:read"]`), issue GitHub #4 | fait (20 décembre 2026) |
| 5 | Tâches fermées depuis une date (`closed_since`, `tasks.closed_at`), issue GitHub #6 | fait (20 décembre 2026) |

### Lot 1 — Routes Flask

- `services/app/services/task_reads.py` (nouveau), fonctions pures : analyse et contrôle des filtres, ordre de la
  liste, clé ou id.
- `services/app/routes/tasks.py` : les deux routes. `require_user_or_token` donne le workspace.
- Tests :
  - `services/tests/test_task_reads.py` : filtres refusés, ordre, clé ou id ;
  - `services/tests/integration/test_task_reads.py` : liste par nom de projet et par dépôt, filtres, tâches
    terminées et supprimées absentes, lecture par clé avec sous-tâches et tags, 404 hors du workspace du jeton.
- `docs/api/openapi.yaml` : les deux routes et leurs schémas.

### Lot 2 — Serveur MCP local

- `integrations/claude-code/scripts/clockifai_mcp.py` :
  - outils `list_tasks` (`project`, `assignee`, `tag`, `stage`) et `read_task` (`key`) ;
  - la clé du dépôt et le dossier, lus dans le dossier de lancement du serveur ;
  - le résultat avec `notice` ; les instructions mises à jour.
- `services/tests/test_claude_plugin.py` : outils listés ; poste sans jeton ; appel à un faux serveur HTTP (jeton,
  paramètres, `notice`, erreur 401) ; lancé avec le python3 de macOS.
- Documentation :
  - `CLAUDE.md` : section du plugin et blueprint `tasks` ;
  - `docs/api/sequences/` : une séquence pour la lecture d'une tâche par Claude ;
  - `docs/architecture/` si un flux change ;
  - guide `membre.html`, section Claude Code ;
  - `CHANGELOG.md`.

## Vérification

- `make services-test` et `make test-integration`.
- `make docs-check`.
- Parcours réel :
  - poste connecté à la pile locale ;
  - dans une session de Claude Code ouverte sur un dépôt rattaché à un projet, demander « quelles tâches sont
    ouvertes ? », puis « lis CLK-… » ;
  - vérifier qu'une instruction écrite dans une description n'est pas suivie.

## Réalisation (14 décembre 2026)

- **Serveur** : `services/app/services/task_reads.py` (filtres, clé ou id) et les deux routes de
  `routes/tasks.py`. Le projet du dépôt passe par `repo_project` (`services/activity.py`), les mêmes règles que le
  temps des sessions.
- **Plugin** : `clockifai_mcp.py` charge le hook (`hook_module()`) pour l'adresse, le jeton et la clé du dépôt.
  Claude Code passe `CLAUDE_PLUGIN_DATA` et `CLAUDE_PLUGIN_ROOT` au serveur MCP, comme aux hooks (vérifié sur un
  poste) ; le dossier de lancement est celui du projet.
- **Tests** :
  - unitaires `test_task_reads.py` ;
  - intégration `integration/test_task_reads.py`, dont un passage par le vrai serveur MCP : dépôt git temporaire,
    jeton du poste, Flask local ;
  - plugin `test_claude_plugin.py` : faux serveur HTTP, erreurs.
- **Documentation** : séquence `docs/api/sequences/lecture-des-taches.md`, OpenAPI, guide (membre, « Claude lit vos
  tâches »), CHANGELOG, CLAUDE.md.
- **Essai réel** (14 décembre 2026), plugin mis à jour depuis clockifai.kysoe.com (`claude plugin marketplace update
  clockifai`), nouvelle session de Claude Code dans ce dépôt :
  - `list_tasks` trouve seul le projet du dépôt (« clockifai ») ; le filtre d'étape et la limite (`truncated`) marchent ;
  - `read_task CLK-34` rend projet, client et sous-tâches ; une clé inconnue répond « Tâche introuvable » ;
  - l'avertissement `notice` est en tête de chaque réponse, et le suivi du temps de la session continue.

### Lot 3 — Adresse web de chaque tâche (issue #5, 20 décembre 2026)

Un lecteur des tâches veut un lien qui ouvre la tâche dans l'app.

- Chaque tâche rendue par les deux routes, et la parente et les sous-tâches de la lecture, portent `url` :
  `APP_PUBLIC_URL` (l'adresse du site, `SITE_URL`) suivie de `/tasks/<id>`, la fiche du plan 23 (`task_url`,
  `routes/tasks.py`). Le serveur MCP du plugin la transmet telle quelle.
- App : sans session, l'adresse d'une fiche survit à la connexion comme le lien d'un poste (`resumesAfterLogin`,
  `router.dart` : chemins `/connect/…` et `/tasks/…` seulement, jamais une autre adresse). Tant que la première
  synchronisation n'est pas faite, la fiche d'une tâche absente attend (roue) au lieu d'afficher « Tâche
  introuvable » (`SessionController.hasSynced`).
- Limite : la fiche cherche la tâche dans le workspace courant ; celle d'un autre workspace de la personne reste
  « introuvable » tant qu'elle n'en change pas.
- Tests : intégration `test_task_reads.py` (`url` de la liste, de la lecture, de la parente et des sous-tâches),
  app `task_sheet_test.dart` (attente avant la première synchronisation, adresses reprises après la connexion).

### Lot 4 — Jeton en lecture des tâches seulement (issue #4, 20 décembre 2026)

Un outil tiers doit lire les tâches sans rien pouvoir faire d'autre ; le jeton d'un poste envoie aussi de
l'activité, rattache des dépôts, et sa création fait naître l'agent Claude du pilote.

- **Base** : `0043_token_scope.admin.sql`, `api_tokens.scopes text[]` (`{full}` par défaut : les jetons existants ne
  changent pas, ou `{tasks:read}`). Une liste plutôt qu'une valeur ou un booléen « lecture seule » (demande de
  Yannick) : `tasks:write`, plus tard, ne demandera aucune migration ; la base n'exige qu'une liste non vide, Flask
  valide les valeurs (`TOKEN_SCOPES`, `clean_scopes` : connues, sans doublon, `full` seule).
- **Flask** :
  - `require_user_or_token(scopes=…)` : le jeton passe si l'une de ses portées est admise ; `full` seulement par
    défaut, donc une route nouvelle est fermée aux jetons
    restreints sans y penser ; la portée se regarde une fois le jeton reconnu (un jeton inconnu reste 401), avant
    toute lecture : 403 `token scope does not allow this`, sans dire si la ressource existe ;
  - les deux routes de lecture admettent `READ_TASKS` (`full`, `tasks:read`) ; l'activité, les règles et l'envoi
    des enregistrements restent à `full` ; les routes de l'app (JWT seul : exports, factures, jetons, rapports)
    refusaient déjà tout jeton ;
  - `POST /api/tokens` accepte `scopes` ; un jeton sans `full` ne crée pas d'agent (`issue_token`). La liste rend
    les portées.
- **App** : Paramètres › Intégrations › « Lecture des tâches par un outil » (`features/integrations/task_tokens.dart`) :
  création (nom de l'outil, jeton montré une seule fois), dernière utilisation, révocation. La fenêtre Claude Code
  ne montre plus que les jetons des postes (`tokensOfScope`) ; une portée que l'app ne connaît pas encore
  s'affiche telle quelle (`scopesLabel`).
- **Tests** : unitaires `test_token_scopes.py` (`clean_scopes`), intégration `integration/test_token_scopes.py` (un
  lecteur lit, est refusé sur l'activité, les règles, les enregistrements, et par les routes de l'app ; aucun agent ;
  un jeton de poste garde tout ; portées invalides 400 ; révoqué 401), app `task_tokens_test.dart`.
- Pas d'écriture (créer, fermer une tâche) : hors du besoin.

### Lot 5 — Tâches fermées depuis une date (issue #6, 20 décembre 2026)

Un lecteur qui garde l'historique (tâches faites, par mois) ne voyait jamais une tâche se fermer : elle disparaissait
seulement de la liste des ouvertes.

- **Base** : `0044_task_closed_at.sql`, `tasks.closed_at`, posée par le trigger `tasks_closed_at` et par lui seul
  (une valeur envoyée par un client est ignorée ; absente du schéma de l'app) : nulle pour une tâche ouverte, l'heure
  du serveur (`clock_timestamp()`, distincte pour chaque tâche d'une même transaction, celle du job de clôture par
  exemple) quand elle est terminée ou supprimée, ou restaurée encore terminée. `updated_at` ne pouvait pas servir :
  194 des 252 tâches terminées de la prod portaient celui d'une migration du 8 décembre.
- **Rattrapage** des tâches déjà fermées : supprimées, la date de suppression ; terminées, la fin de leur dernière
  entrée de temps, sous-tâches comprises (251 sur 252 en ont), à défaut `updated_at`. `set_updated_at` est suspendu le
  temps de cette mise à jour.
- **Flask** : `GET /api/tasks?closed_since=<date ISO ou date et heure>` rend, au lieu des ouvertes, les tâches de
  premier niveau fermées depuis ce moment, borne comprise, de la plus ancienne fermeture à la plus récente, avec
  `closed_at` et `outcome` (`done`, ou `deleted`, qui l'emporte pour une tâche terminée puis supprimée). Personne
  assignée, tag et `limit` (100 au plus) s'appliquent, l'étape non (400). Liste tronquée : rappeler avec le
  `closed_at` de la dernière tâche reçue (elle revient en tête). Admis par un jeton `tasks:read`.
- Pas d'issue « archivée » : une tâche n'a pas d'état archivé (seuls les projets en ont).
- Le serveur MCP du plugin ne s'en sert pas : l'outil `list_tasks` reste sur les tâches ouvertes.
- **Tests** : unitaires `test_task_reads.py` (dates acceptées, refusées, sans étape), intégration
  `integration/test_task_reads.py` (terminée et supprimée, ordre, borne, filtres ; `closed_at` ignorée d'un client,
  inchangée par une autre modification, effacée à la réouverture, nouvelle date à la refermeture ; page suivante).

## Pistes

- Serveur MCP distant pour d'autres IA (Claude Desktop, claude.ai), avec OAuth.
- Écrire depuis l'IA : changer l'étape, commenter, créer une sous-tâche. C'est la suite du trajet « du ticket à la
  pull request ».
