# Notes de version

Les évolutions visibles de Clockifai, pour les utilisateurs et les administrateurs d'une installation.
Format inspiré de [Keep a Changelog](https://keepachangelog.com/fr/1.1.0/).

La section « Non publié » est complétée au fil des modifications. À chaque envoi en production ou sur les stores,
elle devient une version datée (numéro de `app/pubspec.yaml`), et son texte sert aux notes de TestFlight et de
Google Play. La 0.2.0 est la première version figée : elle reprend tout ce qui est arrivé depuis le début, avec
la date d'arrivée de chaque évolution.

## [Non publié]

## [0.2.20] — 2026-12-20

### Ajouté

- **Tâches fermées depuis une date** : la lecture des tâches par un outil (`GET /api/tasks?closed_since=…`) rend
  aussi les tâches terminées ou supprimées depuis une date, avec le moment et l'issue de leur fermeture : un outil
  qui garde l'historique voit une tâche se fermer au lieu de la voir seulement disparaître. Les tâches déjà
  terminées sont datées par la fin de leur dernière entrée de temps (20 décembre 2026, ticket #6).
- **Jeton en lecture des tâches seulement** : Paramètres › Intégrations › « Lecture des tâches par un outil » crée
  un jeton pour un outil externe (tableau de bord, autre IA…), qui lit les tâches de l'entreprise et rien d'autre ;
  il est affiché une seule fois, la liste montre sa dernière utilisation, la corbeille le révoque. La fenêtre
  Claude Code ne liste plus que les postes (20 décembre 2026, ticket #4).
- **Adresse de chaque tâche** : la lecture des tâches par une IA (et le serveur MCP du plugin) donne pour chaque
  tâche l'adresse de sa fiche dans l'application web. Ouverte sans session, cette adresse demande la connexion puis
  ouvre la fiche, au lieu de retomber sur « Aujourd'hui » ; juste après la connexion, la fiche attend la tâche au lieu
  d'afficher « Tâche introuvable » (20 décembre 2026, ticket #5).
- **Temps offert sur le suivi d'un client** : avec « Montrer le temps offert » (dans « Partager le suivi », ou le
  menu ⋯ d'un suivi déjà partagé), la page du client montre son temps non facturable de la période à part, en
  « Temps offert », et ses entrées dans le détail avec « offert » à la place du montant. Décoché par défaut
  (20 décembre 2026).
- **Suivi du temps passé pour un client sans budget** : pour un client facturé au temps passé, le lien de
  suivi (Clients › ⋯ › Suivi de budget) s'appelle « Suivi du temps passé » et montre, à la place des budgets, le
  temps facturé et son montant pour chaque mois de la période choisie (sur un seul mois, « Sur la période » suffit),
  puis ses tickets ; l'envoi par email en donne les deux derniers mois. La colonne Estimation des tickets
  n'apparaît plus si aucun ticket n'est estimé (14 et 15 décembre 2026).
- **Réunions et appels enregistrés dans « Aujourd'hui »** : vos enregistrements Plaud, envoyés par le script de
  synchronisation de votre Mac, deviennent des propositions à leurs heures réelles (dès une minute, même le soir, à
  midi ou pendant une session de Claude), avec le titre en description et le projet de leur dossier. « Ranger le
  dossier… » choisit ce projet une fois pour toutes, aussi dans Paramètres › Dossiers des enregistrements ; sans
  projet rangé, rien n'est deviné. Une fois confirmé, un enregistrement n'est plus proposé, et son entrée porte la
  mention « D'un enregistrement » (14 décembre 2026).
- **Claude lit vos tâches** : dans Claude Code, demandez « quelles tâches sont ouvertes ? » ou « lis CLK-42 ». Claude
  voit les tâches ouvertes du projet du dépôt (filtrables par personne, tag ou étape), puis le contenu d'une tâche :
  description, tâche parente, sous-tâches. Lecture seule, rien de plus que ce que vous voyez dans l'app ; le texte
  d'une tâche lui est remis comme une donnée, pas comme une consigne. Mettre à jour le plugin
  (`claude plugin update clockifai@clockifai`) (14 décembre 2026).

### Modifié

- **Facturable ou Non facturable, écrit en toutes lettres** : dans la fenêtre d'une entrée, celle des entrées
  regroupées et le pointage d'équipe, le bouton affiche « Facturable » ($, fond plein) ou « Non facturable » ($ barré,
  fond vide), au lieu d'une coche devant un « Facturable » qui ne changeait pas (14 décembre 2026).
- **Suivi d'un client : entrées les plus récentes en premier** : le détail des entrées de la page de suivi (et de
  son PDF) commence par la dernière entrée (15 décembre 2026).
- **Séances de quelques secondes** : sur les pages publiques (suivi d'un client, rapport partagé) et leurs PDF,
  une séance de moins d'une minute affiche « < 1 min » au lieu de 0:00 (15 décembre 2026).
- **Suivi d'un client : temps des tickets sur la période** : chaque ticket montre le temps passé sur la période
  choisie à côté de son total (« Sur la période », « Au total ») (15 décembre 2026).

### Corrigé

- **Suivi d'un client : tickets terminés de la période** : un ticket terminé n'y paraît plus que s'il a du temps
  facturé sur la période choisie. Des tickets terminés des mois précédents s'affichaient, parce que leur date de
  modification avait bougé sans qu'on y touche (15 décembre 2026).

## [0.2.19] — 2026-12-14

### Ajouté

- **Tags des tâches** : sur la fiche d'une tâche et dans sa fenêtre, chacun pose les tags de l'entreprise (les mêmes
  que pour les entrées de temps) ou en crée un en le tapant, par exemple pour marquer les tickets qu'on accepte de
  confier à une IA. La liste des tâches et la page Projets les montrent en couleur ; renommer, recolorer ou archiver
  un tag reste aux managers (14 décembre 2026).
- **Liste des tâches, filtres Personne et Tag** : « Personne » (Toutes les personnes, Mes tâches, Non assignées, ou
  un membre) remplace « Mes tâches » ; « Tag » ne garde que les tâches qui portent ce tag (14 décembre 2026).

## [0.2.18] — 2026-12-09

### Ajouté

- **Tâches : personne assignée, priorité, échéance** : sur la fiche d'une tâche, sous son étape, et dans sa fenêtre,
  chacun choisit qui s'en occupe (un membre de l'entreprise), sa priorité (Urgente, Haute, Moyenne, Basse) et son
  échéance, sur n'importe quelle tâche. La liste des tâches les affiche en pastilles (l'échéance en rouge une fois
  dépassée), les filtre (Mes tâches, En retard, priorité) et les trie (par priorité, par échéance) ; la page Projets
  les reprend sous chaque tâche. « Aujourd'hui » liste « Mes tâches dues », en retard ou pour le jour même. Une tâche
  créée par Claude est assignée à la personne qui le pilote. Le suivi de budget partagé au client montre l'échéance
  de ses tickets, jamais la personne (9 décembre 2026).

