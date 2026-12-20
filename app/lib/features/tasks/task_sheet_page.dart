import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/catalog.dart';
import '../../core/di.dart';
import '../../core/format.dart';
import '../../core/l10n.dart';
import '../../core/session.dart';
import '../../core/task_keys.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/pickers.dart';
import '../../core/widgets/teammates.dart' show memberName;
import '../../core/widgets/ticket_link.dart';
import '../../data/drift/database.dart';
import '../../data/repositories/catalog_repository.dart' show maxTaskDescription;
import '../../data/repositories/time_entry_repository.dart';
import '../time_entries/entry_dialog.dart';
import 'markdown_text.dart';
import 'task_dialog.dart';
import 'task_fields.dart';
import 'task_stage.dart';
import 'tasks_api.dart';

/// Temps d'une tâche et de ses sous-tâches, d'après les entrées présentes sur l'appareil : total, humains, Claude
/// (agents, plan 10), par personne (le plus de temps d'abord) et par tâche, dernière activité.
class TaskTime {
  const TaskTime({
    this.total = 0,
    this.humans = 0,
    this.agents = 0,
    this.people = const [],
    this.byTask = const {},
    this.last,
  });

  factory TaskTime.of(List<EntryRow> rows, bool Function(String userId) isAgent) {
    var humans = 0, agents = 0;
    final people = <String, int>{};
    final byTask = <String, int>{};
    DateTime? last;
    for (final r in rows) {
      final s = r.seconds;
      if (isAgent(r.entry.userId)) {
        agents += s;
      } else {
        humans += s;
      }
      people[r.entry.userId] = (people[r.entry.userId] ?? 0) + s;
      if (r.entry.taskId case final t?) byTask[t] = (byTask[t] ?? 0) + s;
      if (last == null || r.entry.startAt.isAfter(last)) last = r.entry.startAt;
    }
    final sorted = people.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return TaskTime(
      total: humans + agents,
      humans: humans,
      agents: agents,
      people: [for (final e in sorted) (userId: e.key, seconds: e.value)],
      byTask: byTask,
      last: last,
    );
  }

  final int total;
  final int humans;
  final int agents;
  final List<({String userId, int seconds})> people;
  final Map<String, int> byTask;
  final DateTime? last;
}

/// Fiche d'une tâche (plans/23-fiche-de-tache.md, lots 1 à 3) : chemin, clé, étape, ticket du client, description,
/// temps des humains et de Claude, sous-tâches, nom de branche, entrées récentes, lus dans la base locale ; plans de
/// Claude et commits, en ligne.
class TaskSheetPage extends StatefulWidget {
  const TaskSheetPage({super.key, required this.taskId, this.from});
  final String taskId;

  /// Page d'où l'on vient (retour) ; à défaut, la liste des tâches.
  final String? from;

  @override
  State<TaskSheetPage> createState() => _TaskSheetPageState();
}

class _TaskSheetPageState extends State<TaskSheetPage> {
  static const _recentEntries = 20;

  String? _idsKey;
  Stream<List<EntryRow>>? _entries;
  late Future<List<TaskCommit>> _commits = TasksApi.commits(widget.taskId);
  late Future<TaskPlans> _plans = TasksApi.plans(widget.taskId);

  // Corps en bloc : setState refuse un callback qui renvoie un Future.
  void _reloadPlans() => setState(() {
        _plans = TasksApi.plans(widget.taskId);
      });

  void _reloadCommits() => setState(() {
        _commits = TasksApi.commits(widget.taskId);
      });

  /// Le flux des entrées suit la famille de la tâche (une sous-tâche ajoutée le relance).
  Stream<List<EntryRow>> _entriesOf(String workspaceId, List<String> ids) {
    final key = ids.join(',');
    if (key != _idsKey) {
      _idsKey = key;
      _entries = entriesRepo.watchTaskEntries(workspaceId, ids);
    }
    return _entries!;
  }

