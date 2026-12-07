# Plan 22 — Minimum facturé par séance de travail

> Statut : **fait** (7 décembre 2026 ; règle B choisie et livrée le même jour). Demandé par Yannick : « une tâche de 1 minute est au minimum facturée
> X minutes (par exemple 10), tout en éliminant les zones qui pourraient se recouvrir », « je ne veux pas d'entrées
> qui tombent à 0 », et « si je bosse 2 minutes consécutives pour un client, je veux retenir 10 minutes ; si je bosse
> 12 minutes consécutives pour un client, je veux retenir 12 minutes ».

## Constat

- **L'arrondi des durées** (`workspaces.rounding_minutes` : 5, 6, 10, 12, 15, 30 ou 60 min ; aucun chez KYSOE)
  arrondit chaque entrée **au plus proche** (`roundSeconds` dans l'app, `round_seconds` côté serveur). Au pas de
  10 min, une entrée de moins de 5 minutes tombe à 0 et une de 12 minutes à 10. Il s'applique aux factures, à « À
  facturer », aux rapports (option « Arrondi … min ») et aux rapports partagés, pas aux exports CSV, Excel et PDF.
- **Les recouvrements** ne sont retirés que pour deux sessions d'un même Claude sur la même tâche de premier niveau
  (`billedSeconds`, plan 19, lot 4). Deux tâches menées en parallèle s'additionnent.
- **Claude produit beaucoup d'entrées courtes.** En novembre, 21 des 23 entrées Gotrust sont de Claude, et 15 durent
  moins de 10 minutes.

## Simulation : Gotrust, novembre 2026 (142,85 €/h)

| Règle | Durée | Montant |
|---|---|---|
| Réel | 4:35 | 655,80 € |
| Arrondi actuel au plus proche, 10 min | 4:10 | ≈ 595 € (10 entrées à 0) |
| Minimum 10 min par entrée, sans fusion | 5:56 | ≈ 849 € |
| Minimum 10 min par entrée, rallonges fusionnées | 5:33 | ≈ 794 € |
| **Minimum 10 min par séance (retenu)** | **5:22** | **≈ 767 €** (17 séances) |

Montants à l'euro près (horodatages arrondis à la seconde). Le minimum par entrée rallonge aussi la dernière entrée
d'une suite : trois sessions de 4 minutes à la suite donneraient 18 minutes au lieu de 12. D'où la séance.

## Décisions

Prises le 7 décembre 2026 :

1. **Minimum par séance, jamais 0.** Une séance de travail pour un client compte au moins N minutes ; au-delà, le
   temps réellement travaillé, sans arrondi : 2 minutes en font 10, 12 minutes restent 12.
2. **Recouvrements fusionnés dans la séance.** Des entrées qui se suivent ou se recouvrent forment une seule séance,
   qui ne reçoit qu'une fois le minimum : 3 × 4 min à la suite font 12 minutes, pas 30.
3. **Chaque client est facturé pour lui-même.** « Si je bosse (avec les sessions Claude) pour 2 clients différents
   en même temps durant la même heure, je veux facturer 2 fois une heure. » Les séances se forment par personne et
   par client : le temps compté pour un autre client ne réduit rien. Claude est un membre distinct de son pilote.
4. **Le plan 19 reste vrai pour le temps réel.** Deux tickets menés réellement en parallèle s'additionnent, deux
   sessions d'un même Claude sur le même ticket comptent une fois.
5. **Pas d'arrondi en plus du minimum** (12 minutes restent 12). Paramètres › Arrondi des durées propose donc un
   mode : « Au plus proche » (l'actuel) ou « Minimum par séance », avec le même choix de minutes, un seul à la fois.
   Nouvelle colonne `workspaces.rounding_mode` (`nearest` par défaut, ou `minimum`).
6. **Une pause de plus de N minutes coupe la séance (règle B).** « Si je travaille 2 minutes consécutives, plus
   3 minutes de pause, puis 4 minutes de travail… » : 10 minutes. Les pauses ne sont jamais facturées, seul le
   minimum l'est. Les trois règles comparées (minutes retenues, N = 10) :

   | Travail pour un client | A : les 10 premières minutes acquises, ensuite toute pause coupe | **B (retenue)** | C : toute pause coupe |
   |---|---|---|---|
   | 2 min | 10 | **10** | 10 |
   | 12 min, d'un bloc ou en morceaux à la suite | 12 | **12** | 12 |
   | 2 min, pause de 3, puis 4 min | 10 | **10** | 20 |
   | 1 min, pause de 7, puis 12 min | 13 | **13** | 22 |
   | 12 min, pause de 1, puis 2 min | 22 | **14** | 22 |
   | 2 min, pause de 15, puis 2 min | 20 | **20** | 20 |
   | 2 min toutes les 9 min pendant 1 h | 40 | **14** | 70 |
   | Gotrust, novembre | 5:22 (≈ 767 €) | **5:22 (≈ 767 €)** | 5:37 (≈ 802 €) |

7. **La règle est décrite clairement dans les interfaces et dans les rapports** (« il faut CLAIREMENT la décrire »)
   : en une phrase sous le réglage, sous les filtres du rapport quand l'option est cochée, dans « À facturer » et la
   fenêtre « Nouvelle facture », en tête du PDF et du fichier Excel exportés et des rapports partagés.
8. **Mêmes endroits que l'arrondi, plus les exports** : factures, « À facturer », rapports avec l'option, rapports
   partagés, et exports CSV, Excel et PDF quand l'option du rapport est cochée (avant, ils l'ignoraient).
9. **La base garde les durées réelles.** Feuilles de temps, approbations, présence et heures sup ne changent pas ;
   le temps non facturable garde sa durée.

## Calcul

Pour chaque membre et chaque client (une entrée sans projet ou sans client forme son propre groupe), sur la
période, entrées triées par début :

1. les secondes réelles de chaque entrée, comme aujourd'hui (`billedSeconds`) ;
2. une entrée rejoint la séance en cours si elle commence au plus N minutes après la fin la plus tardive des
   entrées de la séance, sinon elle en ouvre une nouvelle ;
3. la séance compte `max(N, somme des secondes réelles de ses entrées)`. Le complément va à sa première entrée (sa
   tâche, sa ligne de facture).

Deux implémentations à garder alignées, testées sur les mêmes cas (le tableau de la décision 6) :
`core/billing_time.dart` (factures, « À facturer », rapports) et un portage Python,
`services/app/services/billing_time.py` (rapports partagés et exports).

Les rapports forment leurs séances avant leurs filtres (côté serveur, un filtre par projet est levé le temps du
calcul), pour qu'un filtre ne coupe pas une séance.

Limites acceptées. Comme au plan 19, une entrée hors de la période n'est pas lue. Une séance commencée à 23 h 55 le
dernier jour de la période et poursuivie le lendemain compte en deux fois. Et une entrée ajoutée après la facture
dans une séance déjà facturée compte son temps réel en plus du minimum déjà facturé.

## Lots

| Lot | Contenu | État |
|---|---|---|
| 1 Calcul | `rounding_mode` (migration 0031, `schema.dart`, Drift), `DurationRule` (Dart) et `billing_time.py`, tests | fait (7 décembre 2026) |
| 2 App | Paramètres (mode d'arrondi), factures, « À facturer », rapports, règle en clair (`DurationRuleNote`) | fait (7 décembre 2026) |
| 3 Serveur | Rapports partagés, exports (paramètre `rounding`, règle en tête du PDF et de l'Excel), `docs/api/openapi.yaml` | fait (7 décembre 2026) |
| 4 Documentation | Guide (manager, propriétaire), `docs/architecture/donnees.md`, CHANGELOG | fait (7 décembre 2026) |
