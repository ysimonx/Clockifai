import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/catalog.dart';
import '../../core/l10n.dart';
import '../../core/session.dart';
import '../../core/task_keys.dart';
import '../../data/drift/database.dart';
import '../tasks/task_fields.dart';

/// Tâches ouvertes assignées à [userId], en retard ou dues le jour de [now] (plans/25-assignation-priorite-echeance.md),
/// sous-tâches comprises : les plus anciennes échéances d'abord, puis par priorité. Celles d'un projet absent ou
/// archivé ne comptent pas.
List<Task> dueTasks(CatalogController catalog, String userId, DateTime now) {
  bool due(Task t) => switch (dueState(t, now)) {
        DueState.late || DueState.today => true,
        _ => false,
      };
  return catalog.tasks
      .where((t) => t.assigneeId == userId && due(t) && catalog.project(t.projectId)?.archived == false)
      .toList()
    ..sort((a, b) {
      final c = a.dueOn!.compareTo(b.dueOn!);
      return c != 0 ? c : TaskPriority.rank(a).compareTo(TaskPriority.rank(b));
    });
}

/// Carte « Mes tâches dues » d'Aujourd'hui : une ligne par tâche, qui ouvre sa fiche.
class DueTasksCard extends StatelessWidget {
  const DueTasksCard({super.key, required this.tasks});
  final List<Task> tasks;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final catalog = context.watch<CatalogController>();
    final workspace = context.watch<SessionController>().workspace;
    final outline = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l.dueTasksTitle.toUpperCase(),
              style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.outline, letterSpacing: 0.6)),
          const SizedBox(height: 2),
          Text(l.dueTasksHelp, style: outline),
          const SizedBox(height: 4),
          for (final t in tasks)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text.rich(TextSpan(children: [
                if (taskKey(t, workspace) case final key?) TextSpan(text: '$key  ', style: outline),
                TextSpan(text: catalog.taskPath(t.id) ?? t.name),
              ])),
              subtitle: TaskBadges(task: t, assignee: false),
              onTap: () => context.go('/tasks/${t.id}?from=/today'),
            ),
        ]),
      ),
    );
  }
}