## [0.2.17] — 2026-12-08

### Ajouté

- **Forfait mensuel et carnet d'heures** : dans la fenêtre d'un projet, Budget choisit sa forme. Enveloppe du
  projet (comme avant), Forfait mensuel (heures et montant pour chaque mois, sans report) ou Carnet d'heures, dont
  le budget est la somme des recharges ajoutées par un manager (date, heures achetées, prix payé). La jauge d'un
  forfait suit le mois en cours ; celle d'un carnet affiche le solde, puis le dépassement. « À surveiller » et les
  emails aux managers suivent ces budgets ; un nouveau mois ou une recharge réarme l'alerte (8 décembre 2026).
- **Suivi de budget pour les clients** : dans Projets et clients › Clients, le menu d'un client propose « Suivi de
  budget ». Le lien partagé s'ouvre sans compte : budgets de ses projets (enveloppe, forfait du mois et des six
  précédents, carnet d'heures et son solde), ses tickets avec estimation et temps consommé, le temps facturé de la
  période et, en option, le détail des entrées. PDF et envoi par email chaque semaine ou chaque mois, comme les
  rapports partagés (8 décembre 2026).

### Modifié

- **Budgets et estimations en temps facturable** : jauges, « À surveiller » et alertes ne comptent plus que le temps
  facturable, arrondi selon la règle du workspace, comme sur les factures. Le « Suivi » d'un projet reste tout le
  temps passé (8 décembre 2026).

## [0.2.16] — 2026-12-08

### Modifié

- **Semaine : même en-tête pour les trois vues** : le choix Grille, Calendrier, Liste est toujours juste sous le
  titre « Semaine », à gauche, et les trois vues ont la même largeur : rien ne bouge quand on passe de l'une à
  l'autre. Dans la Liste, ce choix n'est plus à droite du titre (8 décembre 2026).

## [0.2.15] — 2026-12-08

### Ajouté

- **Clé de tâche « CLK-42 »** : chaque tâche reçoit un numéro, affiché devant son nom dans Projets, à citer dans un
  message de commit. Le préfixe se règle dans Paramètres › Réglages du workspace › Préfixe des tâches (7 décembre
  2026).
- **Fiche de tâche et onglet Tâches** : Projets et clients › Tâches liste les tâches ouvertes de tous les projets,
  à chercher par clé ou par nom, et en crée de nouvelles. Une tâche s'ouvre sur sa fiche : temps des humains et de
  Claude, sous-tâches, nom de branche à copier, commits des sessions de Claude Code avec leur lien GitHub ou GitLab,
  entrées récentes (7 décembre 2026).
- **Description et étape des tâches** : chaque tâche a une description en Markdown et une étape, À faire, En cours
  ou Terminée, que tout membre change sur la fiche (terminer reste aux managers). Claude passe « En cours » les
  tâches où il travaille ; la liste des tâches filtre par étape (8 décembre 2026).
- **Plans de Claude** : quand un administrateur l'active (Paramètres › Réglages du workspace › Plans de Claude,
  désactivé par défaut), Claude Code joint à la tâche le plan que vous validez ; il s'affiche sur la fiche de la
  tâche pour vous, vos chefs d'équipe et les managers, et se supprime d'un geste. Désactivé, aucun plan ne quitte
  les ordinateurs. Mettez à jour le plugin (`claude plugin update clockifai@clockifai`) (8 décembre 2026).
- **Reprendre une tâche par sa clé** : dites à Claude « reprends CLK-42 », ou travaillez sur une branche
  « clk-42-… » : le temps de la session va dans cette tâche, et le sujet de Claude en devient une sous-tâche
  (8 décembre 2026).

## [0.2.14] — 2026-12-07

### Ajouté

- **Rapports : filtres « Sans projet » et « Sans client »** : les listes Client et Projet des rapports proposent
  aussi le temps rangé sous aucun projet ou aucun client, à l'écran, dans les exports et les rapports enregistrés
  (7 décembre 2026).

