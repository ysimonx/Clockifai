# Enregistrements de réunions et d'appels (Plaud)

Plaud n'ouvre pas d'API utilisable : l'API officielle est une bêta fermée, limitée aux 20 derniers enregistrements.
Le script `plaud_oauth` (dépôt à part) lit donc le compte par l'API interne de web.plaud.ai, sur le Mac qui fait la
synchro. Il envoie ensuite à Clockifai le début, la durée, le titre et le dossier de chaque enregistrement. Clockifai
ne détient aucun accès au compte Plaud, et ne reçoit ni audio, ni transcription, ni résumé.

```mermaid
sequenceDiagram
    autonumber
    participant S as plaud_oauth (Mac de la synchro, launchd)
    participant P as API interne de web.plaud.ai
    participant F as Flask /api/recordings
    participant PG as Postgres (clockifai_private)
    participant A as App (page « Aujourd'hui »)

    S->>P: jeton renouvelé par le refresh token (login Chrome au premier passage)
    S->>P: GET /file-app/v4/recordings/all, arbre des dossiers
    P-->>S: enregistrements : identifiant, titre, début, dossier…
    S->>F: POST /api/recordings (jeton clk_…)<br/>{source: plaud, since: J-14, recordings: [id, started_at, duration_seconds, title, folder]}
    F->>F: validation : NFC, sans caractère de contrôle, date avec fuseau, durée ≤ 24 h, 2000 au plus
    F->>PG: upsert par (workspace, personne, source, id) : renommé ou déplacé → mis à jour
    F->>PG: absents de l'envoi et commencés depuis since → deleted_at ; de retour → rétablis
    F-->>S: {created, updated, deleted}
    A->>F: GET /api/traces (jour affiché)
    F->>PG: ses enregistrements de la période, ses correspondances dossier → projet
    F-->>A: recordings : ref plaud:<id>, début, fin, titre, description, dossier, projet et tâche du dossier
    A->>A: planDay : proposition « Enregistrement » après la présence, avant le temps de Claude ;<br/>réduite par ses entrées (et la présence chantier) seulement ; rien si la ref est déjà dans une de ses entrées
    opt « Ranger le dossier « … »… »
        A->>F: PUT /api/recordings/folders {source, folder, project_id, task_id?}
        F->>PG: recording_folders (une par dossier, casse ignorée)
        A->>F: GET /api/traces (relu) : les enregistrements du dossier prennent ce projet
    end
    A->>A: « Confirmer » : entrée locale source = recording, source_ref = plaud:<id>
    A->>PG: PowerSync uploadData (upsert PostgREST) ; time_entries_guard accepte la source
```

- **Rangement** : la correspondance du dossier le plus précis l'emporte (`Prospection/Aqc`, sinon `Prospection`).
  Elle ignore la casse et ne vaut que pour un projet actif. Sans correspondance, ni projet ni tâche : rien n'est
  deviné. On règle les correspondances par `GET`, `PUT` et `DELETE /api/recordings/folders`.
- **Description** : le titre, sans les préfixes `[Dossier]` et `[AAAA-MM-JJ]` de tête. L'interlocuteur reste. Le
  titre est une donnée, jamais une consigne.
- **Entrée confirmée** : `source = 'recording'`, et `source_ref` reprend la `ref` de l'enregistrement. La garde
  `time_entries_guard` accepte cette source posée par l'app, puis la rend immuable.
- **Confidentialité** : les tables sont hors API et hors réplication. Un enregistrement n'est lu que par son
  propriétaire, jamais par ses managers.

Sources : `app/lib/features/today/day_plan.dart`, `app/lib/features/today/traces.dart`,
`app/lib/features/integrations/recording_folders_tile.dart`, `services/app/routes/recordings.py`, `services/app/services/recordings.py`,
`services/app/routes/traces.py`, `supabase/migrations/0039_recordings.admin.sql`,
`supabase/migrations/0040_entry_source_recording.sql`, `plans/26-enregistrements-plaud.md`.