  void _back(BuildContext context) => context.go(widget.from ?? '/tasks');

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final session = context.watch<SessionController>();
    final catalog = context.watch<CatalogController>();
    final task = catalog.task(widget.taskId);
    if (task == null) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: IconButton(tooltip: MaterialLocalizations.of(context).backButtonTooltip, icon: const Icon(Icons.arrow_back), onPressed: () => _back(context)),
        ),
        // Lien ouvert juste après la connexion (issue #5) : la tâche est peut-être encore en route.
        Expanded(
            child: session.hasSynced
                ? EmptyState(icon: Icons.task_alt, title: l.taskNotFound, message: l.taskNotFoundMessage)
                : const Center(child: CircularProgressIndicator())),
      ]);
    }
    final subtasks = task.parentId == null ? CatalogController.byStatus(catalog.tasks.where((s) => s.parentId == task.id)) : const <Task>[];
    final ids = [task.id, for (final s in subtasks) s.id];
    return StreamBuilder<List<EntryRow>>(
      stream: _entriesOf(session.workspaceId!, ids),
      builder: (context, snap) {
        final rows = snap.data ?? const <EntryRow>[];
        final time = TaskTime.of(rows, catalog.isAgent);
        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
              _Header(task: task, onBack: () => _back(context)),
              const SizedBox(height: 16),
              _DescriptionCard(task: task),
              _PlansCard(plans: _plans, reload: _reloadPlans, taskId: task.id),
              const SizedBox(height: 12),
              _TimeCard(task: task, time: time),
              if (task.parentId == null) ...[
                const SizedBox(height: 12),
                _SubtasksCard(task: task, subtasks: subtasks, time: time),
              ],
              const SizedBox(height: 12),
              _BranchCard(task: task),
              const SizedBox(height: 12),
              _CommitsCard(
                commits: _commits,
                onRetry: _reloadCommits,
                taskId: task.id,
              ),
              if (rows.isNotEmpty) ...[
                const SizedBox(height: 12),
                _EntriesCard(rows: rows.take(_recentEntries).toList(), task: task, more: rows.length > _recentEntries),
              ],
            ]),
          ),
        );
      },
    );
  }
}

/// Clé, chemin Projet › Tâche, nom, étape, ticket du client, personne assignée, priorité et échéance ; « Modifier la
/// tâche » pour les managers.
class _Header extends StatelessWidget {
  const _Header({required this.task, required this.onBack});
  final Task task;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final session = context.watch<SessionController>();
    final catalog = context.watch<CatalogController>();
    final project = catalog.project(task.projectId);
    final parent = catalog.task(task.parentId);
    final key = taskKey(task, session.workspace);
    final done = task.status == 'done';
    final outline = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.outline);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      IconButton(tooltip: MaterialLocalizations.of(context).backButtonTooltip, icon: const Icon(Icons.arrow_back), onPressed: onBack),
      const SizedBox(width: 4),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            if (key != null)
              ActionChip(
                label: Text(key, style: const TextStyle(fontFamily: monoFont, fontWeight: FontWeight.w600)),
                tooltip: l.copyTaskKey,
                visualDensity: VisualDensity.compact,
                onPressed: () => _copy(context, key),
              )
            else
              Text(l.taskKeyPending, style: outline),
            if (project != null)
              Row(mainAxisSize: MainAxisSize.min, children: [
                ColorDot(project.color),
                const SizedBox(width: 6),
                Text(project.name, style: TextStyle(color: colorFromHex(project.color), fontWeight: FontWeight.w600)),
                if (catalog.client(project.clientId) case final client?) Text(' · ${client.name}', style: outline),
              ]),
            if (parent != null)
              InkWell(
                onTap: () => context.go('/tasks/${parent.id}'),
                child: Text('${parent.name} ›', style: outline?.copyWith(decoration: TextDecoration.underline)),
              ),
          ]),
          const SizedBox(height: 6),
          Text(task.name,
              style: theme.textTheme.headlineSmall?.copyWith(
                  decoration: done ? TextDecoration.lineThrough : null, color: done ? theme.colorScheme.outline : null)),
          const SizedBox(height: 6),
          Wrap(spacing: 12, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            _StageSelector(task: task),
            if (task.ticketKey != null || task.ticketUrl != null)
              Row(mainAxisSize: MainAxisSize.min, children: [
                Text('${l.ticket} : ${task.ticketKey ?? task.ticketUrl}', style: outline),
                TicketLink(task: task),
              ]),
          ]),
          const SizedBox(height: 8),
          _TaskFieldsRow(task: task),
        ]),
      ),
      if (session.isManager)
        IconButton(
          tooltip: l.editTask,
          icon: const Icon(Icons.edit_outlined),
          onPressed: () => showTaskDialog(context, task: task),
        ),
    ]);
  }
}