### Modifié

- **Installation plus légère (administrateurs)** : `make deploy` compile l'application web sur le poste qui déploie
  (Flutter par fvm, comme pour les applications natives) et l'envoie sur le serveur, qui ne compile plus rien :
  déploiements plus rapides, plus de pic de mémoire ni d'image Docker de plusieurs Go. Kong, la passerelle de
  Supabase, est limité à 2 processus (un par cœur auparavant), soit environ 800 Mo de mémoire en moins sur un
  serveur à 8 cœurs (7 décembre 2026).

## [0.2.13] — 2026-12-07

### Ajouté

- **Minimum facturé par séance de travail** : Paramètres › Arrondi des durées propose un mode « Minimum par
  séance ». Chaque séance de travail pour un client compte au moins N minutes, puis son temps réel : à 10 min,
  2 minutes en font 10 et 12 minutes restent 12. Une pause de plus de N minutes ouvre une nouvelle séance, et deux
  clients servis en même temps comptent chacun. La règle choisie est écrite en clair dans les réglages, les
  rapports, « À facturer », la nouvelle facture, les exports et les rapports partagés (7 décembre 2026).

### Modifié

- **Exports et arrondi** : les exports CSV, Excel et PDF suivent l'option d'arrondi du rapport, au lieu des durées
  réelles, et le PDF comme le fichier Excel énoncent la règle appliquée (7 décembre 2026).

- **Rapport détaillé en PDF** : les durées s'affichent en heures et minutes (4:35), comme à l'écran, et non plus en
  heures décimales (4.59, c'est-à-dire 4 h 35, qu'on lisait comme 5 heures moins une minute). Excel et CSV gardent
  les heures décimales, pour les calculs (7 décembre 2026).

- **Chaque client est facturé pour lui-même**, et c'est désormais écrit : le PDF du rapport détaillé, les rapports
  partagés et le guide rappellent que le temps passé en même temps pour plusieurs clients compte en entier pour
  chacun (7 décembre 2026).

## [0.2.12] — 2026-11-05

### Modifié

- **Connecter Claude Code devient simple** : plus de jeton à copier. Dans VSCode, un bouton lance l'installation du
  plugin, sans terminal ; ailleurs, une seule commande suffit. La première conversation donne ensuite un lien :
  on l'ouvre, on touche « Connecter », et l'écran Claude Code confirme le poste dès son premier événement. Le temps
  de Claude compte depuis le début de la session. « Reconnecter » disparaît : un poste révoqué redonne un lien, et un
  ordinateur réinstallé remplace son ancien poste. Après mise à jour du plugin
  (`claude plugin update clockifai@clockifai`), un poste déjà connecté peut avoir à cliquer une fois sur ce lien
  (5 novembre 2026).

## [0.2.11] — 2026-11-04

### Modifié

- **Factures et sessions de Claude en parallèle** : deux sessions d'un même agent sur un même ticket ou une même
  tâche ne sont plus facturées deux fois. Deux tickets ou deux tâches menés en parallèle continuent de s'additionner,
  et le temps sans tâche compte pour chaque session. « À facturer » donne le même total ; les rapports et les exports
  gardent le temps cumulé (4 novembre 2026).

## [0.2.10] — 2026-11-04

### Modifié

- **Nouvelle icône** sur le web, l'iPhone, le Mac et Android, à la place de celle de Flutter : un chronomètre dont
  le temps écoulé est en bleu, avec une étincelle pour l'IA. Sur Android 13 et plus, elle suit le thème du
  téléphone. On la retrouve dans le menu latéral et sur la page de connexion ; « Clockifai Dev » porte un badge
  DEV pour ne plus la confondre avec l'app de production (2 novembre 2026).

- **Se déconnecter** aussi depuis le menu du workspace, en haut du menu latéral, et depuis la palette ⌘K, en plus
  de Paramètres (2 novembre 2026).

- **Aujourd'hui, avec Claude** : son temps compte déjà pour la journée. Clockifai ne propose plus de le recopier
  sur votre ligne : les créneaux à remplir et les propositions ne portent que sur ce que ni vous ni Claude n'avez
  couvert, et le bilan comme les anneaux des sept derniers jours en tiennent compte. La frise montre une ligne par
  projet pour Claude, ce qui fait voir les projets menés en parallèle (4 novembre 2026).

- **Rapports** : deux nouvelles périodes, Aujourd'hui et Hier, aussi pour les rapports partagés (4 novembre 2026).

### Corrigé

- **Version web** : les gestionnaires de mots de passe (Bitwarden, 1Password, celui du navigateur) remplissent la
  page de connexion, dont l'email et le mot de passe sont devenus de vrais champs du navigateur (2 novembre 2026).

## [0.2.9] — 2026-11-01

### Ajouté

- **Tâches de Claude terminées toutes seules** : une tâche ou une sous-tâche créée par Claude, sans temps depuis
  7 jours, passe en terminée ; elle se rouvre dès que Claude reprend le même objectif, la même étape ou le même
  ticket, sans doublon (31 octobre 2026).

### Modifié

- **Projets et clients** : les tâches terminées ne s'affichent plus au milieu des autres ; la ligne « Terminées »,
  en bas de chaque projet, les déplie. Rouvrir une sous-tâche rouvre aussi sa tâche, et retaper le nom d'une tâche
  terminée dans le sélecteur la rouvre au lieu d'en créer une seconde (managers) (31 octobre 2026).

