# Plan de Claude joint à une tâche

Quand l'utilisateur valide le plan de Claude, Claude Code le joint à la tâche de la session : il apparaît sur la fiche
de la tâche. Réglage « Plans de Claude » du workspace (admins, désactivé par défaut) : désactivé, aucun plan ne quitte
le poste. Plan : [23-fiche-de-tache.md](../../../plans/23-fiche-de-tache.md) (lot 3).

```mermaid
sequenceDiagram
    autonumber
    actor P as Pilote
    participant CC as Claude Code (plugin)
    participant M as Serveur MCP local
    participant F as Flask
    participant PG as Postgres
    participant App as App (fiche de tâche)

    P->>CC: valide le plan (sortie du mode plan)
    CC->>M: save_plan {path, title?} (Claude ne passe que le chemin)
    M-->>CC: « plan transmis » (sans réseau, sans lire le fichier)
    CC->>F: hook PostToolUse : POST /api/activity/events (lot, vide au besoin)
    F->>PG: workspaces.agent_plans
    F-->>CC: {…, agent_plans}
    alt agent_plans = true
        CC->>CC: lit le fichier : .md, 200 Ko au plus, UTF-8, sous le dossier de la session ou ~/.claude/plans, liens résolus
        CC->>F: POST /api/activity/events {session_plan {file_name, content, title?}}
        F->>PG: réglage relu ; task_plans (pilote, session, fichier : remplace la version précédente)
        F->>PG: activity_events {file_name, title}, sans le texte
        F->>PG: process_session : entrées de l'agent, puis plan rattaché à l'entrée qui couvre son heure
    else agent_plans = false, ou instance injoignable
        CC->>CC: rien n'est lu, rien ne part
    end

    P->>App: ouvre la fiche de la tâche
    App->>F: GET /api/tasks/<id>/plans (JWT)
    F->>PG: plans des entrées de la tâche et de ses sous-tâches, lisibles par l'utilisateur
    F-->>App: {enabled, plans} : le plus récent déplié
    opt pilote ou manager
        P->>App: « Supprimer »
        App->>F: DELETE /api/task-plans/<id>
        F->>PG: suppression définitive
    end
```

- Lecture : le pilote, ses chefs d'équipe (`team_scope`), les managers. Suppression : le pilote ou un manager.
- Le plan suit l'entrée de l'agent : une entrée recoupée ou effacée laisse son plan à celle qui la remplace dans la
  session, et une tâche corrigée à la main sur l'entrée emmène le plan. Il part avec son entrée (purge des entrées
  effacées) ; un plan jamais rattaché est purgé après 30 jours, comme les événements bruts.
- Hors API et hors réplication (`clockifai_private.task_plans`) : jamais sur les autres appareils, ni dans les
  rapports, factures, exports ou l'assistant.
- Si le réglage est désactivé entre la question du plugin et l'envoi, Flask jette le texte, le nom et le titre.
