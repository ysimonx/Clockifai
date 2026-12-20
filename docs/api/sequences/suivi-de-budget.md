# Suivi de budget d'un client par lien public

Un manager partage avec un client le suivi de ses budgets (plan 24, lot 2) : un rapport enregistré de type `budget`
(`clockifai_private.saved_reports.kind`), lié à un client (`filters.client_id`). Le client n'a pas de compte : Flask
calcule la page à chaque ouverture, dans le fuseau et la langue du créateur, tant que celui-ci est manager actif du
workspace. Jeton, révocation, PDF et envoi planifié sont ceux des [rapports partagés](rapport-partage.md).

```mermaid
sequenceDiagram
    autonumber
    actor M as Manager
    participant App as App Flutter
    participant F as Flask
    participant PG as Postgres
    actor C as Client

    M->>App: Projets et clients, Clients, menu du client, Suivi de budget
    App->>F: POST /api/reports/saved kind budget, filters.client_id, période, options, public (JWT)
    F->>F: require_user puis require_workspace manager
    F->>PG: client du workspace ? sinon 400
    F->>PG: insert clockifai_private.saved_reports, jeton aléatoire
    F-->>App: rapport et public_path
    App-->>M: Copier le lien

    C->>F: GET /api/reports/public/jeton
    F->>PG: rapport, workspace, créateur encore manager actif, fuseau et langue
    alt Jeton inconnu, retiré, rapport supprimé ou créateur sans droit
        F-->>C: 404
    else Lien valide
        F->>PG: entrées facturables terminées du client (budgets.billable_entries)
        F->>F: règle de durée du workspace (billing_time.apply_rule), par personne et par client
        F->>PG: projets du client, recharges des carnets, tickets (tâches estimées ou liées à un ticket)
        F->>F: par projet : enveloppe, forfait du mois et des 6 précédents, carnet et solde ;<br/>sans projet budgété (temps passé) : temps et montant des mois de la période ;<br/>tickets ouverts, et terminés avec du temps dans la période (temps de la période et total) ; temps de la période
        opt Temps offert (show_offered)
            F->>PG: entrées non facturables du client sur la période (report_rows.detailed_rows), durée réelle
        end
        opt Détail des entrées
            F->>PG: entrées facturables de la période (report_rows.billed_rows), et les offertes sans montant
        end
        F-->>C: page HTML sans script (noindex, no-store), ou PDF avec format=pdf
    end

    opt Envoi par email (chaque semaine ou chaque mois)
        F->>F: job send_scheduled_reports, période passée, 8 h chez le créateur
        F->>C: email (SMTP) : une ligne par budget (ou les deux derniers mois de la période), lien public, PDF joint
    end
```

Ce que la page ne montre jamais : le nom des personnes (humains et agents Claude forment un seul total), le temps
non facturable, les notes des recharges, les projets des autres clients.
