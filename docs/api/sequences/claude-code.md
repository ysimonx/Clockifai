# Suivi de Claude Code : jeton, hooks, entrées de l'agent

Le temps de Claude est celui d'un membre « agent », un par pilote (« Claude · Yannick »). Les hooks Claude Code
du poste envoient les événements de chaque session ; Flask en recalcule les entrées de l'agent. Plan :
[10-suivi-claude-code.md](../../../plans/10-suivi-claude-code.md) ; connexion d'un poste :
[21-installation-simple-du-plugin.md](../../../plans/21-installation-simple-du-plugin.md).

```mermaid
sequenceDiagram
    autonumber
    actor P as Pilote
    participant App as App du pilote
    participant CC as Claude Code (hooks du plugin)
    participant F as Flask
    participant GT as GoTrue (API admin)
    participant PG as Postgres
    participant PS as PowerSync

    rect rgba(127, 127, 127, 0.1)
    Note over P,PS: Connexion d'un poste, une fois
    P->>F: claude plugin install clockifai --marketplace https://…/api/claude/marketplace.json, ou bouton « Ouvrir dans VSCode »
    F-->>P: marketplace, puis zip du plugin (adresse de l'instance dans metadata.url)
    P->>CC: nouvelle conversation
    CC->>F: SessionStart, sans jeton : POST /api/claude/link {machine}
    F->>PG: device_links (SHA-256 de code et de poll, 10 minutes)
    F-->>CC: {url, poll, expires_in}
    CC->>CC: lien ajouté au contexte ; événements gardés dans la file locale
    CC-->>P: Claude donne le lien
    P->>App: ouvre /connect/<code>, touche « Connecter »
    App->>F: GET /api/claude/link/<code>, puis POST …/approve {workspace_id, name} (JWT)
    F->>PG: device_links : utilisateur, workspace, nom ; un jour pour retirer le jeton
    CC->>F: événement suivant : POST /api/claude/link/poll {poll}
    F->>PG: device_links supprimé, poste de même nom révoqué, api_tokens (SHA-256 du jeton)
    F->>PG: verrou consultatif par pilote, compte agent existant ?
    opt premier jeton du pilote
        F->>GT: POST admin/users (kind agent, banni, sans mot de passe)
        GT->>PG: auth.users → handle_new_user : profil seul, pas d'espace personnel
    end
    F->>PG: workspace_members (kind agent, agent_owner_id = pilote)
    PG->>PG: team_scope : (pilote, agent), (chef du pilote, agent)
    F-->>CC: {status: approved, token clk_…} (remis une seule fois)
    CC->>CC: jeton dans ${CLAUDE_PLUGIN_DATA}/token (0600), file locale envoyée
    end

    rect rgba(127, 127, 127, 0.1)
    Note over P,PS: Une session de travail
    CC->>F: SessionStart (hook synchrone) : POST /api/activity/events {session_start}
    F-->>CC: ask_ticket {session: projet}, si le projet est facturé par ticket et la session sans ticket (plan 19)
    opt ticket demandé
        CC->>CC: consigne fixe du plugin ajoutée au contexte : Claude demande le ticket s'il manque au premier message
    end
    P->>CC: prompt
    opt nouveau sujet (D18)
        CC->>CC: Claude appelle set_current_task(nom, étape, ticket ou clé CLK-42), serveur MCP local du plugin, sans réseau pour cet outil
    end
    opt plan validé (plan 23)
        CC->>F: save_plan : voir plan-de-claude.md
    end
    CC->>CC: au Stop : transcription relue sur le poste depuis la dernière position, usage cumulé par 5 minutes (D17)
    CC->>F: POST /api/activity/events (Bearer clk_…) : prompt, session_task {task_name}, outils (1 par minute), Stop, commits, agent_usage
    F->>PG: activity_events (idempotent par id)
    F->>PG: verrou de la session, événements des 7 derniers jours, entrées existantes
    F->>F: agent_clock : intervalles de travail, coupés au changement de sujet, plages figées par un humain
    F->>PG: tâche Clockifai de la clé CLK-42 ou tâche du ticket (par sa clé, collante pour la session, ou clé de la branche) et sujet en sous-tâche ; sinon tâche du sujet selon le réglage du pilote : reprise, renommée ou créée (subject_task)
    F->>PG: agent_entry_write (contrôles de la garde) puis agent_entries
    F->>PG: commits de la session → code_repositories, code_commits
    F->>PG: usage de la session → agent_usage par entrée, modèle et effort, coût au tarif de ai_model_prices
    PG->>PS: réplication logique
    PS-->>App: entrée de l'agent et son usage IA (flux managed_team)
    end

    rect rgba(127, 127, 127, 0.1)
    Note over P,PS: Inactivité
    F->>PG: close_idle_agent_entries (chaque minute)
    F->>PG: entrée fermée à sa dernière activité
    F->>PG: close_idle_agent_tasks (chaque nuit) : tâches de Claude sans temps depuis 7 jours terminées
    end
```