### Corrigé

- **Synchronisation bloquée après une mise en veille** : l'application se reconnecte d'elle-même quand elle ne
  reçoit plus rien, au lieu de montrer des données figées (une session de Claude « en cours » depuis 3 h, fermée
  depuis longtemps). Si la synchronisation reste en retard, le pied du menu l'indique en orange : « Dernière
  synchro il y a 2 h » (1er novembre 2026).

## [0.2.8] — 2026-10-31

### Ajouté

- **Paramètres › Aide** : la version de l'application et celle du serveur, pour vérifier qu'une mise à jour est
  passée ou qu'une application est à jour (28 octobre 2026).

### Modifié

- **Semaine › Liste** : le sélecteur de personne y est aussi, comme dans la grille et le calendrier (votre agent
  Claude, les personnes que vous encadrez) ; la personne choisie reste affichée d'une vue à l'autre
  (31 octobre 2026).

## [0.2.7] — 2026-10-28

### Ajouté

- **Tickets des clients** : une tâche peut porter l'adresse d'un ticket Jira, Linear ou GitHub (« Ticket du client »)
  et prend le nom « ENG-123 · Titre » ; coller l'adresse ou la clé dans le sélecteur de projet retrouve sa tâche, ou
  propose de la créer, et « Ouvrir le ticket » l'ouvre depuis la tâche ou l'entrée (27 octobre 2026).
- **Claude Code et les tickets** : le ticket donné dans le premier message (ou dont la branche porte la clé) devient la
  tâche de la session, et chaque sujet de Claude une sous-tâche ; un projet « Facturé par ticket » fait demander le
  ticket par Claude au début de chaque session. Mettez à jour le plugin (`claude plugin update clockifai@clockifai`)
  (27 octobre 2026).
- **Facturer par ticket** : la facture détaillée par tâche a une ligne par ticket, avec son adresse (cliquable dans le
  PDF) ; colonne « Ticket » dans les exports CSV, Excel et PDF ; le rapport partagé et les rapports groupés par tâche
  renvoient au ticket (27 octobre 2026).
- **Claude Code** : une pastille au robot, en haut de chaque page à côté du chronomètre, montre la session de Claude
  en cours (sujet et durée) ; un clic liste les sessions (27 octobre 2026).

### Modifié

- **Factures** : détaillée par tâche, une facture compte les sous-tâches dans la ligne de leur tâche (elles avaient
  chacune leur ligne) (27 octobre 2026).
- **Claude Code** : une entrée de Claude est décrite par le sujet qu'il a nommé (« Version 0.2.6 des applications »)
  plutôt que par ses commits ou par « dépôt (branche) » (27 octobre 2026).

### Corrigé

- **Exports** : un export qui contenait du temps de Claude avec son usage IA échouait (erreur serveur) ; il aboutit
  (27 octobre 2026).

## [0.2.6] — 2026-10-27

### Ajouté

- **Rapports › Présence** : arrivée, départ, pauses et temps travaillé de chaque personne, jour par jour, face à sa
  capacité journalière (hors week-ends, jours fériés et absences) : heures sup ou heures manquantes sur la période.
  Question « Heures sup du mois » et export « Présence (CSV) », même hors ligne (27 octobre 2026).
- **Équipe › Taux et capacité** : la capacité par jour ouvré de chaque personne se règle (administrateurs) ; elle
  sert à la Présence et au Planning (27 octobre 2026).
- **Budgets et alertes** : budget en montant pour un projet et estimation pour une tâche (sous-tâches comprises),
  avec leurs jauges ; « À surveiller » en tête des Projets pour les managers (80 % et plus), et un email aux
  managers au passage de 80 % puis de 100 % (27 octobre 2026).
- **Rapports partagés** : un manager partage le rapport affiché par un lien public en lecture seule, sans compte
  (client, comptable) : totaux par projet et tâche, montants et détail des entrées au choix, PDF. La période se
  recalcule à chaque ouverture ; le lien se change, se ferme ou se supprime. Envoi par email chaque semaine ou
  chaque mois, à des adresses au choix, avec le PDF en pièce jointe (si l'installation envoie des emails)
  (27 octobre 2026).

### Modifié

- **Factures** : chaque durée suit l'arrondi du workspace (Paramètres › Arrondi des durées), comme le bloc
  « À facturer » des rapports ; le montant de la facture créée est celui annoncé (27 octobre 2026).
- **Taux des entrées** : posé par le serveur (celui du projet, sinon de la personne) ; seul un manager peut le
  changer (27 octobre 2026).

### Corrigé

- **Exports Excel et PDF** : heures dans le fuseau de votre profil (elles étaient décalées d'une ou deux heures), et
  une entrée commencée après minuit compte pour le bon jour ; un membre exporte aussi le temps de son agent Claude
  (27 octobre 2026).
- **Chronomètre** : démarrer un chronomètre arrête l'ancien même quand celui-ci est verrouillé par une approbation
  (le nouveau était perdu) (27 octobre 2026).
- **Droits** : une demande d'absence ne peut plus s'appuyer sur la politique d'un autre espace ; seul un
  propriétaire nomme un propriétaire ; une relance ne peut plus être effacée par la personne relancée ; factures et
  tags restent dans leur espace (27 octobre 2026).
- **Aujourd'hui, saisie express et récapitulatif** : les règles de l'espace s'appliquent (projet ou description
  obligatoire, période verrouillée ou approuvée), un double clic ne crée plus d'entrée en double, une saisie faite en
  regardant un autre jour ne se pose plus sur les entrées du jour, et une entrée verrouillée ne se déplace plus
  (27 octobre 2026).
- **Chronomètres** : le panneau des chronomètres en cours suit les arrêts ; arrêter deux fois ne rallonge plus une
  entrée (27 octobre 2026).
- **Semaines** : la navigation et les totaux ne se décalent plus au changement d'heure (semaine commençant le
  dimanche, Planning, Calendrier, Rapports) (27 octobre 2026).
