import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/catalog.dart';
import '../../core/di.dart';
import '../../core/l10n.dart';
import '../../core/session.dart';
import '../../core/task_keys.dart';
import '../../core/text_search.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/teammates.dart' show memberName;
import '../../data/drift/database.dart';
import 'task_dialog.dart';
import 'task_fields.dart';
import 'task_stage.dart';

/// Ordre de la liste des tâches (plans/25-assignation-priorite-echeance.md).
enum TaskSort { recent, priority, due }

/// Tâches de la liste : ouvertes de premier niveau (avec [done], les terminées aussi), d'un projet ou de tous, d'une
/// étape ou de toutes, d'une priorité ou de toutes ; [assigneeId] : celles de cette personne ; [unassigned] : celles
/// de personne ; [tagId] : celles qui portent ce tag (plan 27) ; [late] : celles dont l'échéance est passée. Une
/// recherche porte aussi sur les sous-tâches et les projets archivés, par clé (« CLK-42 », « clk-42 » ou « 42 ») ou
/// par nom, sans accents ; une personne, un tag et « En retard » montrent aussi une sous-tâche retenue pour
/// elle-même, quand sa tâche ne l'est pas. [sort] : les plus récemment travaillées d'abord
/// (puis les plus récentes), par priorité, ou par échéance (les plus proches d'abord, sans échéance à la fin).
List<Task> taskList(
  CatalogController catalog, {
  required String prefix,
  required Map<String, DateTime> lastActivity,
  String query = '',
  String? projectId,
  bool done = false,
  TaskStage? stage,
  TaskPriority? priority,
  String? assigneeId,
  bool unassigned = false,
  String? tagId,
  bool late = false,
  TaskSort sort = TaskSort.recent,
  DateTime? now,
}) {
  final today = now ?? DateTime.now();
  final q = fold(query.trim());
  final number = taskNumber(query, prefix) ?? int.tryParse(query.trim());
  bool matches(Task t) =>
      q.isEmpty || (number != null && t.number == number) || fold(t.name).contains(q) || fold(catalog.taskPath(t.id) ?? '').contains(q);
  bool passes(Task t) =>
      (done || t.status == 'active') &&
      (projectId == null || t.projectId == projectId) &&
      (stage == null || TaskStage.of(t) == stage) &&
      (priority == null || t.priority == priority.value) &&
      (assigneeId == null || t.assigneeId == assigneeId) &&
      (!unassigned || t.assigneeId == null) &&
      (tagId == null || catalog.tagIdsOf(t.id).contains(tagId)) &&
      (!late || dueState(t, today) == DueState.late);
  final personal = assigneeId != null || tagId != null || late;
  bool level(Task t) {
    if (t.parentId == null || q.isNotEmpty) return true;
    final parent = catalog.task(t.parentId);
    return personal && !(parent != null && passes(parent));
  }

  final tasks = catalog.tasks
      .where((t) => passes(t) && level(t))
      .where((t) => _visibleProject(catalog.project(t.projectId), searching: q.isNotEmpty))
      .where(matches)
      .toList();
  // Dernière activité d'une tâche, sous-tâches comprises.
  final last = <String, DateTime>{};
  for (final t in catalog.tasks) {
    final at = lastActivity[t.id];
    if (at == null) continue;
    for (final id in [t.id, ?t.parentId]) {
      if (last[id] == null || at.isAfter(last[id]!)) last[id] = at;
    }
  }
  int byActivity(Task a, Task b) {
    final la = last[a.id], lb = last[b.id];
    if (la != null && lb != null) return lb.compareTo(la);
    if (la != null || lb != null) return la != null ? -1 : 1;
    return (b.number ?? 1 << 30).compareTo(a.number ?? 1 << 30);
  }

  int byPriority(Task a, Task b) => TaskPriority.rank(a).compareTo(TaskPriority.rank(b));
  int byDue(Task a, Task b) {
    final da = a.dueOn, db = b.dueOn;
    if (da == null || db == null) return da == db ? 0 : (da == null ? 1 : -1);
    return da.compareTo(db);
  }

  final order = switch (sort) {
    TaskSort.recent => [byActivity],
    TaskSort.priority => [byPriority, byDue, byActivity],
    TaskSort.due => [byDue, byPriority, byActivity],
  };
  return tasks
    ..sort((a, b) {
      for (final compare in order) {
        final c = compare(a, b);
        if (c != 0) return c;
      }
      return 0;
    });
}

