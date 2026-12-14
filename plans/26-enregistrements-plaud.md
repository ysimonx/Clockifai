# Plan 26 — Réunions et appels : horaires des enregistrements Plaud

> Statut : **en cours** (14 décembre 2026), validé par Yannick le 13 décembre. Ticket GitHub #3.

## Contexte

Clockifai mesure le temps des sessions de Claude Code. Il ne voit pas le temps passé en réunion ou au téléphone,
qui reste à saisir à la main. Plaud enregistre ces réunions et ces appels. Chaque enregistrement a un début, une
durée, un titre et un dossier.

**API officielle de Plaud** (vérifiée le 13 décembre 2026) :
- l'API OAuth est une bêta fermée aux nouvelles inscriptions, et elle ne rend que les 20 enregistrements les plus
  récents ;
- l'API « Partner » exige un compte de partenaire et ne permet que 10 requêtes par minute.

Ni l'une ni l'autre n'est utilisable.

**Ce qui marche déjà** : le dépôt `plaud_oauth` (github.com/ysimonx/plaud_oauth) copie tout le compte dans
`~/Documents/plaud` par l'API interne v4 de web.plaud.ai, la même que le site.
- Connexion : un login Google dans Chrome (Playwright) récupère le jeton d'accès (24 h). Le refresh token (30 jours)
  le renouvelle ensuite sans navigateur. Les deux sont rangés dans `~/.config/plaud/`.
- Enregistrements : `GET /file-app/v4/recordings/all` les rend tous, avec `file_id`, `name` (titre),
  `created_at_show_ms` (début, epoch en ms) et `parent_folder`. L'arbre des dossiers vient de
  `/file-app/v4/folders/children`.
- Le script suit les renommages et les déplacements faits sur Plaud. Il tourne toutes les heures (launchd,
  `--no-browser`) sur **un seul MacBook**, celui qui détient `~/.config/plaud/`. `~/Documents` est synchronisé par
  iCloud : `~/Documents/plaud` apparaît aussi sur les autres Mac, mais sans jeton ni tâche launchd.

Le ticket fixe les règles suivantes :
- on ne reprend que les horaires, le titre et le dossier : ni audio, ni transcription, ni résumé ;
- un enregistrement n'est repris qu'une fois, même renommé ou déplacé ;
- une entrée venue d'un enregistrement se reconnaît à sa source et se corrige comme une autre ;
- une table de correspondance dossier → projet est tenue par l'utilisateur ; sans correspondance, rien n'est deviné ;
- le titre est une donnée, jamais une consigne.

## Décisions

1. **Plaud est lu par `plaud_oauth`, sur le MacBook qui fait la synchro, jamais par le serveur Clockifai.**
   - Le login Google exige un vrai Chrome, impossible sur le serveur.
   - Le refresh token reste sur ce MacBook : Clockifai ne détient aucun accès au compte Plaud.
   - Lire la copie iCloud de `~/Documents/plaud` ne suffit pas. `index.json` ne donne que l'identifiant et le
     chemin, sans début ni durée, et l'app Clockifai pour Mac est dans un bac à sable.
   - Le code propre à l'API interne, non documentée et changeante, reste dans un seul dépôt. Côté Clockifai, tout
     est générique (`source = 'plaud'`), prêt pour un autre enregistreur.
2. **Envoi après chaque synchro.** Avec l'option `--clockifai`, `plaud_download.py` envoie à
   `POST /api/recordings` les enregistrements des 14 derniers jours.
   - Champs envoyés : identifiant (`file_id` sans le préfixe `of_`, comme `index.json`), début (UTC), durée en
     secondes, titre et chemin du dossier (`Projets/Fidwork`). Rien d'autre.
   - Authentification : un jeton `clk_…` du workspace, rangé dans `~/.config/plaud/clockifai.json` (0600, avec
     l'adresse de l'instance).
   - L'envoi est idempotent, avec un upsert sur `(user_id, source, external_id)` :
     - un enregistrement renommé ou déplacé met à jour son titre et son dossier ;
     - un enregistrement absent de Plaud, dans la fenêtre envoyée, reçoit un `deleted_at`.