- **Entrées** : le menu ⋮ ne propose plus de modifier ou supprimer une entrée verrouillée ; l'assistant n'applique
  ses propositions qu'aux entrées que vous pouvez modifier (27 octobre 2026).
- **Projets** : supprimer une tâche se rattrape avec Annuler (27 octobre 2026).
- **Chef d'équipe** : le Planning montre les affectations et les absences de son équipe ; « Qui n'a pas soumis » et
  le Planning ignorent les personnes désactivées (27 octobre 2026).
- **Claude Code** : une session ne peut plus être modifiée par un autre membre ; « Une tâche par session » avec des
  étapes ne bloque plus le chronomètre de Claude ; une sous-tâche renommée à la main reste celle de l'entrée ; le
  plugin résiste à un poste dont la langue n'est pas en UTF-8 (`claude plugin update clockifai@clockifai`)
  (27 octobre 2026).
- **Agents Claude** : désactiver ou retirer un agent arrête son entrée en cours à sa dernière activité (elle restait
  ouverte) (27 octobre 2026).
- **Agenda** : la lecture d'un agenda ne peut plus être détournée vers le réseau interne par un nom de domaine qui
  changerait d'adresse (27 octobre 2026).

## [0.2.5] — 2026-10-27

### Ajouté

- **Sous-tâches** : Projet › Tâche › Sous-tâche (« Unité 4 » › « Montage »). La flèche ↳ en ajoute une, dans la
  page des projets et le sélecteur de projet ; la saisie montre les sous-tâches en pastilles sous la tâche choisie.
  Rapports : « Grouper par tâche » cumule les sous-tâches, qu'un clic déplie ; exports CSV, Excel et PDF : colonne
  « Sous-tâche » (27 octobre 2026).
- **Claude Code** : la tâche porte l'objectif (le titre du plan en cours, par exemple), stable d'une session à
  l'autre, et chaque étape devient une sous-tâche ; les rapports ne s'encombrent plus d'une tâche par étape. Mettez à
  jour le plugin sur chaque poste (`claude plugin update clockifai@clockifai`) (27 octobre 2026).

### Corrigé

- iPhone : texte d'autorisation des photos demandé par Apple (enregistrement des exports) ; Clockifai ne lit pas
  vos photos (27 octobre 2026).
- Lecteurs d'écran : un seul libellé pour le bouton d'arrêt du chronomètre et l'état de la synchronisation ; heures
  de la frise d'« Aujourd'hui » mieux espacées (27 octobre 2026).

## [0.2.4] — 2026-10-27

### Modifié

- **Nouvelle allure**, celle des maquettes : police Geist (Geist Mono pour les heures et les durées), boutons
  d'action en noir, fond gris clair et cartes blanches, en clair comme en sombre (27 octobre 2026).
- **Menu simplifié** à sept rubriques : Aujourd'hui, Semaine, Rapports, Factures, Équipe, puis Projets et clients
  et Paramètres. « Semaine » réunit la grille (feuille de temps), le calendrier et la liste (suivi du temps) ;
  « Équipe » réunit personnes, approbations, pointage d'équipe, planning et absences, en onglets ; « Projets et
  clients » réunit projets, clients et tags. En tête du menu, « Rechercher ou agir ⌘K » ; en pied, l'état de la
  synchronisation (27 octobre 2026).
- **Chronomètre** : la barre « Sur quoi travaillez-vous ? » laisse la place à un bouton **Démarrer** en haut à
  droite, avec vos entrées récentes à reprendre d'un geste ; en marche, il devient une pastille (point vert,
  description, durée, bouton d'arrêt). À côté, **Ajouter du temps** saisit des heures déjà faites (27 octobre 2026).
- **Aujourd'hui** : la frise à gauche ; à droite, « À compléter » (chaque proposition à ajouter, ou les créneaux
  vides à remplir) et le bilan du jour, projet par projet, pour vous et pour Claude. Journée vide :
  « Comme vendredi ? » montre la dernière journée travaillée et « Reprendre la journée » la recopie
  (27 octobre 2026).
