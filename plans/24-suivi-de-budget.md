# Plan 24 — Suivi de budget pour les clients

> Statut : **fait** (20 décembre 2026), validé par Yannick le 8 décembre ; complété le 14 décembre pour les clients
> facturés au temps passé, retouché le 15 décembre (période choisie, tickets terminés, entrées récentes d'abord) ;
> temps offert en option le 20 décembre.

## Besoin

Les clients de Yannick veulent suivre leur budget sans compte Clockifai. Le plan 18 a déjà livré :
- un budget par projet, en heures (`projects.budget_hours`) et en montant (`budget_amount_cents`), compté depuis le
  début du projet ;
- l'estimation d'une tâche (`tasks.estimate_seconds`) ;
- les jauges et la liste « À surveiller » des managers (`features/projects/budget_watch.dart`), et les alertes par
  email aux managers à 80 et 100 % (`services/budget_alerts.py`) ;
- les rapports enregistrés, avec leur lien public (page HTML et PDF) et leur envoi planifié par email
  (`clockifai_private.saved_reports`).

## Choix de Yannick (8 décembre 2026)

- **Quatre formes de budget** : enveloppe d'un projet, forfait mensuel, carnet d'heures prépayé, estimation d'un
  ticket.
- **Accès du client** : un lien secret par client (page web et PDF, envoi planifié possible), sans compte.
- **Contenu de la page** : heures et montants, détail par ticket, descriptions des entrées en option ; un seul total,
  sans séparer le temps de Claude.
- **Alertes** : aux managers seulement ; le client n'est pas prévenu.

## Décisions

1. **Le budget reste porté par le projet.** La page d'un client regroupe ses projets budgétés. Un forfait ou un
   carnet qui couvre plusieurs sujets va dans un projet dédié (« Maintenance Fidwork »), un ticket par sujet.
2. **Mode du budget** : `projects.budget_period`.
   - `total` (par défaut) : l'enveloppe, pour toute la durée du projet ;
   - `month` : forfait mensuel ; les champs heures et montant valent pour chaque mois civil. Ce qui reste n'est pas
     reporté (piste ci-dessous). Le mois est celui de l'appareil dans l'app, du fuseau du créateur sur la page du
     client, du propriétaire du workspace pour les alertes ;
   - `prepaid` : carnet d'heures. Le budget est la somme des recharges ; le solde peut passer sous zéro
     (dépassement, en rouge). Le champ heures du projet ne sert pas.
3. **Recharges du carnet** : table métier `public.budget_credits` (projet, date, heures en secondes, prix payé
   facultatif, note), managers seulement (RLS), synchronisée par le flux `team_data`.
4. **Consommé = temps facturable retenu** : les entrées facturables seulement, durées selon la règle du workspace
   (arrondi au plus proche, ou minimum par séance et par client, plan 22), montant au taux de l'entrée (sinon du
   projet, sinon du membre). Partout : jauges, « À surveiller », alertes, page du client. C'est la durée des
   rapports avec arrondi ; la facture retire en plus le temps où deux sessions d'un même agent mènent le même ticket
   (plan 19, lot 4), un cas rare que les budgets ignorent. Avant ce plan, les jauges comptaient toutes les heures
   brutes.
5. **Page du client** : un rapport enregistré d'un nouveau type, `saved_reports.kind = 'budget'`, avec
   `filters.client_id` : jeton, révocation, PDF, envoi planifié et droits des managers réutilisés. `detailed` montre
   les descriptions des entrées, `show_amounts` les montants ; la période ne sert qu'au détail des entrées.

## Lots

| Lot | Contenu | État |
|---|---|---|
| 0 | Ce plan, index | fait |
| 1 | Modes de budget, recharges du carnet, consommé retenu : app, jauges, « À surveiller », alertes | fait |
| 2 | Page « Suivi de budget » d'un client : lien secret, HTML et PDF, envoi planifié | fait |
| 3 | Documentation, guide et vidéo | fait |
| 4 | Client facturé au temps passé (aucun projet budgété) : « Suivi du temps passé », temps et montant mois par mois | fait (14 décembre) |
| 5 | Temps offert : le temps non facturable du client, à part et sans montant, en option pour chaque suivi | fait (20 décembre) |

## Lot 1 — Modes de budget et carnet d'heures

- **Base** : `0035_budget_modes.sql` (`projects.budget_period`, table `budget_credits`, garde, RLS des managers) ;
  `0036_budget_alerts_period.admin.sql` (le mois entre dans la clé de `clockifai_private.budget_alerts`, métrique
  `prepaid`).
- **App** :
  - fenêtre du projet : mode du budget (Enveloppe, Forfait mensuel, Carnet d'heures), heures et montant ; pour un
    carnet, les recharges (ajouter, supprimer) ;
  - jauges et « À surveiller » : mois en cours pour un forfait, solde pour un carnet, temps retenu partout
    (`budgetUsage`, `budget_watch.dart`).
- **Serveur** : `services/budgets.py` (calculs purs, partagés avec la page du client) ; `budget_alerts.py` les
  applique.
- **Fait** : la fenêtre du projet écrit les recharges à l'enregistrement (Annuler n'en laisse aucune). Une tâche
  compare aussi son temps facturable retenu à son estimation : une estimation sur un projet non facturable reste à
  zéro. Un membre ne voit pas les recharges (flux `team_data`) : pas de jauge de carnet chez lui.

## Lot 2 — Page « Suivi de budget » d'un client