- Une entrée démarre au premier prompt ; une pause de moins de 10 minutes la prolonge ; passé ce délai, elle se
  ferme à la dernière activité. Une commande longue la prolonge grâce à sa durée (`duration_ms`).
- Le serveur ne touche jamais une entrée supprimée, arrêtée ou dont la fin a été corrigée à la main, ni le projet
  ou la description choisis dans l'app. `agent_entry_write` refuse aussi les entrées verrouillées, facturées,
  antérieures à `lock_entries_before` ou dans une période approuvée.
- Projet d'une entrée : tâche donnée dans la session (`session_task`), sinon projet de l'entrée précédente de la
  session, sinon règle personnelle (`POST /api/activity/rules`), sinon projet du dépôt.
- Tâche nommée par Claude (D18) : Claude appelle l'outil `set_current_task` du serveur MCP local du plugin ; le
  hook relaie `session_task` `{task_name}` ; le serveur reprend ou crée la tâche de ce nom dans le projet de
  l'entrée, et coupe l'entrée quand le sujet change en cours de route. Une tâche terminée (à la main, ou par
  `close_idle_agent_tasks` après 7 jours sans temps) est reprise et rouverte, avec sa tâche pour une sous-tâche ;
  seule l'entrée en cours rouvre, pas les entrées plus anciennes que le recalcul rejoue.
- Clé d'une tâche Clockifai (plan 23) : `CLK-42` (préfixe du workspace) dans le `ticket` de `set_current_task`,
  ou dans le nom de la branche (`clk-42-…`), range la session dans cette tâche, même d'un autre projet, avec l'objectif
  de Claude en sous-tâche ; la clé d'une sous-tâche y range l'entrée directement. Une clé inconnue est ignorée : elle
  ne crée pas de tâche « ticket ».
- Un agent désactivé ou retiré par un admin : les événements sont gardés, aucune entrée n'est écrite.
- Usage IA (D17) : au `Stop`, au `SubagentStop` et à la fin de la session, le script relit la transcription de la
  session et de ses sous-agents depuis la dernière position lue et n'envoie que des totaux par tranche de 5
  minutes, modèle, effort et vitesse (appels, tokens en entrée, en sortie, écrits en cache à 5 minutes et à 1 heure,
  lus en cache), dédoublonnés par `message.id`. Chaque tranche va à l'entrée qui couvre son heure ; le coût est une
  estimation au tarif public de l'API, en dollars.
- Le script du plugin n'envoie ni prompt, ni contenu des outils, ni texte de la transcription : session, dépôt,
  branche, dossier, durée de l'outil, totaux d'usage ; et le fichier du plan que Claude désigne par `save_plan`,
  seulement si le workspace accepte les plans de Claude ([plan-de-claude.md](plan-de-claude.md)). Il lit la commande d'un outil `Bash` sur le poste pour repérer un `git commit` ; la
  session revendique les commits faits pendant sa commande (D13). Instance injoignable : file d'attente locale,
  renvoyée au prochain envoi réussi.