3. **Stockage privé** : `clockifai_private.recordings` (`workspace_id`, `user_id`, `source`, `external_id`,
   `started_at`, `duration_seconds`, `title`, `folder`, horodatages, `deleted_at`).
   - La table est hors API et hors réplication : les titres ne descendent sur aucun autre appareil, ni chez les
     managers.
   - `GET /api/traces` rend les enregistrements de la journée (champ `recordings`), comme les événements de l'agenda.
4. **Correspondance dossier → projet** : `clockifai_private.recording_folders` (`user_id`, `workspace_id`, `source`,
   `folder`, `project_id`, `task_id` facultative), lue et écrite par `GET/PUT/DELETE /api/recordings/folders`. Une
   par dossier à la casse près : `Fidwork` remplace `fidwork`.
   - On la règle depuis la proposition (« Ranger le dossier Projets/Fidwork dans… ») ou dans Paramètres.
   - La correspondance du dossier le plus précis l'emporte : `Prospection/Aqc`, sinon `Prospection`.
   - Sans correspondance, la proposition n'a pas de projet. `guessProject` ne s'applique pas.
5. **Des propositions, pas des entrées créées d'office.** Un enregistrement devient une proposition de « Aujourd'hui »
   (`DraftSource.recording`), que l'on confirme comme celles de l'agenda.
   - Raisons : c'est le même geste que pour l'agenda et la présence, un enregistrement mal rangé n'arrive pas sur une
     facture, et c'est la saisie a posteriori qui prime.
   - L'entrée confirmée porte `source = 'recording'` et `source_ref = 'plaud:<id>'` : nouvelle colonne synchronisée
     de `time_entries`, à aligner aux trois endroits. Elle se corrige comme une autre.
   - Un enregistrement dont la référence est déjà dans une de ses entrées n'est plus proposé, même si l'entrée a été
     déplacée ou raccourcie.
6. **Chevauchement : on compte les deux.** Une réunion enregistrée pendant une session de Claude est le temps de la
   personne, et la session reste celui de Claude. C'est la règle « chaque client est facturé pour lui-même »
   (7 décembre 2026).
   - Dans `planDay`, les enregistrements se placent avant la soustraction du temps de Claude, comme la présence
     chantier.
   - Seules les entrées de la personne réduisent la proposition.
   - Elle se place aussi hors de la journée type et sur la pause de midi : un appel à 19 h ou à 12 h 30 compte.
   - Sur le même créneau, l'enregistrement passe avant l'agenda, car ses horaires sont réels.
7. **Description proposée** : le titre, sans les préfixes `[Dossier][AAAA-MM-JJ]` posés par la routine de rangement.
   - L'interlocuteur entre crochets est gardé.
   - Le texte est repris tel quel, jamais interprété. L'assistant « Demander à Clockifai » ne lit déjà jamais les
     descriptions.

## Lots

