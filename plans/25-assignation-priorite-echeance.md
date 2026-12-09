# Plan 25 — Tâches : personne assignée, priorité, échéance

> Statut : **fait** (9 décembre 2026), validé par Yannick le 9 décembre. Reprend la fin du lot S du plan 04
> (`04-tickets.md`) ; la description et l'étape sont déjà faites par le plan 23.

## Contexte

Une tâche Clockifai a une clé `CLK-42`, une description, une étape, une estimation, un ticket client et ses commits
(plans 04, 19 et 23). Il manque de quoi organiser le travail à plusieurs : qui s'en occupe, ce qui presse, pour
quand.

Choix de Yannick (9 décembre 2026) :
- **Droits** : tout membre du workspace change la personne assignée, la priorité et l'échéance de n'importe quelle
  tâche, comme l'étape et la description (plan 23). L'estimation, la clôture et la suppression restent aux managers.
- **Assignation** : une seule personne par tâche, parmi les humains du workspace (jamais un agent). Une tâche créée
  par une session de Claude est assignée d'office à son pilote.
- **Prévenir** : dans l'app seulement (filtre « Mes tâches », échéances dépassées en rouge) ; aucun email.
- **Affichage** : fiche de la tâche et dialogue, liste des tâches (filtres, tris, pastilles), page Aujourd'hui
  (« Mes tâches dues »), page Projets (pastilles), page « Suivi de budget » du client (échéance des tickets).

## Décisions

1. **Trois colonnes sur `tasks`** (migration `0038_task_assignment.sql`), toutes nullables :
   - `assignee_id uuid references auth.users on delete set null` ;
   - `priority text check (priority in ('low', 'medium', 'high', 'urgent'))`, nulle = sans priorité ;
   - `due_on date`, texte `yyyy-MM-dd` côté client (`dayKey()` / `parseDay()`).

   Rien à « toucher » pour PowerSync : nulles partout. Le flux `workspace_core` (`SELECT * FROM tasks`) les emporte.
2. **Garde** (`tasks_guard`, remplace 0033) : les trois colonnes rejoignent la liste des colonnes libres d'un membre.
   La personne assignée doit être un humain du workspace (membre non retiré, `kind <> 'agent'`), pour tout le monde,
   managers compris (erreur `23514`, que le connecteur abandonne comme les autres refus).
3. **Ordre des priorités** : Urgente, Haute, Moyenne, Basse, puis sans priorité (comme Linear). « En retard » : tâche
   ouverte dont l'échéance est passée (jour de l'appareil) ; « Aujourd'hui » : échéance du jour.
4. **Claude** : `_create_task` (`services/agent_tasks.py`) pose `assignee_id` = le pilote de la session, passé
   explicitement par `process_session` ; une tâche existante reprise par Claude (clé, ticket, nom) garde sa personne.
5. **Page du client** : colonne « Échéance » des tickets, en rouge et marquée « en retard » si elle est dépassée pour
   un ticket ouvert. Jamais le nom de la personne assignée (règle du plan 24), ni la priorité.

## Lots

| Lot | Contenu | État |
|---|---|---|
| 1 | Base, sync, garde ; app : fiche, dialogue, liste des tâches, Projets, Aujourd'hui ; tâches de Claude au pilote | fait |
| 2 | Page « Suivi de budget » : échéance des tickets | fait |
| 3 | Documentation, guide, vidéo 6 | fait |

### Lot 1

- **Base** : migration 0038 (colonnes, index `(workspace_id, assignee_id)` des tâches ouvertes, garde).
- **Trois endroits à aligner** : migration, `data/powersync/schema.dart`, `data/drift/database.dart` (puis
  `make app-gen`).
- **Dépôt** : `createTask` et `updateTask` (`catalog_repository.dart`) prennent `assigneeId`, `priority`, `dueOn`.
- **App** (`features/tasks/`) :
  - `task_fields.dart` : `TaskPriority` (libellé, icône, ordre), échéance (`isLate`, `isDueToday`), pastilles
    `TaskBadges` (priorité, échéance, personne) réutilisées par la liste, Projets et Aujourd'hui ;
  - fiche : sous l'étape, trois sélecteurs (Assignée à, Priorité, Échéance), modifiables par tout membre ;
  - dialogue : les trois champs, à la création comme à la modification ;
  - liste : filtres « Mes tâches », « En retard » et priorité ; tri Récentes, Priorité ou Échéance ;
  - Projets : pastilles sous chaque tâche ;
  - Aujourd'hui (le jour même) : carte « Mes tâches dues », en retard puis du jour ; rien si la liste est vide.
- **Serveur** : `agent_tasks._create_task(…, pilot_id)`.
- **Libellés** ajoutés à la main dans `app_fr.arb` et `app_en.arb`.

### Lot 2

`client_budgets.py` : `due_on` dans `_TASKS`, `due` et `late` dans `ticket_lines`, colonne du gabarit (HTML et PDF).

### Lot 3

`docs/architecture/donnees.md` (colonnes, droits), guide `membre.html` (tâches et Aujourd'hui) et `manager.html`
(suivi du client), `CHANGELOG.md`, `CLAUDE.md` (ligne Tâches), plan 04 (lot S fait), vidéo 6 (scène « fiche de
tâche » : personne, priorité, échéance ; données dans `prepare-demo.sh`).

## Vérification

- `make services-test` : `ticket_lines` (échéance, retard), rendu sans nom de personne.
- `make test-integration` : un membre assigne, priorise et date la tâche d'un autre ; assigner un agent ou un
  non-membre est refusé ; une tâche créée par Claude revient à son pilote.
- `make app-test` : filtres et tris de la liste, pastilles (retard), carte « Mes tâches dues », dépôt.
- `make docs-check`, répétition puis tournage de la vidéo 6.

## Notes de réalisation

- Une sous-tâche n'apparaît seule dans la liste que pour « Mes tâches » ou « En retard », et seulement si sa tâche
  n'y est pas déjà : les étapes de Claude, assignées comme leur objectif au pilote, ne doublent pas la liste.
- La garde vérifie la personne assignée seulement quand elle change : une tâche dont la personne a quitté le
  workspace reste modifiable ; l'app ne l'affiche plus (ni pastille, ni nom) et propose de la réassigner.
- Vidéo 6, scène « fiche de tâche » : priorité Haute et échéance posées sur « Rappels par SMS » ; `prepare-demo.sh`
  donne une priorité, une échéance et Alex aux tâches du studio.

## Pistes

- Email à la personne assignée, récapitulatif du matin des échéances (refusés pour l'instant).
- Plusieurs personnes par tâche.