/// « À faire / En cours / Terminée » (lot 2) : tout membre change l'étape d'une tâche ouverte ; terminer ou rouvrir
/// reste aux managers.
class _StageSelector extends StatelessWidget {
  const _StageSelector({required this.task});
  final Task task;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final manager = context.watch<SessionController>().isManager;
    final current = TaskStage.of(task);
    final editable = TaskStage.values.any((s) => s != current && TaskStage.canSet(task, s, manager: manager));
    return SegmentedButton<TaskStage>(
      showSelectedIcon: false,
      style: const ButtonStyle(visualDensity: VisualDensity.compact),
      segments: [
        for (final s in TaskStage.values)
          ButtonSegment(
            value: s,
            icon: Icon(s.icon, size: 16),
            label: Text(s.label(l)),
            enabled: s == current || TaskStage.canSet(task, s, manager: manager),
          ),
      ],
      selected: {current},
      onSelectionChanged: editable ? (picked) => setTaskStage(task, picked.first) : null,
    );
  }
}

/// Personne assignée, priorité et échéance (plans/25-assignation-priorite-echeance.md) : tout membre les change.
class _TaskFieldsRow extends StatelessWidget {
  const _TaskFieldsRow({required this.task});
  final Task task;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final catalog = context.watch<CatalogController>();
    final member = assigneeOf(task, catalog);
    final priority = TaskPriority.of(task.priority);
    final due = task.dueOn;
    final now = DateTime.now();
    final state = dueState(task, now);
    final dueColor = switch (state) {
      DueState.late => theme.colorScheme.error,
      DueState.today => AppColors.of(context).warning,
      _ => null,
    };
    const density = VisualDensity.compact;
    return Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
      PopupMenuButton<String>(
        tooltip: l.assignee,
        onSelected: (v) => catalogRepo.updateTask(task.id, assigneeId: Value(v.isEmpty ? null : v)),
        itemBuilder: (_) => [
          PopupMenuItem(value: '', child: Text(l.unassigned)),
          for (final m in assignables(catalog, current: task.assigneeId)) PopupMenuItem(value: m.userId, child: Text(memberName(m))),
        ],
        child: Chip(
          visualDensity: density,
          avatar: member == null
              ? const Icon(Icons.person_outline, size: 18)
              : CircleAvatar(child: Text(memberName(member).characters.first.toUpperCase())),
          label: Text(member == null ? l.notAssigned : memberName(member)),
        ),
      ),
      PopupMenuButton<String>(
        tooltip: l.priority,
        onSelected: (v) => catalogRepo.updateTask(task.id, priority: Value(v.isEmpty ? null : v)),
        itemBuilder: (_) => [
          PopupMenuItem(value: '', child: Text(l.noPriority)),
          for (final p in TaskPriority.values)
            PopupMenuItem(
              value: p.value,
              child: Row(children: [Icon(p.icon, size: 18, color: p.color(context)), const SizedBox(width: 8), Text(p.label(l))]),
            ),
        ],
        child: Chip(
          visualDensity: density,
          avatar: Icon(priority?.icon ?? Icons.flag_outlined, size: 18, color: priority?.color(context)),
          label: Text(priority?.label(l) ?? l.noPriority),
        ),
      ),
      InputChip(
        visualDensity: density,
        tooltip: l.dueDate,
        avatar: Icon(Icons.event, size: 18, color: dueColor),
        label: Text(
          due == null
              ? l.noDueDate
              : (state == DueState.late ? l.dueLateOn(dueLabel(due, context.localeTag, now)) : dueLabel(due, context.localeTag, now)),
          style: dueColor == null ? null : TextStyle(color: dueColor),
        ),
        onPressed: () async {
          final d = await pickDueDate(context, due);
          if (d != null) await catalogRepo.updateTask(task.id, dueOn: Value(d));
        },
        onDeleted: due == null ? null : () => catalogRepo.updateTask(task.id, dueOn: const Value(null)),
        deleteButtonTooltipMessage: l.clearDueDate,
      ),
      // Tags (plan 27) : tout membre les pose, les retire, et en crée un en le tapant.
      for (final tag in catalog.tagsOfTask(task.id))
        InputChip(
          visualDensity: density,
          avatar: ColorDot(tag.color),
          label: Text(tag.name),
          onDeleted: () => catalogRepo.setTaskTags(
              task.workspaceId, task.id, catalog.tagIdsOf(task.id).where((id) => id != tag.id)),
          deleteButtonTooltipMessage: l.removeTag,
        ),
      ActionChip(
        visualDensity: density,
        tooltip: l.tags,
        avatar: const Icon(Icons.sell_outlined, size: 18),
        label: Text(l.addTags),
        onPressed: () async {
          final picked = await showTagPicker(context, catalog.tagIdsOf(task.id), canCreate: true);
          if (picked != null) await catalogRepo.setTaskTags(task.workspaceId, task.id, picked);
        },
      ),
    ]);
  }
}

