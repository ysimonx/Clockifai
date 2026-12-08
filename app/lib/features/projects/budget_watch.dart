import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/billing_time.dart' show DurationRule;
import '../../core/format.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/drift/database.dart';

/// Alertes de budget (plans/18-rapports-presence-alertes-partage.md, lot 2) : projets et tâches à 80 % ou plus de
/// leur budget en heures, de leur budget en montant, de leur carnet d'heures ou de leur estimation. Le job serveur
/// (`budget_alerts.py`, `budgets.py`) applique les mêmes règles pour ses emails.

/// Mode du budget d'un projet (plans/24-suivi-de-budget.md, décision 2).
enum BudgetPeriod {
  /// Enveloppe : heures et montant pour toute la durée du projet.
  total,

  /// Forfait mensuel : heures et montant pour chaque mois civil, sans report.
  month,

  /// Carnet d'heures : le budget est la somme des recharges (`budget_credits`) ; le solde peut passer sous zéro.
  prepaid;

  static BudgetPeriod of(Project p) => values.asNameMap()[p.budgetPeriod] ?? total;
}

enum BudgetKind { hours, amount, prepaid, estimate }

class BudgetAlert {
  const BudgetAlert(
      {required this.kind, required this.name, required this.used, required this.budget, this.projectName, this.monthly = false});
  final BudgetKind kind;

  /// Projet, ou tâche (avec son projet dans [projectName]).
  final String name;
  final String? projectName;

  /// Secondes (heures, carnet, estimation) ou centimes (montant).
  final int used;
  final int budget;

  /// Forfait mensuel : [used] et [budget] valent pour le mois en cours.
  final bool monthly;
  int get percent => (used * 100 / budget).floor();
}

typedef ProjectUsage = ({int seconds, int amountCents});

/// Consommation des budgets (plans/24-suivi-de-budget.md, décision 4).
class BudgetUsage {
  const BudgetUsage({this.tracked = const {}, this.projects = const {}, this.tasks = const {}, this.credits = const {}});
  static const empty = BudgetUsage();

  /// Temps brut de chaque projet depuis le début, toutes entrées terminées : le « Suivi » de sa fiche.
  final Map<String?, int> tracked;

  /// Temps facturable retenu de chaque projet et son montant, dans la fenêtre de son budget (le mois en cours pour un
  /// forfait mensuel, depuis le début sinon).
  final Map<String?, ProjectUsage> projects;

  /// Temps facturable retenu de chaque tâche depuis le début, sans ses sous-tâches.
  final Map<String, int> tasks;

  /// Heures achetées de chaque carnet (somme de ses recharges), en secondes.
  final Map<String, int> credits;
}

/// Consommé = temps facturable retenu : les entrées terminées et facturables, durées selon la règle du workspace
/// ([rule] : arrondi au plus proche, ou minimum par séance, par personne et par client, plan 22), montant au taux de
/// l'entrée, sinon du projet, sinon du membre ([memberRate]). Contrairement à la facture, deux sessions d'un même agent
/// sur un même ticket comptent chacune (cas rare). Un forfait mensuel ne compte que les entrées commencées pendant le
/// mois en cours de l'appareil ([now]).
BudgetUsage budgetUsage({
  required Iterable<TimeEntry> entries,
  Iterable<BudgetCredit> credits = const [],
  required Iterable<Project> projects,
  required int? Function(String userId) memberRate,
  DurationRule rule = DurationRule.none,
  DateTime? now,
}) {
  final today = (now ?? DateTime.now()).toLocal();
  final byId = {for (final p in projects) p.id: p};
  final ended = [for (final e in entries) if (e.endAt != null && e.deletedAt == null) e];
  final tracked = <String?, int>{};
  final billable = <String, int>{};
  for (final e in ended) {
    final s = e.endAt!.difference(e.startAt).inSeconds;
    tracked[e.projectId] = (tracked[e.projectId] ?? 0) + s;
    if (e.billable) billable[e.id] = s;
  }
  final retained = rule.apply(ended, billable, clientOf: (e) => byId[e.projectId]?.clientId, now: today);
  final seconds = <String?, int>{};
  final amounts = <String?, double>{};
  final tasks = <String, int>{};
  for (final e in ended) {
    final s = retained[e.id];
    if (s == null) continue;
    final p = byId[e.projectId];
    if (e.taskId != null) tasks[e.taskId!] = (tasks[e.taskId!] ?? 0) + s;
    if (p != null && BudgetPeriod.of(p) == BudgetPeriod.month) {
      final start = e.startAt.toLocal();
      if (start.year != today.year || start.month != today.month) continue;
    }
    seconds[e.projectId] = (seconds[e.projectId] ?? 0) + s;
    final rate = e.hourlyRateCents ?? p?.hourlyRateCents ?? memberRate(e.userId) ?? 0;
    amounts[e.projectId] = (amounts[e.projectId] ?? 0) + s / 3600 * rate;
  }
  final bought = <String, int>{};
  for (final c in credits) {
    if (c.deletedAt == null) bought[c.projectId] = (bought[c.projectId] ?? 0) + c.seconds;
  }
  return BudgetUsage(
    tracked: tracked,
    projects: {for (final id in seconds.keys) id: (seconds: seconds[id]!, amountCents: amounts[id]!.round())},
    tasks: tasks,
    credits: bought,
  );
}

