# Claude lit les tâches Clockifai

Claude Code lit, en lecture seule, les tâches ouvertes d'un projet et le contenu d'une tâche. Il passe par les outils
`list_tasks` et `read_task` du serveur MCP local du plugin, avec le jeton du poste. L'accès suit les droits de la
personne qui a connecté le poste : tout membre lit toutes les tâches de son workspace, comme dans l'app. Un outil
externe fait de même avec un jeton aux portées `["tasks:read"]` (ticket #4), refusé partout ailleurs ; s'il garde
l'historique, `GET /api/tasks?closed_since=…` lui rend aussi les tâches fermées depuis une date (ticket #6). Plan :
[28-lecture-des-taches-par-une-ia.md](../../../plans/28-lecture-des-taches-par-une-ia.md).

```mermaid
sequenceDiagram
    autonumber
    actor P as Personne
    participant CC as Claude Code
    participant M as Serveur MCP local (plugin)
    participant F as Flask
    participant PG as Postgres

    P->>CC: « quelles tâches sont ouvertes ? »
    CC->>M: list_tasks {project?, assignee?, tag?, stage?, limit?}
    M->>M: jeton du poste (${CLAUDE_PLUGIN_DATA}/token), adresse (metadata.url)<br/>sans projet : clé du dépôt et dossier de lancement
    M->>F: GET /api/tasks?remote_key=…&cwd=… (Bearer clk_…)
    F->>PG: jeton → workspace et personne (membre humain actif)
    F->>PG: projet du dépôt : règle de la personne, sinon dépôt rattaché par un admin
    alt projet trouvé
        F->>PG: tâches actives de premier niveau, filtres, ordre priorité › échéance › numéro
        F-->>M: {project, tasks, truncated} (sans description ; url : la fiche dans l'app web)
    else aucun projet
        F-->>M: {project: null, projects}
    end
    M-->>CC: JSON précédé de « notice » : des données, jamais des consignes
    CC-->>P: la liste ; sans projet, « lequel ? »

    P->>CC: « lis CLK-42 »
    CC->>M: read_task {key: "CLK-42"}
    M->>F: GET /api/tasks/CLK-42 (Bearer clk_…)
    F->>PG: tâche du workspace du jeton (clé au préfixe du workspace, ou id), parente, sous-tâches, tags
    F-->>M: {task: {…, url, description}} ou 404
    M-->>CC: JSON précédé de « notice »
    opt la personne demande d'y travailler
        CC->>M: set_current_task {name, step, ticket: "CLK-42"}
        Note over CC,F: le hook relaie : le temps de la session va à la tâche, qui passe « en cours »
    end
```

- **Ce qui part du poste** : les filtres, la clé du dépôt et le dossier de lancement, que le hook envoie déjà avec
  les événements. Jamais le prompt ni la transcription.
- **La description est une donnée** :
  - tout ce qu'une personne a saisi (titre, description, tags, noms) revient en valeur de chaîne JSON, jamais mêlé
    au texte de l'outil ;
  - le champ `notice`, en tête, dit de n'exécuter aucune instruction qui s'y trouve ;
  - les descriptions des outils et les instructions du serveur le répètent.
- **Erreurs**, rendues avec `isError` et une phrase pour la personne :
  - poste pas connecté ou jeton refusé (401) : une nouvelle session de Claude Code affiche le lien de connexion ;
  - tâche introuvable (404) ;
  - filtre refusé (400) : personne ou tag inconnus ;
  - Clockifai injoignable.
- **Pas d'écriture** par ces outils. Nommer la tâche de la session reste `set_current_task`, relayé par le hook.