/// Description en Markdown (lot 2), modifiable par tout membre.
class _DescriptionCard extends StatelessWidget {
  const _DescriptionCard({required this.task});
  final Task task;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final text = task.description;
    return _Section(
      title: l.taskDescription,
      trailing: TextButton.icon(
        icon: const Icon(Icons.edit_outlined, size: 18),
        label: Text(text == null ? l.addDescription : l.edit),
        onPressed: () => showDescriptionDialog(context, task),
      ),
      children: [
        if (text == null)
          Text(l.noDescription, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.outline))
        else
          MarkdownText(text),
      ],
    );
  }
}

/// Saisie de la description : Markdown (titres, listes, liens, code), 20 000 caractères au plus.
Future<void> showDescriptionDialog(BuildContext context, Task task) async {
  final l = context.l10n;
  // Comme `promptText` : pas de dispose, le dialogue l'utilise encore pendant son animation de sortie.
  final controller = TextEditingController(text: task.description ?? '');
  final saved = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l.taskDescription),
      content: SizedBox(
        width: 640,
        child: TextField(
          controller: controller,
          autofocus: true,
          minLines: 10,
          maxLines: 20,
          maxLength: maxTaskDescription,
          keyboardType: TextInputType.multiline,
          style: const TextStyle(fontFamily: monoFont, fontSize: 13),
          decoration: InputDecoration(hintText: l.descriptionHint, border: const OutlineInputBorder()),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l.cancel)),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(l.save)),
      ],
    ),
  );
  if (saved == true && controller.text.trim() != (task.description ?? '')) {
    await catalogRepo.updateTask(task.id, description: Value(controller.text));
  }
}

void _copy(BuildContext context, String text) {
  Clipboard.setData(ClipboardData(text: text));
  showSnack(context, context.l10n.copied);
}