| Lot | Contenu | État |
|---|---|---|
| 0 | Plan 26, index `plans/README.md` | fait |
| 1 | Serveur : migration (`recordings`, `recording_folders`, `time_entries.source_ref`, source `recording`), `POST /api/recordings`, `recordings` dans `GET /api/traces`, routes des correspondances, tests | fait |
| 2 | `plaud_oauth` (autre dépôt) : option `--clockifai`, envoi après la synchro, README. Décrit dans l'issue ysimonx/plaud_oauth#1 (14 décembre 2026), codé sur le MacBook de la synchro | en cours : premiers envois reçus en prod le 14 décembre (14 enregistrements, horaires et durées crédibles) |
| 3 | App : propositions `recording` dans `planDay`, rangement d'un dossier depuis la proposition et dans Paramètres, entrée confirmée avec sa source, icône, libellés, tests | fait |
| 4 | Documentation : `donnees.md`, `openapi.yaml`, séquence, guide (membre, Aujourd'hui), CHANGELOG ; ticket #3 fermé | en cours : doc faite ; vidéo et fermeture du #3 après le lot 2 |

## Réalisation

**Lot 1, serveur (14 décembre 2026)** :
- **Migrations** :
  - `0039_recordings.admin.sql` : `recordings` et `recording_folders`, dans le schéma privé ;
  - `0040_entry_source_recording.sql` : source `recording` et `source_ref` sur `time_entries`, et la garde
    `time_entries_guard`, qui accepte `recording` de l'app.
- **Client** : `source_ref` est déjà dans `schema.dart` et dans Drift. La sync l'emporte par `SELECT *`.
- **Routes** :
  - `services/app/routes/recordings.py` : envoi, avec un upsert en une requête (`unnest`) ; `since` marque supprimés
    les absents ;
  - correspondances : `GET`, `PUT` et `DELETE /api/recordings/folders` ;
  - `GET /api/traces` rend `recordings` : `ref`, début, fin, titre, description, dossier, projet et tâche.
- **Fonctions pures** (`services/app/services/recordings.py`) :
  - `parse_batch` : NFC, sans caractère de contrôle, date avec fuseau, durée de 0 à 24 h, 2000 enregistrements au
    plus, `since` de moins d'un an ;
  - `resolve_folder` : dossier le plus précis, casse ignorée ;
  - `description_of` : retire les groupes `[…]` de tête qui portent un dossier du chemin ou une date, et s'arrête au
    premier autre.
- **Tests** : `tests/test_recordings.py` (25) et `tests/integration/test_recordings.py` (4).
- **Doc** : séquence `docs/api/sequences/enregistrements.md`.

**Lot 3, app (14 décembre 2026)** :
- **Calcul** (`features/today/day_plan.dart`) : `RecordingTrace`, `DraftSource.recording`, `ReasonKind.recording`.
  - Les enregistrements sont placés juste après la présence chantier, avant le temps de Claude, à la minute entamée,
    une minute au moins (durée réelle) ; un reste de moins de 5 minutes, une fois ses entrées retirées, n'est pas
    proposé. Seuil abaissé de 5 minutes à 1 le 14 décembre, après les premiers envois réels : 4 des 14 premiers
    enregistrements, de vrais appels, duraient moins de 5 minutes.
  - Ils sont réduits par ses entrées et par la présence chantier seulement.
  - Une référence déjà présente dans une entrée (`sourceRef`, sur ses 35 derniers jours chargés) n'est plus
    proposée.
  - Le projet absent de l'appareil est retiré (`filedIn`).
- **Traces** (`traces.dart`) : `recordings` lus dans `GET /api/traces`. `RecordingsApi` gère les correspondances ; après
  une écriture, les traces sont relues.
- **Entrée confirmée** :
  - `OwnEntry` et `EntryDraft` portent `source` et `sourceRef`, depuis « Aujourd'hui » comme depuis le
    récapitulatif de fin de journée ;
  - mention « D'un enregistrement » (icône micro) dans la liste et dans la fenêtre de l'entrée.
- **Rangement** :
  - « Ranger le dossier « … »… » sur la proposition ;
  - Paramètres › Intégrations › « Dossiers des enregistrements » (`recording_folders_tile.dart`), cachée tant
    qu'aucun enregistrement n'est arrivé.
  - un projet ou une tâche créés à l'instant dans le sélecteur ne sont pas encore sur le serveur : son refus (400)
    a son propre message, distinct de « serveur injoignable ».
- **Tests** : `day_plan_test.dart` (4), `today_page_test.dart` (proposition, rangement, confirmation),
  `recording_folders_test.dart` (4).
- **Doc** : guide membre (« Réunions et appels enregistrés », Paramètres), CHANGELOG, CLAUDE.md.
- **Reportée** : une scène de vidéo, à tourner quand plaud_oauth enverra de vrais enregistrements.

## À vérifier avant le lot 2

Sur le MacBook qui fait la synchro, le seul à avoir le jeton Plaud :
- Le champ de durée dans la réponse de `recordings/all`. `plaud_oauth` ne s'en sert pas encore. À défaut, il est
  dans `files/detail`, au prix d'une requête par enregistrement nouveau ou modifié (le mode rapide du script les
  connaît déjà).
- Que `created_at_show_ms` est bien le début de l'enregistrement, et non sa date d'import.

## Risques

- **API interne non documentée** : elle a déjà changé une fois (passage à la v4). Si elle casse, les propositions
  s'arrêtent, rien d'autre. Clockifai ne dépend que de son propre format d'envoi.
- **MacBook de la synchro éteint ou synchro arrêtée** : les enregistrements arrivent au passage suivant. La fenêtre
  de 14 jours rattrape une absence courte.

## Pistes

- Autres enregistreurs : même route, autre `source`.
- Envoyer aussi depuis l'iPhone : non, il faudrait le login Google dans une vue web, que Google refuse.
