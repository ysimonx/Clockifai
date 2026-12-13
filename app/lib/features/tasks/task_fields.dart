import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:provider/provider.dart';

import '../../core/catalog.dart';
import '../../core/format.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart' show ColorDot;
import '../../core/widgets/teammates.dart' show memberName;
import '../../data/drift/database.dart';

/// Priorité d'une tâche (plans/25-assignation-priorite-echeance.md), de la plus pressante à la moins pressante ;
/// nulle : sans priorité, rangée après Basse.
enum TaskPriority {
  urgent('urgent'),
  high('high'),
  medium('medium'),
  low('low');

  const TaskPriority(this.value);
  final String value;

  static TaskPriority? of(String? value) => values.where((p) => p.value == value).firstOrNull;

  /// Rang pour les tris : Urgente 0 … Basse 3, sans priorité 4.
  static int rank(Task t) => of(t.priority)?.index ?? values.length;

  String label(AppLocalizations l) => switch (this) {
        urgent => l.priorityUrgent,
        high => l.priorityHigh,
        medium => l.priorityMedium,
        low => l.priorityLow,
      };

  IconData get icon => switch (this) {
        urgent => Icons.priority_high,
        high => Icons.keyboard_double_arrow_up,
        medium => Icons.keyboard_arrow_up,
        low => Icons.keyboard_arrow_down,
      };

  Color color(BuildContext context) => switch (this) {
        urgent => Theme.of(context).colorScheme.error,
        high => AppColors.of(context).warning,
        medium || low => Theme.of(context).colorScheme.outline,
      };
}

/// Échéance d'une tâche ouverte, d'après le jour de l'appareil.
enum DueState { late, today, upcoming }

/// Nul sans échéance, ou pour une tâche terminée. `due_on` est un texte `yyyy-MM-dd` : l'ordre des textes est celui
/// des jours.
DueState? dueState(Task t, DateTime now) {
  final due = t.dueOn;
  if (due == null || t.status == 'done') return null;
  final c = due.compareTo(dayKey(now));
  return c < 0 ? DueState.late : (c == 0 ? DueState.today : DueState.upcoming);
}

/// « 12 déc. », avec l'année si ce n'est pas l'année en cours.
String dueLabel(String dueOn, String locale, DateTime now) {
  final d = parseDay(dueOn);
  return (d.year == now.year ? DateFormat.MMMd(locale) : DateFormat.yMMMd(locale)).format(d);
}

/// Personne assignée affichable : un membre connu de l'appareil, jamais un agent.
WorkspaceMember? assigneeOf(Task t, CatalogController catalog) {
  final m = t.assigneeId == null ? null : catalog.memberOf(t.assigneeId!);
  return m == null || m.kind == 'agent' ? null : m;
}

/// Humains qu'on peut assigner : les actifs, plus [current] s'il ne l'est plus (pour l'afficher).
List<WorkspaceMember> assignables(CatalogController catalog, {String? current}) {
  final people = catalog.humans.where((m) => m.status == 'active' || m.userId == current).toList()
    ..sort((a, b) => memberName(a).toLowerCase().compareTo(memberName(b).toLowerCase()));
  return people;
}

/// Pastilles d'une tâche : priorité, échéance (rouge en retard), personne assignée ([assignee] : false là où elle va
/// de soi, comme « Mes tâches dues »). Rien si la tâche n'en a aucune.
class TaskBadges extends StatelessWidget {
  const TaskBadges({super.key, required this.task, this.assignee = true});
  final Task task;
  final bool assignee;

  /// Vrai si [TaskBadges] affiche quelque chose pour [t].
  static bool any(Task t, CatalogController catalog, {bool assignee = true}) =>
      TaskPriority.of(t.priority) != null ||
      t.dueOn != null ||
      (assignee && assigneeOf(t, catalog) != null) ||
      catalog.tagsOfTask(t.id).isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final catalog = context.watch<CatalogController>();
    final now = DateTime.now();
    final small = theme.textTheme.bodySmall;
    final outline = theme.colorScheme.outline;
    final priority = TaskPriority.of(task.priority);
    final due = task.dueOn;
    final state = dueState(task, now);
    final member = assignee ? assigneeOf(task, catalog) : null;
    Widget badge(IconData icon, String text, Color color, String tooltip) => Tooltip(
          message: tooltip,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 3),
            Text(text, style: small?.copyWith(color: color)),
          ]),
        );
    final children = [
      if (priority != null) badge(priority.icon, priority.label(l), priority.color(context), '${l.priority} : ${priority.label(l)}'),
      if (due != null)
        badge(
          Icons.event,
          state == DueState.late ? l.dueLateOn(dueLabel(due, context.localeTag, now)) : dueLabel(due, context.localeTag, now),
          switch (state) {
            DueState.late => theme.colorScheme.error,
            DueState.today => AppColors.of(context).warning,
            _ => outline,
          },
          '${l.dueDate} : ${DateFormat.yMMMMd(context.localeTag).format(parseDay(due))}',
        ),
      if (member != null)
        Tooltip(
          message: l.assignedTo(memberName(member)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            CircleAvatar(
              radius: 8,
              child: Text(memberName(member).characters.first.toUpperCase(), style: const TextStyle(fontSize: 9)),
            ),
            const SizedBox(width: 4),
            Text(memberName(member), style: small?.copyWith(color: outline)),
          ]),
        ),
      for (final tag in catalog.tagsOfTask(task.id)) TagLabel(tag),
    ];
    if (children.isEmpty) return const SizedBox.shrink();
    return Wrap(spacing: 12, runSpacing: 2, crossAxisAlignment: WrapCrossAlignment.center, children: children);
  }
}

/// Tag d'une tâche (plans/27-etiquettes-des-taches.md) : pastille de sa couleur et son nom, atténué s'il est archivé.
class TagLabel extends StatelessWidget {
  const TagLabel(this.tag, {super.key});
  final Tag tag;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Opacity(
      opacity: tag.archived ? 0.6 : 1,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        ColorDot(tag.color, size: 8),
        const SizedBox(width: 4),
        Text(tag.name, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline)),
      ]),
    );
  }
}

/// Choisit une échéance (`yyyy-MM-dd`) ; nul si le calendrier est fermé sans choix.
Future<String?> pickDueDate(BuildContext context, String? current) async {
  final d = await showDatePicker(
    context: context,
    firstDate: DateTime(2020),
    lastDate: DateTime(2100),
    initialDate: current == null ? DateTime.now() : parseDay(current),
    helpText: context.l10n.dueDate,
  );
  return d == null ? null : dayKey(d);
}