/// Carte d'une section de la fiche.
class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children, this.trailing, this.help});
  final String title;
  final String? help;
  final Widget? trailing;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(title, style: theme.textTheme.titleMedium)),
            ?trailing,
          ]),
          if (help != null) ...[
            const SizedBox(height: 2),
            Text(help!, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline)),
          ],
          const SizedBox(height: 8),
          ...children,
        ]),
      ),
    );
  }
}

class _TimeCard extends StatelessWidget {
  const _TimeCard({required this.task, required this.time});
  final Task task;
  final TaskTime time;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final catalog = context.watch<CatalogController>();
    final locale = context.localeTag;
    final estimate = task.estimateSeconds;
    Widget stat(String label, String value, {Color? color}) => Padding(
          padding: const EdgeInsets.only(right: 32, bottom: 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline)),
            Text(value, style: theme.textTheme.titleLarge?.copyWith(color: color)),
          ]),
        );
    return _Section(
      title: l.timeSpent,
      help: l.timeSpentHelp,
      children: [
        if (time.total == 0)
          Text(l.noTimeOnTask, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.outline))
        else ...[
          Wrap(children: [
            stat(l.total, formatHm(time.total)),
            if (time.agents > 0) ...[stat(l.humans, formatHm(time.humans)), stat('Claude', formatHm(time.agents))],
            if (estimate != null && estimate > 0)
              stat(l.estimate, formatHm(estimate),
                  color: time.total >= estimate
                      ? theme.colorScheme.error
                      : (time.total * 10 >= estimate * 8 ? AppColors.of(context).warning : null)),
          ]),
          for (final p in time.people)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(children: [
                Icon(catalog.isAgent(p.userId) ? Icons.smart_toy_outlined : Icons.person_outline,
                    size: 18, color: theme.colorScheme.outline),
                const SizedBox(width: 8),
                Expanded(child: Text(memberName(catalog.memberOf(p.userId)), overflow: TextOverflow.ellipsis)),
                Text(formatHm(p.seconds), style: theme.textTheme.bodyMedium?.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
              ]),
            ),
          if (time.last case final last?) ...[
            const SizedBox(height: 6),
            Text(l.lastActivityOn(DateFormat.yMMMd(locale).format(last.toLocal())),
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline)),
          ],
        ],
      ],
    );
  }
}

class _SubtasksCard extends StatelessWidget {
  const _SubtasksCard({required this.task, required this.subtasks, required this.time});
  final Task task;
  final List<Task> subtasks;
  final TaskTime time;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final session = context.watch<SessionController>();
    return _Section(
      title: l.subtasks,
      trailing: session.canCreateTasks && task.status == 'active'
          ? TextButton.icon(
              icon: const Icon(Icons.add, size: 18),
              label: Text(l.createSubtask),
              onPressed: () async {
                final name = await promptText(context, title: l.newSubtaskIn(task.name), label: l.name);
                if (name != null && name.trim().isNotEmpty) {
                  await catalogRepo.createTask(task.workspaceId, task.projectId, name, parentId: task.id);
                }
              },
            )
          : null,
      children: [
        if (subtasks.isEmpty)
          Text(l.noSubtasks, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.outline)),
        for (final s in subtasks)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(TaskStage.of(s).icon, size: 18),
            title: _TaskTitle(task: s),
            trailing: Text(formatHm(time.byTask[s.id] ?? 0)),
            onTap: () => context.go('/tasks/${s.id}?from=/tasks/${task.id}'),
          ),
      ],
    );
  }
}

/// « CLK-42  Nom », barré si la tâche est terminée.
class _TaskTitle extends StatelessWidget {
  const _TaskTitle({required this.task});
  final Task task;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final session = context.read<SessionController>();
    return Text.rich(
      TextSpan(children: [
        if (taskKey(task, session.workspace) case final key?)
          TextSpan(text: '$key  ', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline)),
        TextSpan(text: task.name),
      ]),
      style: task.status == 'done' ? TextStyle(decoration: TextDecoration.lineThrough, color: theme.colorScheme.outline) : null,
    );
  }
}

