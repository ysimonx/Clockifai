# Plan 27 — Étiquettes des tâches, filtre par personne

> Statut : **fait** (14 décembre 2026), validé par Yannick le 14 décembre. Ticket GitHub #1. Termine ce que les
> plans 23 (description, étape) et 25 (personne assignée, priorité, échéance) n'ont pas couvert.

## Contexte

Le ticket #1 demande quatre choses sur une tâche :
- une description ;
- une étape ;
- une personne responsable ;
- une étiquette libre, par exemple pour marquer les tickets qu'on accepte de confier à une IA.

Il est fait quand on peut créer une tâche avec sa description, la passer d'une étape à l'autre, et la retrouver par
responsable et par étiquette, y compris hors connexion.

Ce qui existe déjà :
- **Plan 23** : la description et l'étape.
- **Plan 25** : la personne assignée, avec le filtre « Mes tâches ».
- **Il manque** : les étiquettes, et un filtre sur une autre personne que soi.

Clockifai a déjà des étiquettes pour les entrées de temps :
- table `tags` : nom, couleur, archivage ;
- page « Étiquettes », gérée par les managers ;
- liaison `time_entry_tags`, supprimée physiquement.

Choix de Yannick (14 décembre 2026) :
- **Catalogue** : les tâches prennent les mêmes étiquettes que les entrées. Un seul catalogue par workspace : renommer
  ou recolorer une étiquette vaut partout.
- **Droits** : tout membre pose ou retire une étiquette sur une tâche. Il crée une nouvelle étiquette en la tapant
  dans le sélecteur de la tâche. Renommer, recolorer, archiver et supprimer restent aux managers.

## Décisions

1. **Liaison `task_tags`** (migration `0041_task_tags.sql`) : `workspace_id`, `task_id`, `tag_id`, `created_at`,
   `updated_at`, unique `(task_id, tag_id)`.
   - Supprimée physiquement, comme `time_entry_tags` : une liaison n'a pas d'historique à garder.
   - RLS : lecture par les membres. Écriture par tout membre, pour une tâche et une étiquette non supprimées du même
     workspace.
   - Synchronisée par le flux `workspace_core`, comme `tags` et `tasks`, donc disponible hors connexion.
2. **Création d'une étiquette par un membre** : nouvelle politique `tags_insert_members`, pour l'insertion seule
   d'une étiquette active.
   - La modification et la suppression restent à `tags_write` (managers).
   - Un membre qui réutiliserait l'identifiant d'une étiquette existante passerait par la mise à jour, donc serait
     refusé.
3. **Sélecteur d'étiquettes** (`showTagPicker`) : un paramètre `canCreate` permet de créer une étiquette depuis une
   tâche, pour tout membre. Celui des entrées garde sa règle actuelle : managers seulement.
4. **Affichage** :
   - fiche de la tâche : une puce « Étiquettes », qui ouvre le sélecteur, et les étiquettes en couleur ;
   - dialogue de tâche : les étiquettes à la création comme à la modification ;
   - liste des tâches et page Projets : les étiquettes dans les pastilles (`TaskBadges`) ;
   - une étiquette archivée reste affichée sur ses tâches, mais n'est plus proposée. Une étiquette supprimée
     n'apparaît plus.
5. **Filtres de la liste des tâches** :
   - « Personne » : Tout le monde, Mes tâches, Non assignées, puis chaque humain du workspace. Ce menu remplace la
     puce « Mes tâches ».
   - « Étiquette » : toutes, ou l'une des étiquettes posées sur au moins une tâche.
   - Avec un filtre de personne ou d'étiquette, une sous-tâche retenue pour elle-même apparaît seule si sa tâche
     n'est pas retenue. C'est déjà la règle de « Mes tâches » et « En retard ».

## Lots

| Lot | Contenu | État |
|---|---|---|
| 0 | Plan 27, index `plans/README.md` | fait |
| 1 | Base et sync : `task_tags`, `tags_insert_members`, flux `workspace_core`, schéma client | fait |
| 2 | App : fiche, dialogue, pastilles, filtres Personne et Étiquette, sélecteur ouvert aux membres, tests | fait |
| 3 | Documentation (données, guide, CHANGELOG) ; ticket #1 fermé | fait, sauf la fermeture du ticket et la vidéo 6 |

## Réalisation

- **Migration** `0041_task_tags.sql` : `task_tags`, avec une RLS qui contrôle que la tâche et le tag appartiennent au
  workspace de la liaison. La politique `tags_insert_members` est ajoutée. La table rejoint `workspace_core`.
- **Interface** : l'app garde le mot « tags » déjà en usage (« Ajouter des tags », « Tous les tags », « Créer le tag
  « … » »), et non « étiquettes ».
- **Code** :
  - `CatalogController` : `tagIdsOf`, `tagsOfTask` (sans les tags supprimés), `taskTagsInUse` ;
  - `CatalogRepository` : `setTaskTags` et `watchTaskTags` ;
  - pastilles : `TagLabel`, atténué si le tag est archivé ;
  - filtres de `taskList` : `tagId` et `unassigned`. Un tag compte comme une personne pour les sous-tâches ;
    « Non assignées » ne garde que le premier niveau.
- **Tests** :
  - app, `task_sheet_test.dart` : filtres, `setTaskTags`, fiche (un membre crée un tag puis le retire), liste ;
  - intégration, `test_task_sheet.py` : création par un membre, renommage réservé aux managers, liaison, intrus,
    doublon, tag d'un autre workspace.
- **Reste** :
  - la vidéo 6 montre la fiche sans la puce des tags : à retourner avec la prochaine version ;
  - fermer le ticket #1 sur GitHub.

## Pistes

- Lire les tickets depuis une IA (ticket #2) : la liste des tickets ouverts, filtrable par personne et par
  étiquette, s'appuiera sur `task_tags`.