- **Téléphone** : barre du bas Aujourd'hui, Semaine, **+**, Équipe, Plus. Le « + » ajoute du temps sans clavier :
  durée en grand (± un quart d'heure, durées toutes faites), matin ou après-midi, tâches en pastilles, description
  dictée, « Enregistrer · 3:00 » ; ou démarre le chronomètre. « Comme vendredi ? » et la liste du jour en tête
  d'Aujourd'hui (27 octobre 2026).
- **Invitations** : avec un serveur de mail, la case « Envoyer l'invitation par email » (cochée) ; dans tous les cas,
  le lien s'affiche avec « Copier le lien », pour l'envoyer aussi par SMS ou messagerie (27 octobre 2026).
- Guide : les vidéos ne sont plus annoncées « sans son » à chaque page (27 octobre 2026).

## [0.2.3] — 2026-10-27

### Ajouté

- **Aujourd'hui**, la journée proposée : votre journée sur une frise, avec les créneaux vides de votre journée
  habituelle et des propositions tirées de vos habitudes, du planning et des sessions de Claude, à confirmer d'un
  geste (ou une par une, avec « Pourquoi ce bloc ») ; glisser pour créer ou ajuster une entrée, raccourcis clavier,
  sept derniers jours en anneaux (26 octobre 2026).
- Paramètres : **Apparence**, comme le système (par défaut), claire ou sombre, réglée sur chaque appareil
  (26 octobre 2026).
- Aujourd'hui : **Saisie express**, une ligne en clair (« 1h20 point hebdo interne », « 9h-10h30 maquettes hier »)
  devient une entrée, rangée dans le premier créneau vide assez grand, avec un aperçu de ce qui a été compris
  (26 octobre 2026).
- Suivi du temps : la **description** et le **projet** d'une entrée se modifient sur place, d'un clic ; Entrée
  enregistre, Échap abandonne, et le bandeau propose Annuler (26 octobre 2026).
- **Commandes (⌘K / Ctrl K)**, ou la loupe en haut : pages, démarrer ou arrêter le chronomètre, nouvelle entrée,
  dernières entrées à reprendre, démarrer sur un projet, apparence ; recherche sans accents (27 octobre 2026).
- **Raccourcis clavier** : N nouvelle entrée, S chronomètre, ⌘Z annuler, ? l'aide ; dans « Suivi du temps », J / K,
  X sélectionner, E modifier, D dupliquer, ⌫ supprimer, Échap (27 octobre 2026).
- Suivi du temps : **sélection multiple** (case au survol, appui long sur téléphone) et barre d'actions : projet,
  facturable ou non, dupliquer vers un autre jour, supprimer, avec Annuler (27 octobre 2026).
- Mac : la **saisie express** dans le panneau de la barre de menus, avec aperçu ; ⌥⌘T l'ouvre depuis n'importe
  quelle application (27 octobre 2026).
- Paramètres : **Ma journée type** (arrivée, pause, départ), pour les créneaux vides d'« Aujourd'hui » ; sans
  réglage, elle reste déduite de vos semaines passées (27 octobre 2026).
- **Voir la journée** : depuis « Suivi du temps » (le soleil à côté du jour) ou un jour du calendrier, la journée
  s'ouvre sur la frise d'« Aujourd'hui » (27 octobre 2026).
- Aujourd'hui : vos **réunions** (agenda relié par son adresse iCal privée, dans Paramètres › Intégrations ›
  Agenda) et vos **commits** deviennent des propositions, avec une ligne « Traces » sur la frise
  (27 octobre 2026).
- **Semaine** : trois vues de la même semaine (grille, calendrier, liste) ; heures prévues au planning en
  italique dans la grille, **Compléter d'après le planning**, **Copier la semaine précédente**, et **Avant de
  soumettre**, la liste de ce qui mérite un coup d'œil (27 octobre 2026).
- **Fin de journée** : à l'heure choisie (17:30 par défaut), le temps saisi et les propositions restantes, à
  confirmer d'un geste ; bandeau dans l'app, notification et ligne dans la barre de menus sur Mac, notification
  sur téléphone. Réglage dans Paramètres (27 octobre 2026).
- **Demander à Clockifai** (⌘J) : questions en clair sur le temps passé, réponses de Claude à partir de vos totaux
  (jamais vos descriptions), corrections proposées en aperçu puis appliquées d'un clic. Facultatif : s'active avec
  une clé d'API Anthropic dans `deploy/.env` (27 octobre 2026).
- Rapports : **questions toutes faites** (le temps de la semaine, par client ce mois-ci, qui a fait quoi, usage IA
  au coût), **comparaison** avec la période précédente, et **À facturer** : le temps non facturé par client, facturé
  d'un clic (27 octobre 2026).
- Approbations : **Semaine dernière**, qui n'a pas soumis sa feuille (heures saisies et prévues), et **Relancer** :
  un bandeau et une notification chez la personne ; l'**écart au planning** sous chaque feuille soumise
  (27 octobre 2026).
- **Téléphone** : « Comme vendredi » recopie la dernière journée travaillée sur une journée vide ; dictée de la
  saisie express (micro) ; durée au pouce (±15 min, 30 min à 4 h, matin, après-midi) et tâches en pastilles dans
  une entrée ; glisser une ligne pour la dupliquer sur aujourd'hui ou la supprimer ; nombre de modifications en
  attente sur l'icône de synchronisation (27 octobre 2026).
- **Présence chantier** (téléphone, réglage personnel) : le téléphone note l'arrivée et le départ sur un chantier
  placé par un manager (position du projet), et « Aujourd'hui » propose la journée, à confirmer ; heures détectées
  ou calées sur la journée type selon la règle de l'entreprise. La position reste sur le téléphone
  (27 octobre 2026).
- **Pointage d'équipe** : présents cochés d'office, absences validées exclues, journée déjà saisie décochée ;
  exceptions « Arrivée à… », « Départ à… » ; Annuler après la création (27 octobre 2026).

### Modifié