class _BranchCard extends StatelessWidget {
  const _BranchCard({required this.task});
  final Task task;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final session = context.watch<SessionController>();
    final branch = branchName(task, session.workspace);
    return _Section(
      title: l.branch,
      help: l.branchHelp,
      children: [
        if (branch == null)
          Text(l.taskKeyPending, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.outline))
        else
          Row(children: [
            Expanded(child: SelectableText(branch, style: const TextStyle(fontFamily: monoFont))),
            IconButton(tooltip: l.copyBranchName, icon: const Icon(Icons.copy, size: 18), onPressed: () => _copy(context, branch)),
          ]),
      ],
    );
  }
}

class _CommitsCard extends StatelessWidget {
  const _CommitsCard({required this.commits, required this.onRetry, required this.taskId});
  final Future<List<TaskCommit>> commits;
  final VoidCallback onRetry;
  final String taskId;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final catalog = context.watch<CatalogController>();
    final locale = context.localeTag;
    final outline = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline);
    return FutureBuilder<List<TaskCommit>>(
      future: commits,
      builder: (context, snap) => _Section(
        title: l.commits,
        help: l.commitsHelp,
        trailing: snap.hasError ? TextButton(onPressed: onRetry, child: Text(l.retry)) : null,
        children: [
          if (snap.connectionState != ConnectionState.done)
            const Align(alignment: Alignment.centerLeft, child: SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2)))
          else if (snap.hasError)
            Text(l.commitsUnavailable, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.outline))
          else if (snap.data!.isEmpty)
            Text(l.noCommits, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.outline))
          else
            for (final c in snap.data!)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Text(c.shortSha, style: const TextStyle(fontFamily: monoFont)),
                title: Text(c.subject.isEmpty ? c.shortSha : c.subject, maxLines: 2, overflow: TextOverflow.ellipsis),
                subtitle: Text(
                    [
                      c.repository,
                      ?c.branch,
                      if (c.at != null) DateFormat.yMMMd(locale).add_Hm().format(c.at!.toLocal()),
                      if (c.authorUserId != null) memberName(catalog.memberOf(c.authorUserId!)),
                      if (c.taskId != taskId) ?catalog.task(c.taskId)?.name,
                    ].join(' · '),
                    style: outline),
                trailing: c.url == null ? null : const Icon(Icons.open_in_new, size: 18),
                onTap: c.url == null
                    ? null
                    : () async {
                        final opened = await launchUrl(Uri.parse(c.url!), mode: LaunchMode.externalApplication, webOnlyWindowName: '_blank')
                            .catchError((_) => false);
                        if (!opened && context.mounted) showSnack(context, l.cannotOpenLink(c.url!));
                      },
              ),
        ],
      ),
    );
  }
}

/// Plans de Claude (lot 3), en ligne : le plus récent déplié. Rien ne s'affiche quand le workspace n'accepte pas les
/// plans et qu'il n'y en a aucun ; hors ligne, la carte ne s'annonce que si le réglage est activé.
class _PlansCard extends StatelessWidget {
  const _PlansCard({required this.plans, required this.reload, required this.taskId});
  final Future<TaskPlans> plans;
  final VoidCallback reload;
  final String taskId;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final accepted = context.select<SessionController, bool>((s) => s.workspace?.agentPlans == true);
    final muted = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.outline);
    return FutureBuilder<TaskPlans>(
      future: plans,
      builder: (context, snap) {
        final data = snap.data;
        final shown = data == null ? accepted : ((data.enabled ?? accepted) || data.plans.isNotEmpty);
        if (!shown) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: _Section(
            title: l.claudePlans,
            help: l.claudePlansHelp,
            trailing: snap.hasError ? TextButton(onPressed: reload, child: Text(l.retry)) : null,
            children: [
              if (snap.connectionState != ConnectionState.done)
                const Align(alignment: Alignment.centerLeft, child: SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2)))
              else if (snap.hasError)
                Text(l.plansUnavailable, style: muted)
              else if (data!.plans.isEmpty)
                Text(l.noPlans, style: muted)
              else
                for (final (i, plan) in data.plans.indexed)
                  _PlanTile(plan: plan, expanded: i == 0, taskId: taskId, onDeleted: reload),
            ],
          ),
        );
      },
    );
  }
}