- Migration : `saved_reports.kind` (`report` ou `budget`), un rapport de budget exige `filters.client_id`.
- `services/client_budgets.py` :
  - par projet budgété du client : mode, budget, consommé, restant, jauge ; forfait : le mois en cours et les 6
    précédents ; carnet : recharges, consommé, solde ;
  - tickets : tâches de ces projets avec une estimation ou un ticket client, ouvertes, ou terminées avec du temps
    facturé dans la période ; clé, nom, estimation, temps de la période et consommé au total (sous-tâches
    comprises ; le pourcentage compare le total à l'estimation) ;
  - détail des entrées de la période, en option (`report_rows.billed_rows`), les plus récentes d'abord ; une
    séance de moins d'une minute affiche « < 1 min » (`shared_reports._hm`), pas 0:00.
- Rendu : même HTML pour la page et le PDF, `noindex`, langue et fuseau du créateur. Route publique existante, envoi
  planifié existant.
- App : Projets et clients › Clients, menu d'un client, « Suivi de budget » ; le type dans « Rapports partagés ».
- **Fait** (`0037_budget_reports.admin.sql`, `services/client_budgets.py`) :
  - la page ne montre jamais le nom des personnes, le temps non facturable, les notes des recharges ni les projets
    archivés ou d'un autre client ;
  - un ticket terminé paraît s'il a du temps facturé dans la période (lui ou ses sous-tâches) : les tâches n'ont pas
    de date de fin, et `updated_at`, d'abord retenu, bouge sans elle (migration qui touche les lignes, clôture de
    nuit des tâches de Claude) ; corrigé le 15 décembre, quand les tickets de novembre de Gotrust sont apparus dans
    le suivi de décembre ;
  - un suivi ne garde que `filters.client_id` ; `rounding` est ignoré, la règle de durée s'applique toujours ; le
    type est fixé à la création.

## Lot 3 — Documentation

Données, API (et une séquence), guide manager et propriétaire, CHANGELOG, CLAUDE.md, vidéo 6 (studio d'Alex : un
forfait et un carnet, puis la page du client).

- **Fait** : `docs/architecture/donnees.md`, `openapi.yaml` et `sequences/suivi-de-budget.md`, guide manager
  (« Budgets », « Suivi de budget d'un client ») et membre (chapitres de la vidéo 6), CHANGELOG, CLAUDE.md. Vidéo 6 :
  scènes « budgets » (forfait mensuel de l'appli, carnet de la boulangerie préparé par `prepare-demo.sh`) et « suivi
  client » (partage, puis la page publique). Rien à changer côté propriétaire : les budgets sont l'affaire des
  managers.
- **Vidéos 0, 1, 3 et 4** retournées en 0.2.17 : nouvel en-tête de la semaine, et fenêtre de projet avec la forme
  du budget (légendes de la scène « projets » de la vidéo 4).

## Lot 4 — Client facturé au temps passé (14 décembre 2026)

Demande de Yannick : Gotrust est facturé au temps passé, sans budget, et son interlocuteur doit pouvoir suivre le
temps consommé. La page commençait par « Budgets : Aucun projet budgété pour ce client ».

- **Quand** : aucun projet actif du client n'a de budget (ni carnet, ni heures ou montant d'enveloppe ou de forfait),
  la même règle que `budget_lines`, reprise par `hasBudget` dans l'app.
- **Page** : « Temps passé par mois » remplace le bloc des budgets : les mois de la période choisie, jamais au-delà
  du mois en cours (`month_lines`), temps facturé et montant, sans les mois vides d'avant la première entrée ; caché
  pour un seul mois (« Sur la période » le donne). D'abord le mois en cours et les 6 précédents quelle que soit la
  période : Yannick, qui avait choisi « Ce mois-ci », y voyait les mois passés (15 décembre). Sous-titre et pied
  « Suivi du temps passé ». La colonne Estimation des tickets n'apparaît que si un ticket est estimé (vaut aussi
  pour les clients budgétés).
- **Email planifié** : « Voici le suivi du temps passé… », avec les deux derniers mois de la période.
- **App** : le suivi proposé s'appelle « Suivi du temps passé · Client » (dialogue et nom par défaut).
- **Tests** : `test_client_budgets.py` (mois, rendu, email), intégration (page publique d'un client sans budget),
  `saved_reports_test.dart` (`hasBudget`).

## Lot 5 — Temps offert (20 décembre 2026)

Demande de Yannick : après avoir passé en non facturable des entrées de Gotrust, il regrettait qu'elles disparaissent
de la page du client, au lieu d'y paraître sans montant. Le plan avait écarté le temps non facturable de la page :
il peut être du travail interne. Choix de Yannick : une option par suivi, décochée par défaut, et le mot « offert ».

- **Base** : `0042_report_offered_time.admin.sql`, `saved_reports.show_offered` (faux par défaut ; forcé à faux pour
  un rapport, qui a déjà son filtre Facturable).
- **Page** : carte « Temps offert » à côté du temps facturé (si la période en a) ; avec le détail, les entrées non
  facturables parmi les autres, durée réelle (la règle de durée ne vaut que pour le temps facturable), « offert » à
  la place du montant ; une phrase en pied de page. Les totaux facturés, les mois, les budgets et les tickets ne
  comptent toujours que le temps facturable.
- **App** : case « Montrer le temps offert » dans « Partager le suivi », et « Montrer / Cacher le temps offert »
  dans le menu ⋯ d'un suivi existant (même lien).
- **Tests** : `test_client_budgets.py` (rendu avec et sans l'option, sans montants), intégration (option par défaut,
  à la création, retirée par `PUT`), `saved_reports_test.dart`.

## Pistes

- Report des heures non consommées d'un forfait sur le mois suivant.
- Alertes au client lui-même (refusé pour l'instant).
- Budget porté par le client plutôt que par un projet.