- **Apparence** : fond légèrement teinté et cartes au premier plan, coins et couleurs d'état harmonisés (vert
  « réussi » et orange lisibles aussi en sombre), menu plus serré sur ordinateur, bandeaux flottants ; sur
  téléphone, la frise d'« Aujourd'hui » ne superpose plus les heures (27 octobre 2026).
- **Aujourd'hui** devient l'écran d'accueil ; « Suivi du temps » reste la liste complète des entrées
  (27 octobre 2026).
- Suivi du temps : les durées et les totaux s'affichent à la minute (« 3:00 » au lieu de « 3:00:00 ») ; les
  secondes restent pour un chronomètre en cours (26 octobre 2026).
- **Annuler plutôt que confirmer** : supprimer une entrée ou un groupe d'entrées, abandonner un chronomètre,
  supprimer un projet, un client ou un tag se fait sans « Êtes-vous sûr ? » ; le bandeau propose Annuler pendant
  8 secondes, même si la suppression a déjà été synchronisée (26 octobre 2026).

### Corrigé

- Aujourd'hui : un jour de changement d'heure, la frise et les anneaux de la semaine décalaient les heures d'une
  heure (26 octobre 2026).
- Aujourd'hui : le bandeau « Annuler » restait affiché jusqu'à un clic (26 octobre 2026).

## [0.2.2] — 2026-10-26

### Ajouté

- Claude Code : **usage IA** de chaque entrée de l'agent, lu sur le poste dans la transcription (jamais le texte
  des messages) : tokens traités et coût estimé au tarif de l'API d'Anthropic, en dollars, sur la ligne de
  l'entrée, détaillé par modèle et effort dans sa fenêtre, totalisé dans les rapports (« Coût IA estimé ») et sur
  la fiche de l'agent ; colonnes « Tokens IA » et « Coût IA estimé (USD) » dans les exports (26 octobre 2026).
  Mettre à jour le plugin sur chaque poste (`claude plugin marketplace update clockifai`, puis
  `claude plugin update clockifai@clockifai`).

### Modifié

- Guide utilisateur : la vidéo 6 (Claude Code) montre l'usage IA, sur la fiche de l'agent, dans les rapports et
  dans la fenêtre d'une entrée de Claude (26 octobre 2026).

## [0.2.1] — 2026-10-26

### Ajouté

- Factures : **Détailler par tâche** à la création, une ligne « Projet — Tâche » par tâche, le temps sans
  tâche restant sur la ligne du projet (25 octobre 2026).
- Changer le taux horaire d'un projet ou d'une personne propose de l'appliquer aux entrées pas encore
  facturées qui ont gardé un autre taux (« Appliquer le nouveau taux ? ») (25 octobre 2026).
- Guide utilisateur : sixième vidéo, **Claude Code**, sur la page Membre (connecter un poste, une session en
  direct, les tâches de Claude, contrôler, corriger et facturer le temps de son agent) (26 octobre 2026).

### Modifié

- Rapports, vue **Détaillé** : les entrées jour par jour, avec le total de chaque journée ; les entrées
  similaires d'une journée (même personne, description, projet, tâche, tags, facturation) tiennent sur une
  ligne dépliable (25 octobre 2026).
- Factures : **Détailler par tâche** est coché par défaut (25 octobre 2026).

### Corrigé

- Une entrée saisie avant que son projet ou la personne ait un taux horaire prend le taux actuel dans les
  factures, les rapports et les exports, au lieu de sortir à 0 sur une ligne à part (25 octobre 2026).

## [0.2.0] — 2026-10-24

### Ajouté

- **Première version** (11 octobre 2026), sur le web, iPhone et Android, en français et en anglais :
  - saisie du temps : chronomètre (qui survit au redémarrage et continue sur un autre appareil), saisie après
    coup, « continuer », dupliquer, tags, facturable ;
  - feuille de temps hebdomadaire projets × jours, durées saisies en `1:30`, `1,5` ou `90m` ;
  - clients, projets (couleur, taux horaire, budget, public ou privé), tâches, tags, archivage ;
  - plusieurs workspaces, rôles propriétaire, admin, manager et membre, taux par membre, invitations par email
    ou par lien quand aucun serveur d'email n'est configuré ;
  - règles du workspace : projet ou description obligatoires, arrondi, arrêt automatique des chronomètres
    oubliés, verrouillage des périodes ;
  - rapports résumé et détaillé, graphiques, exports CSV, Excel et PDF ;
  - calendrier, planning (affectations, capacité, surcharge signalée), absences (types, droits annuels, soldes,
    demandes, validation, jours fériés), approbation des feuilles de temps ;
  - factures générées depuis le temps facturable (numérotation continue, TVA, remise, PDF) ;
  - kiosque : tablette partagée où chacun pointe avec son code PIN ;
  - fonctionnement hors connexion, synchronisation automatique au retour du réseau.
- **Chefs d'équipe** (11 octobre) : groupes d'utilisateurs et chefs d'équipe ; saisie du temps pour un collègue
  (selon le réglage du workspace), pointage de toute l'équipe en une fois, mention « saisi par … » sur les entrées ;
  approbation des feuilles de temps et des absences de son équipe ; rapports et exports limités à l'équipe.
- **Tâches à la volée** (12 octobre) : créer une tâche depuis le sélecteur de projet, sans passer par la page
  Projets ; réglage « qui peut créer des tâches » (tout le monde ou les managers) ; « Modifier le chronomètre »
  dans le menu du chronomètre.