class _PlanTile extends StatelessWidget {
  const _PlanTile({required this.plan, required this.expanded, required this.taskId, required this.onDeleted});
  final TaskPlan plan;
  final bool expanded;
  final String taskId;
  final VoidCallback onDeleted;

  Future<void> _delete(BuildContext context) async {
    final l = context.l10n;
    if (!await confirm(context, title: l.deletePlanTitle, message: l.deletePlanMessage)) return;
    try {
      await TasksApi.deletePlan(plan.id);
      onDeleted();
    } catch (_) {
      if (context.mounted) showSnack(context, l.planDeleteFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final catalog = context.watch<CatalogController>();
    final outline = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline);
    return ExpansionTile(
      key: PageStorageKey('plan-${plan.id}'),
      initiallyExpanded: expanded,
      tilePadding: EdgeInsets.zero,
      childrenPadding: const EdgeInsets.only(bottom: 8),
      shape: const Border(),
      collapsedShape: const Border(),
      expandedAlignment: Alignment.topLeft,
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      leading: const Icon(Icons.description_outlined),
      title: Text(plan.title ?? plan.fileName),
      subtitle: Text(
          [
            DateFormat.yMMMd(context.localeTag).add_Hm().format(plan.savedAt.toLocal()),
            memberName(catalog.memberOf(plan.pilotUserId)),
            if (plan.title != null) plan.fileName,
            if (plan.taskId != taskId) ?catalog.task(plan.taskId)?.name,
          ].join(' · '),
          style: outline),
      children: [
        MarkdownText(plan.content),
        const SizedBox(height: 8),
        Wrap(spacing: 8, children: [
          TextButton.icon(
            icon: const Icon(Icons.copy, size: 18),
            label: Text(l.copy),
            onPressed: () => _copy(context, plan.content),
          ),
          if (plan.canDelete)
            TextButton.icon(
              icon: const Icon(Icons.delete_outline, size: 18),
              label: Text(l.delete),
              style: TextButton.styleFrom(foregroundColor: theme.colorScheme.error),
              onPressed: () => _delete(context),
            ),
        ]),
      ],
    );
  }
}

class _EntriesCard extends StatelessWidget {
  const _EntriesCard({required this.rows, required this.task, required this.more});
  final List<EntryRow> rows;
  final Task task;
  final bool more;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final catalog = context.watch<CatalogController>();
    final locale = context.localeTag;
    final outline = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline);
    return _Section(
      title: l.recentEntries,
      help: more ? l.recentEntriesHelp(rows.length) : null,
      children: [
        for (final r in rows)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(catalog.isAgent(r.entry.userId) ? Icons.smart_toy_outlined : Icons.person_outline, size: 18),
            title: Text(
                r.entry.description.isNotEmpty
                    ? r.entry.description
                    : (r.entry.taskId == task.id ? task.name : (catalog.task(r.entry.taskId)?.name ?? task.name)),
                maxLines: 1,
                overflow: TextOverflow.ellipsis),
            subtitle: Text(
                [
                  DateFormat.yMMMd(locale).format(r.entry.startAt.toLocal()),
                  memberName(catalog.memberOf(r.entry.userId)),
                  if (r.entry.taskId != task.id) ?catalog.task(r.entry.taskId)?.name,
                ].join(' · '),
                style: outline),
            trailing: r.entry.endAt == null ? ElapsedText(r.entry.startAt) : Text(formatHm(r.seconds)),
            onTap: () => showEntryDialog(context, entry: r.entry, tagIds: r.tagIds),
          ),
      ],
    );
  }
}