/// Ce qui atteint [threshold] % : projets non archivés, tâches actives (une tâche compte ses sous-tâches) ; les plus
/// avancés d'abord. Un carnet sans recharge n'a pas de jauge.
List<BudgetAlert> budgetWatch({
  required List<Project> projects,
  required List<Task> tasks,
  required BudgetUsage usage,
  int threshold = 80,
}) {
  final out = <BudgetAlert>[];
  final open = {for (final p in projects) if (!p.archived && p.deletedAt == null) p.id: p};
  for (final p in open.values) {
    final u = usage.projects[p.id];
    final period = BudgetPeriod.of(p);
    if (period == BudgetPeriod.prepaid) {
      final credit = usage.credits[p.id] ?? 0;
      if (credit > 0) out.add(BudgetAlert(kind: BudgetKind.prepaid, name: p.name, used: u?.seconds ?? 0, budget: credit));
      continue;
    }
    final monthly = period == BudgetPeriod.month;
    final hours = p.budgetHours;
    if (hours != null && hours > 0) {
      out.add(BudgetAlert(kind: BudgetKind.hours, name: p.name, used: u?.seconds ?? 0, budget: hours * 3600, monthly: monthly));
    }
    final amount = p.budgetAmountCents;
    if (amount != null && amount > 0) {
      out.add(BudgetAlert(kind: BudgetKind.amount, name: p.name, used: u?.amountCents ?? 0, budget: amount, monthly: monthly));
    }
  }
  for (final t in tasks) {
    final estimate = t.estimateSeconds;
    final project = open[t.projectId];
    if (estimate == null || estimate <= 0 || project == null || t.status != 'active' || t.deletedAt != null) continue;
    var used = usage.tasks[t.id] ?? 0;
    for (final s in tasks) {
      if (s.parentId == t.id && s.deletedAt == null) used += usage.tasks[s.id] ?? 0;
    }
    out.add(BudgetAlert(kind: BudgetKind.estimate, name: t.name, projectName: project.name, used: used, budget: estimate));
  }
  return out.where((a) => a.used * 100 >= a.budget * threshold).toList()..sort((a, b) => b.percent.compareTo(a.percent));
}

/// Heures à une décimale au plus (« 120 h », « 656,5 h »).
String budgetHours(int seconds, String locale) => '${NumberFormat('#,##0.#', locale).format(seconds / 3600)} h';

/// Montant en unités, sans décimales (« 12 450 € »).
String budgetMoney(int cents, String currency, String locale) => formatMoney((cents / 100).roundToDouble(), currency, locale);

/// « 92 % du budget en heures (184 h sur 200 h) ».
String budgetAlertText(BuildContext context, BudgetAlert a, String currency) {
  final l = context.l10n;
  final locale = context.localeTag;
  String h(int s) => budgetHours(s, locale);
  return switch (a.kind) {
    BudgetKind.hours => (a.monthly ? l.watchHoursMonth : l.watchHours)(a.percent, h(a.used), h(a.budget)),
    BudgetKind.amount => (a.monthly ? l.watchAmountMonth : l.watchAmount)(
        a.percent, budgetMoney(a.used, currency, locale), budgetMoney(a.budget, currency, locale)),
    BudgetKind.prepaid => l.watchPrepaid(a.percent, h(a.used), h(a.budget)),
    BudgetKind.estimate => l.watchEstimate(a.percent, h(a.used), h(a.budget)),
  };
}

/// « À surveiller », en tête de Projets pour les managers ; rien s'il n'y a rien.
class BudgetWatchCard extends StatelessWidget {
  const BudgetWatchCard({super.key, required this.alerts, required this.currency});
  final List<BudgetAlert> alerts;
  final String currency;

  @override
  Widget build(BuildContext context) {
    if (alerts.isEmpty) return const SizedBox.shrink();
    final l = context.l10n;
    final theme = Theme.of(context);
    final warning = AppColors.of(context).warning;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l.watchList, style: theme.textTheme.titleMedium),
          Text(l.watchListHelp, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline)),
          const SizedBox(height: 4),
          for (final a in alerts)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(a.percent >= 100 ? Icons.error_outline : Icons.warning_amber_outlined,
                  color: a.percent >= 100 ? theme.colorScheme.error : warning),
              title: Text(a.projectName == null ? a.name : '${a.projectName} › ${a.name}'),
              subtitle: Text(budgetAlertText(context, a, currency)),
            ),
        ]),
      ),
    );
  }
}