- **Vidéos de démonstration** (12 octobre) : cinq vidéos, une par rôle (membre, chef d'équipe, manager,
  propriétaire, administrateur).
- **Application macOS** (14 octobre) : icône dans la barre de menus pour démarrer ou arrêter un chronomètre,
  choisir la description et le projet, relancer une entrée récente, avec le temps écoulé à côté de l'icône ;
  fermer la fenêtre ne quitte pas l'application ; option « Démarrer à l'ouverture de session ». Distribution
  notarisée et par TestFlight.
- **Distribution iPhone et Android** (14 octobre) : TestFlight et Google Play ; l'écran de connexion indique la
  version lancée et le serveur utilisé.
- **Chronomètres simultanés** (22 octobre) : nombre de chronomètres en cours réglable par workspace (1 par
  défaut, 0 = illimité ; au-delà, le plus ancien s'arrête) ; une ligne par chronomètre en cours ; calendrier en
  colonnes pour les entrées qui se chevauchent ; au kiosque, la sortie arrête tous les chronomètres du membre.
- **Entrées similaires regroupées** (22 octobre) : même jour, description, projet, tâche, tags et facturable →
  une seule ligne dépliable avec le nombre d'entrées et la durée cumulée ; modifier ou supprimer le groupe d'un
  coup ; réglage « Regrouper les entrées similaires » sur chaque appareil.
- **Installation** (13 octobre) : hébergement sur un serveur partagé avec d'autres applications, derrière un
  reverse proxy commun ; l'application web est compilée sur le serveur ; sauvegarde quotidienne de la base.
- **Documentation** (23 octobre) : guide utilisateur en ligne avec les vidéos (`/guide/`), guide d'exploitation
  (installation, sauvegarde, restauration), architecture et API ; dans l'application, « Guide d'utilisation »
  (en bas du menu, et Paramètres › Aide) ouvre la page du guide qui correspond à son rôle.
- **Temps de Claude Code** (24 octobre) : chaque membre connecte ses ordinateurs dans Paramètres › Intégrations ›
  Claude Code ; les sessions de Claude Code deviennent alors du temps de son agent « Claude · nom », membre de
  l'équipe, avec un chronomètre par session qui s'arrête à la dernière activité après 10 minutes sans activité,
  décrit par les messages des commits. Chaque installation distribue le plugin Claude Code
  (`/api/claude/marketplace.json`). Le pilote consulte et corrige le temps de son agent depuis le sélecteur de
  personne (feuille de temps, calendrier, rapports), sans pouvoir en saisir ; l'équipe affiche les agents à part.
  Les agents ne comptent ni dans la saisie pour autrui, ni dans les chefs d'équipe, groupes, absences, planning ou
  approbations. En donnant un projet à une entrée de son agent, « Toujours rattacher ce dépôt à ce projet » y envoie
  aussi les sessions suivantes du même dépôt. Le bandeau « Claude travaille », en haut du suivi du temps, montre
  les sessions en cours. Dans les rapports et leurs exports, le filtre « Humains et agents » met à part le temps
  des agents, et une colonne « Type » (humain ou agent) les distingue dans le détail des exports. Un administrateur
  décide si le temps des agents est facturable (Paramètres, « Temps des agents Claude »), avec une exception
  possible par projet. Depuis Paramètres › Intégrations › Claude Code, « Voir sa fiche dans l'équipe » mène à
  la fiche de son agent. La connexion d'un poste commence par l'installation de la commande `claude`, que
  l'extension VSCode n'installe pas, et indique l'ordre pour enregistrer le jeton (coller la commande, copier le
  jeton, puis Entrée). Un agent retiré par erreur se restaure depuis Équipe, rubrique « Agents retirés ». Dans la liste des
  postes connectés, « Reconnecter » redonne un jeton à un poste, et « Afficher les commandes d'installation »
  rappelle les commandes. « Nouvelle tâche », dans la fenêtre d'une entrée, crée une tâche pour la session de
  Claude, que la session garde quand elle reprend ; « Toujours rattacher ce dépôt » ne retient plus que le projet.
  Claude nomme lui-même la tâche de son travail dès qu'il sait sur quoi il porte (outil Clockifai du plugin, à
  autoriser la première fois) ; un nom précisé juste après renomme la tâche au lieu d'en créer une autre. Le
  réglage « Tâches de Claude » (Paramètres › Intégrations › Claude Code) choisit une tâche par sujet, une tâche
  par session Claude Code, ou pas de tâche.

### Modifié

- Supabase Studio n'est plus accessible qu'en réseau local ; les API restent publiques (23 octobre). Réglage
  `STUDIO_ALLOWED_IPS` pour l'ouvrir à un VPN.
- Les emails d'invitation arrivent sous le nom « Clockifai » (`SMTP_SENDER_NAME`), comme ceux de connexion et
  de mot de passe oublié (23 octobre).
- Un seul chronomètre par tâche (22 octobre) : démarrer une tâche qui tourne déjà propose de l'arrêter ;
  sans tâche, la règle porte sur le projet et la description.

### Corrigé

- Claude Code : un poste configuré avec son seul jeton n'envoyait rien, faute d'adresse transmise au plugin.
  « Copier le jeton » copie aussi l'adresse, et le plugin retrouve celle de son instance (24 octobre).
- `make backup` ne rendait jamais la main : la sauvegarde immédiate partait en boucle (22 octobre).
- macOS : l'envoi vers TestFlight était refusé par Apple (ITMS-90284) (14 octobre).