/// Les tâches d'un projet archivé ne viennent que par la recherche ; celles d'un projet absent (supprimé), jamais.
bool _visibleProject(Project? p, {required bool searching}) => p != null && (searching || !p.archived);

/// Liste des tâches de tous les projets (plans/23-fiche-de-tache.md, lot 1) : de quoi suivre le travail sans Jira ni
/// Linear. Entièrement hors ligne.
class TasksPage extends StatefulWidget {
  const TasksPage({super.key});

  @override
  State<TasksPage> createState() => _TasksPageState();
}

class _TasksPageState extends State<TasksPage> {
  String _query = '';
  String? _projectId;
  bool _done = false;
  TaskStage? _stage;
  TaskPriority? _priority;
  // Filtre « Personne » : null (tout le monde), [_me], [_nobody] ou l'identifiant d'un humain du workspace.
  String? _person;
  String? _tagId;
  bool _late = false;
  static const _me = '@me', _nobody = '@nobody';
  TaskSort _sort = TaskSort.recent;
  late final _lastActivity = entriesRepo.watchLastActivity(context.read<SessionController>().workspaceId!);

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final session = context.watch<SessionController>();
    final catalog = context.watch<CatalogController>();
    final locale = context.localeTag;
    return PageScaffold(
      title: l.tasks,
      actions: [
        if (session.canCreateTasks && catalog.activeProjects.isNotEmpty)
          FilledButton.icon(
            icon: const Icon(Icons.add),
            label: Text(l.newTask),
            onPressed: () async {
              final id = await showTaskDialog(context, project: catalog.project(_projectId));
              if (id != null && context.mounted) context.go('/tasks/$id?from=/tasks');
            },
          ),
      ],
      child: Column(children: [
        Container(
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Wrap(spacing: 12, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            SizedBox(
              width: 280,
              child: TextField(
                decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: l.searchTasks),
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            DropdownButton<String?>(
              value: _projectId,
              underline: const SizedBox.shrink(),
              items: [
                DropdownMenuItem(value: null, child: Text(l.allProjects)),
                for (final p in catalog.activeProjects)
                  DropdownMenuItem(value: p.id, child: Row(mainAxisSize: MainAxisSize.min, children: [
                    ColorDot(p.color),
                    const SizedBox(width: 8),
                    Text(p.name),
                  ])),
              ],
              onChanged: (v) => setState(() => _projectId = v),
            ),
            DropdownButton<TaskStage?>(
              value: _stage,
              underline: const SizedBox.shrink(),
              items: [
                DropdownMenuItem(value: null, child: Text(l.allStages)),
                for (final s in [TaskStage.todo, TaskStage.inProgress])
                  DropdownMenuItem(value: s, child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(s.icon, size: 16),
                    const SizedBox(width: 8),
                    Text(s.label(l)),
                  ])),
              ],
              onChanged: (v) => setState(() => _stage = v),
            ),
            DropdownButton<TaskPriority?>(
              value: _priority,
              underline: const SizedBox.shrink(),
              items: [
                DropdownMenuItem(value: null, child: Text(l.allPriorities)),
                for (final p in TaskPriority.values)
                  DropdownMenuItem(value: p, child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(p.icon, size: 16, color: p.color(context)),
                    const SizedBox(width: 8),
                    Text(p.label(l)),
                  ])),
              ],
              onChanged: (v) => setState(() => _priority = v),
            ),
            DropdownButton<String?>(
              value: _person == null || _person == _me || _person == _nobody || catalog.memberOf(_person!) != null
                  ? _person
                  : null,
              underline: const SizedBox.shrink(),
              items: [
                DropdownMenuItem(value: null, child: Text(l.allPeople)),
                DropdownMenuItem(value: _me, child: Text(l.myTasks)),
                DropdownMenuItem(value: _nobody, child: Text(l.unassignedTasks)),
                for (final m in assignables(catalog)) DropdownMenuItem(value: m.userId, child: Text(memberName(m))),
              ],
              onChanged: (v) => setState(() => _person = v),
            ),
            if (catalog.taskTagsInUse.isNotEmpty)
              DropdownButton<String?>(
                value: catalog.tag(_tagId ?? '') == null ? null : _tagId,
                underline: const SizedBox.shrink(),
                items: [
                  DropdownMenuItem(value: null, child: Text(l.allTags)),
                  for (final t in catalog.taskTagsInUse)
                    DropdownMenuItem(value: t.id, child: Row(mainAxisSize: MainAxisSize.min, children: [
                      ColorDot(t.color),
                      const SizedBox(width: 8),
                      Text(t.name),
                    ])),
                ],
                onChanged: (v) => setState(() => _tagId = v),
              ),
            DropdownButton<TaskSort>(
              value: _sort,
              underline: const SizedBox.shrink(),
              items: [
                DropdownMenuItem(value: TaskSort.recent, child: Text(l.sortRecent)),
                DropdownMenuItem(value: TaskSort.priority, child: Text(l.sortByPriority)),
                DropdownMenuItem(value: TaskSort.due, child: Text(l.sortByDue)),
              ],
              onChanged: (v) => setState(() => _sort = v ?? TaskSort.recent),
            ),
            FilterChip(label: Text(l.lateTasks), selected: _late, onSelected: (v) => setState(() => _late = v)),
            FilterChip(label: Text(l.showDoneTasks), selected: _done, onSelected: (v) => setState(() => _done = v)),
          ]),
        ),
        Expanded(
          child: StreamBuilder<Map<String, DateTime>>(
            stream: _lastActivity,
            builder: (context, snap) {
              final last = snap.data ?? const <String, DateTime>{};
              final tasks = taskList(catalog,
                  prefix: taskKeyPrefixOf(session.workspace),
                  lastActivity: last,
                  query: _query,
                  projectId: _projectId,
                  done: _done,
                  stage: _stage,
                  priority: _priority,
                  assigneeId: _person == _me ? session.userId : (_person == _nobody ? null : _person),
                  unassigned: _person == _nobody,
                  tagId: catalog.tag(_tagId ?? '') == null ? null : _tagId,
                  late: _late,
                  sort: _sort);
              if (tasks.isEmpty) {
                final filtered = _query.isNotEmpty ||
                    _projectId != null ||
                    _stage != null ||
                    _priority != null ||
                    _person != null ||
                    _tagId != null ||
                    _late;
                return EmptyState(icon: Icons.task_alt, title: l.noTasks, message: filtered ? null : l.noTasksMessage);
              }
              final outline = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline);
              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                itemCount: tasks.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, i) {
                  final t = tasks[i];
                  final key = taskKey(t, session.workspace);
                  final subtasks = catalog.subtasksOf(t.id).length;
                  final at = [last[t.id], for (final s in catalog.tasks.where((s) => s.parentId == t.id)) last[s.id]]
                      .nonNulls
                      .fold<DateTime?>(null, (a, b) => a == null || b.isAfter(a) ? b : a);
                  final project = catalog.project(t.projectId);
                  return ListTile(
                    leading: Icon(TaskStage.of(t).icon, size: 20),
                    title: Text.rich(
                      TextSpan(children: [
                        if (key != null) TextSpan(text: '$key  ', style: outline),
                        TextSpan(text: catalog.taskPath(t.id)),
                      ]),
                      style: t.status == 'done'
                          ? TextStyle(decoration: TextDecoration.lineThrough, color: theme.colorScheme.outline)
                          : null,
                    ),
                    subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        if (project != null) ...[ColorDot(project.color, size: 8), const SizedBox(width: 6)],
                        Flexible(
                          child: Text(
                            [
                              TaskStage.of(t).label(l),
                              project?.name ?? l.noProject,
                              if (subtasks > 0) l.subtaskCount(subtasks),
                              if (at != null) l.lastActivityOn(DateFormat.yMMMd(locale).format(at.toLocal())),
                            ].join(' · '),
                            style: outline,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ]),
                      if (TaskBadges.any(t, catalog)) ...[const SizedBox(height: 2), TaskBadges(task: t)],
                    ]),
                    onTap: () => context.go('/tasks/${t.id}?from=/tasks'),
                  );
                },
              );
            },
          ),
        ),
      ]),
    );
  }
}
