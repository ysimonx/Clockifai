# Plan 24 — Suivi de budget pour les clients

> Statut : **fait** (8 décembre 2026), validé par Yannick le 8 décembre.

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
  - tickets : tâches de ces projets avec une estimation ou un ticket client, ouvertes ou terminées pendant la
    période ; clé, nom, estimation, consommé (sous-tâches comprises) ;
  - détail des entrées de la période, en option (`report_rows.billed_rows`).
- Rendu : même HTML pour la page et le PDF, `noindex`, langue et fuseau du créateur. Route publique existante, envoi
  planifié existant.
- App : Projets et clients › Clients, menu d'un client, « Suivi de budget » ; le type dans « Rapports partagés ».
- **Fait** (`0037_budget_reports.admin.sql`, `services/client_budgets.py`) :
  - la page ne montre jamais le nom des personnes, le temps non facturable, les notes des recharges ni les projets
    archivés ou d'un autre client ;
  - un ticket terminé paraît si sa dernière modification (`updated_at`) tombe dans la période : les tâches n'ont pas
    de date de fin ;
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

## Pistes

- Report des heures non consommées d'un forfait sur le mois suivant.
- Alertes au client lui-même (refusé pour l'instant).
- Budget porté par le client plutôt que par un projet.
