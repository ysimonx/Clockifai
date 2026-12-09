import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:provider/provider.dart';

import '../../core/billing_time.dart' show DurationRule;
import '../../core/catalog.dart';
import '../../core/di.dart';
import '../../core/format.dart';
import '../../core/l10n.dart';
import '../../core/session.dart';
import '../../core/task_keys.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/pickers.dart';
import '../../core/widgets/rate_change.dart';
import '../../core/widgets/ticket_link.dart';
import '../../data/drift/database.dart';
import '../presence/presence_log.dart' show Site;
import '../presence/presence_settings.dart';
import '../tasks/task_dialog.dart';
import '../tasks/task_fields.dart';
import '../tasks/task_stage.dart';
import 'budget_watch.dart';

class ProjectsPage extends StatefulWidget {
  const ProjectsPage({super.key});

  @override
  State<ProjectsPage> createState() => _ProjectsPageState();
}

class _ProjectsPageState extends State<ProjectsPage> {
  String _query = '';
  bool _showArchived = false;

  // Consommation des budgets (plans/24-suivi-de-budget.md) : flux gardés d'une construction à l'autre, calcul refait
  // seulement quand les entrées, les recharges, le référentiel, la règle ou le mois changent.
  String? _streamsFor;
  Stream<List<TimeEntry>> _entries = const Stream.empty();
  Stream<List<BudgetCredit>> _credits = const Stream.empty();
  Object? _usageKey;
  BudgetUsage _usage = BudgetUsage.empty;

  void _bind(SessionController session) {
    final userId = session.isManager ? null : session.userId;
    final key = '${session.workspaceId}/$userId';
    if (key == _streamsFor) return;
    _streamsFor = key;
    _entries = entriesRepo.watchBudgetEntries(session.workspaceId!, userId: userId);
    // Les recharges ne descendent que chez les managers (flux `team_data`).
    _credits = session.isManager ? modulesRepo.watchBudgetCredits(session.workspaceId!) : Stream.value(const []);
  }

  BudgetUsage _usageOf(List<TimeEntry> entries, List<BudgetCredit> credits, CatalogController catalog, DurationRule rule) {
    final now = DateTime.now();
    final key = (entries, credits, catalog.projects, catalog.members, rule.minutes, rule.minimum, now.year, now.month);
    if (key != _usageKey) {
      _usageKey = key;
      _usage = budgetUsage(
          entries: entries,
          credits: credits,
          projects: catalog.projects,
          memberRate: (u) => catalog.memberOf(u)?.hourlyRateCents,
          rule: rule,
          now: now);
    }
    return _usage;
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final session = context.watch<SessionController>();
    final catalog = context.watch<CatalogController>();
    _bind(session);
    final q = _query.toLowerCase();
    final projects = catalog.projects
        .where((p) => _showArchived || !p.archived)
        .where((p) => q.isEmpty || p.name.toLowerCase().contains(q) || (catalog.client(p.clientId)?.name.toLowerCase().contains(q) ?? false))
        .toList();

    return PageScaffold(
      title: l.projects,
      actions: [
        if (session.isManager)
          FilledButton.icon(onPressed: () => showProjectDialog(context), icon: const Icon(Icons.add), label: Text(l.newProject)),
      ],
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(children: [
            Expanded(
              child: TextField(
                decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: l.search),
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            const SizedBox(width: 12),
            FilterChip(label: Text(l.showArchived), selected: _showArchived, onSelected: (v) => setState(() => _showArchived = v)),
          ]),
        ),
        Expanded(
          child: StreamBuilder<List<BudgetCredit>>(
            stream: _credits,
            builder: (context, credits) => StreamBuilder<List<TimeEntry>>(
              stream: _entries,
              builder: (context, snap) {
                final usage = snap.hasData
                    ? _usageOf(snap.data!, credits.data ?? const [], catalog, DurationRule.of(session.workspace!))
                    : BudgetUsage.empty;
                if (projects.isEmpty) {
                  return EmptyState(icon: Icons.folder_outlined, title: l.noProjects, message: session.isManager ? l.noProjectsMessage : null);
                }
                // Managers : ce qui approche ou dépasse son budget, en tête (plan 18, lot 2).
                final watch = !session.isManager || !snap.hasData || !credits.hasData
                    ? const <BudgetAlert>[]
                    : budgetWatch(projects: catalog.projects, tasks: catalog.tasks, usage: usage);
                final head = watch.isEmpty ? 0 : 1;
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  itemCount: projects.length + head,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, i) => i < head
                      ? BudgetWatchCard(alerts: watch, currency: session.workspace!.currency)
                      : _ProjectTile(project: projects[i - head], usage: usage),
                );
              },
            ),
          ),
        ),
      ]),
    );
  }
}

class _ProjectTile extends StatelessWidget {
  const _ProjectTile({required this.project, required this.usage});
  final Project project;

  /// Consommation de tous les projets ; temps par tâche sans ses sous-tâches.
  final BudgetUsage usage;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final session = context.read<SessionController>();
    final catalog = context.watch<CatalogController>();
    final client = catalog.client(project.clientId);
    // Suivi : tout le temps du projet ; jauges : le temps facturable retenu, du mois pour un forfait, le solde pour un
    // carnet (plans/24-suivi-de-budget.md).
    final trackedSeconds = usage.tracked[project.id] ?? 0;
    final period = BudgetPeriod.of(project);
    final monthly = period == BudgetPeriod.month;
    final prepaid = period == BudgetPeriod.prepaid;
    final usedSeconds = usage.projects[project.id]?.seconds ?? 0;
    final budget = prepaid ? null : project.budgetHours;
    final progress = budget == null || budget == 0 ? null : usedSeconds / (budget * 3600);
    final budgetAmount = prepaid ? null : project.budgetAmountCents;
    final amountProgress =
        budgetAmount == null || budgetAmount == 0 ? null : (usage.projects[project.id]?.amountCents ?? 0) / budgetAmount;
    final bought = usage.credits[project.id] ?? 0;
    final currency = session.workspace!.currency;
    final locale = context.localeTag;
    String hours(int s) => budgetHours(s, locale);
    // Temps d'une tâche, sous-tâches comprises.
    int taskUsed(Task t) =>
        (usage.tasks[t.id] ?? 0) + catalog.tasks.where((s) => s.parentId == t.id).fold(0, (n, s) => n + (usage.tasks[s.id] ?? 0));
    Widget gauge(double value, String label) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SizedBox(height: 6),
          LinearProgressIndicator(
            value: value.clamp(0, 1).toDouble(),
            color: value >= 1 ? theme.colorScheme.error : (value >= 0.8 ? AppColors.of(context).warning : colorFromHex(project.color)),
            backgroundColor: theme.colorScheme.surfaceContainerHighest,
          ),
          Text(label, style: theme.textTheme.bodySmall),
        ]);
    // Tâches de premier niveau, chacune suivie de ses sous-tâches (plans/16-sous-taches.md) ; les terminées sont
    // repliées à la fin (plans/20-cloture-des-taches.md), une tâche terminée avec toutes ses sous-tâches.
    final tasks = catalog.tasks.where((t) => t.projectId == project.id && t.parentId == null).toList();
    bool done(Task t) => t.status == 'done';
    List<Task> subtasks(Task t) => catalog.tasks.where((s) => s.parentId == t.id).toList();
    final open = tasks.where((t) => !done(t)).toList();
    final closed = tasks.where(done).toList();
    // Sous-tâches terminées d'une tâche ouverte : repliées aussi, sous leur chemin « Tâche › Sous-tâche ».
    final closedSubtasks = [for (final t in open) ...subtasks(t).where(done)];

    // Une ligne ouvre la fiche de la tâche (plans/23-fiche-de-tache.md) ; le retour ramène ici.
    Widget taskTile(Task t, {required bool sub, String? title}) => ListTile(
          dense: true,
          onTap: () => context.go('/tasks/${t.id}?from=/projects'),
          contentPadding: EdgeInsets.only(left: sub ? 40 : 16, right: 8),
          leading: Icon(
              sub ? Icons.subdirectory_arrow_right : TaskStage.of(t).icon,
              size: 18,
              color: sub ? theme.colorScheme.outline : null),
          title: Text.rich(
              TextSpan(children: [
                // Clé « CLK-42 » (plans/04-tickets.md, lot 0), dès que le serveur a numéroté la tâche.
                if (taskKey(t, session.workspace) case final key?)
                  TextSpan(text: '$key  ', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline)),
                TextSpan(text: title ?? t.name),
              ]),
              style: t.status == 'done' ? TextStyle(decoration: TextDecoration.lineThrough, color: theme.colorScheme.outline) : null),
          // Estimation consommée, puis priorité, échéance et personne assignée (plans/25-assignation-priorite-echeance.md).
          subtitle: (t.estimateSeconds ?? 0) <= 0 && !TaskBadges.any(t, catalog)
              ? null
              : Wrap(spacing: 12, runSpacing: 2, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  if ((t.estimateSeconds ?? 0) > 0)
                    Text(l.estimateUsed(hours(taskUsed(t)), hours(t.estimateSeconds!)),
                        style: theme.textTheme.bodySmall?.copyWith(
                            color: taskUsed(t) >= t.estimateSeconds!
                                ? theme.colorScheme.error
                                : (taskUsed(t) * 10 >= t.estimateSeconds! * 8 ? AppColors.of(context).warning : null))),
                  TaskBadges(task: t),
                ]),
          trailing: session.isManager
              ? Row(mainAxisSize: MainAxisSize.min, children: [
                  TicketLink(task: t),
                  if (t.parentId == null)
                    IconButton(
                      tooltip: l.createSubtask,
                      icon: const Icon(Icons.subdirectory_arrow_right),
                      onPressed: () async {
                        final name = await promptText(context, title: l.newSubtaskIn(t.name), label: l.name);
                        if (name != null && name.trim().isNotEmpty) {
                          await catalogRepo.createTask(project.workspaceId, project.id, name, parentId: t.id);
                        }
                      },
                    ),
                  IconButton(
                    tooltip: t.status == 'done' ? l.reopen : l.markDone,
                    icon: Icon(t.status == 'done' ? Icons.undo : Icons.done),
                    onPressed: () => done(t) ? catalogRepo.reopenTask(t.id) : catalogRepo.updateTask(t.id, status: 'done'),
                  ),
                  IconButton(
                    tooltip: l.editTask,
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => showTaskDialog(context, project: project, task: t),
                  ),
                  IconButton(
                    tooltip: l.delete,
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () async {
                      final before = await catalogRepo.deleteTask(t.id);
                      if (context.mounted) showUndo(context, l.taskDeleted(t.name), () => catalogRepo.restoreTasks(before));
                    },
                  ),
                ])
              : TicketLink(task: t),
        );

    return Card(
      child: ExpansionTile(
        shape: const Border(),
        leading: ColorDot(project.color, size: 14),
        title: Row(children: [
          Flexible(child: Text(project.name, style: TextStyle(fontWeight: FontWeight.w600, color: project.archived ? theme.colorScheme.outline : null))),
          if (project.archived) ...[const SizedBox(width: 8), Chip(label: Text(l.archived), visualDensity: VisualDensity.compact)],
          if (!project.isPublic) ...[const SizedBox(width: 8), Icon(Icons.lock_outline, size: 16, color: theme.colorScheme.outline)],
        ]),
        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text([
            client?.name ?? l.noClient,
            '${l.tracked}: ${formatDecimalHours(trackedSeconds, context.localeTag)} h',
            if (project.hourlyRateCents != null) formatMoney(project.hourlyRateCents! / 100, currency, context.localeTag) + l.perHour,
          ].join(' · ')),
          if (progress != null) gauge(progress, (monthly ? l.budgetMonthUsed : l.budgetUsed)((progress * 100).floor(), budget!)),
          if (amountProgress != null)
            gauge(amountProgress,
                (monthly ? l.budgetMonthAmountUsed : l.budgetAmountUsed)((amountProgress * 100).floor(), budgetMoney(budgetAmount!, currency, locale))),
          // Les recharges ne descendent que chez les managers.
          if (prepaid && session.isManager)
            bought > 0
                ? gauge(
                    usedSeconds / bought,
                    usedSeconds > bought
                        ? l.prepaidOver(hours(usedSeconds - bought), hours(usedSeconds), hours(bought))
                        : l.prepaidLeft(hours(usedSeconds), hours(bought), hours(bought - usedSeconds)))
                : Text(l.prepaidEmpty, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline)),
        ]),
        trailing: session.isManager
            ? PopupMenuButton<String>(
                onSelected: (v) async {
                  switch (v) {
                    case 'edit':
                      await showProjectDialog(context, project: project);
                    case 'task':
                      await showTaskDialog(context, project: project);
                    case 'archive':
                      await catalogRepo.updateProject(project.id, ProjectsCompanion(archived: Value(!project.archived)));
                    case 'delete':
                      await catalogRepo.deleteProject(project.id);
                      if (context.mounted) showUndo(context, l.projectDeleted(project.name), () => catalogRepo.restoreProject(project));
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(value: 'edit', child: Text(l.edit)),
                  PopupMenuItem(value: 'task', child: Text(l.addTask)),
                  PopupMenuItem(value: 'archive', child: Text(project.archived ? l.restore : l.archive)),
                  PopupMenuItem(value: 'delete', child: Text(l.delete)),
                ],
              )
            : null,
        children: [
          if (tasks.isEmpty)
            ListTile(dense: true, title: Text(l.noTasks, style: TextStyle(color: theme.colorScheme.outline))),
          for (final t in open) ...[
            taskTile(t, sub: false),
            for (final s in subtasks(t).where((s) => !done(s))) taskTile(s, sub: true),
          ],
          if (closed.isNotEmpty || closedSubtasks.isNotEmpty)
            ExpansionTile(
              shape: const Border(),
              dense: true,
              tilePadding: const EdgeInsets.only(left: 16, right: 8),
              leading: Icon(Icons.check_circle_outline, size: 18, color: theme.colorScheme.outline),
              title: Text(l.doneTasks(closed.length + closedSubtasks.length),
                  style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.outline)),
              children: [
                for (final t in closed) ...[
                  taskTile(t, sub: false),
                  for (final s in subtasks(t)) taskTile(s, sub: true),
                ],
                for (final s in closedSubtasks) taskTile(s, sub: false, title: catalog.taskPath(s.id)),
              ],
            ),
        ],
      ),
    );
  }
}

Future<void> showProjectDialog(BuildContext context, {Project? project}) =>
    showDialog<void>(context: context, builder: (_) => _ProjectDialog(project: project));

class _ProjectDialog extends StatefulWidget {
  const _ProjectDialog({this.project});
  final Project? project;

  @override
  State<_ProjectDialog> createState() => _ProjectDialogState();
}

class _ProjectDialogState extends State<_ProjectDialog> {
  late final _name = TextEditingController(text: widget.project?.name ?? '');
  late final _rate = TextEditingController(text: centsToText(widget.project?.hourlyRateCents));
  late final _budget = TextEditingController(text: widget.project?.budgetHours?.toString() ?? '');
  late final _budgetAmount =
      TextEditingController(text: widget.project?.budgetAmountCents == null ? '' : '${widget.project!.budgetAmountCents! ~/ 100}');
  late final _note = TextEditingController(text: widget.project?.note ?? '');
  // Chantier (plan 13, lot 13) : position et rayon, pour la présence détectée par le téléphone.
  late final _site = TextEditingController(
      text: widget.project?.siteLat == null ? '' : formatSite(widget.project!.siteLat!, widget.project!.siteLng!));
  late final _radius = TextEditingController(text: '${widget.project?.siteRadius ?? Site.defaultRadius}');
  late String? _clientId = widget.project?.clientId;
  late String _color = widget.project?.color ?? projectPalette[DateTime.now().millisecond % projectPalette.length];
  late bool _billable = widget.project?.billableDefault ?? true;
  late bool _public = widget.project?.isPublic ?? true;
  /// Temps des agents Claude sur ce projet : nul = comme le workspace (plan 10, D16).
  late bool? _agentBillable = widget.project?.agentBillable;
  /// Facturé par ticket (plans/19-tickets-clients.md) : Claude Code demande le ticket du client à chaque session.
  late bool _billedByTicket = widget.project?.billedByTicket ?? false;
  /// Mode du budget et recharges du carnet (plans/24-suivi-de-budget.md) : les recharges ajoutées ou retirées ne sont
  /// écrites qu'à l'enregistrement du projet.
  late BudgetPeriod _period = widget.project == null ? BudgetPeriod.total : BudgetPeriod.of(widget.project!);
  late final Stream<List<BudgetCredit>> _credits = widget.project == null
      ? Stream.value(const [])
      : modulesRepo.watchBudgetCredits(widget.project!.workspaceId, projectId: widget.project!.id);
  final _newCredits = <_Credit>[];
  final _removedCredits = <String>{};

  @override
  void dispose() {
    _name.dispose();
    _rate.dispose();
    _budget.dispose();
    _budgetAmount.dispose();
    _note.dispose();
    _site.dispose();
    _radius.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) return;
    final site = parseSite(_site.text);
    if (_site.text.trim().isNotEmpty && site == null) return;
    final radius = (int.tryParse(_radius.text.trim()) ?? Site.defaultRadius).clamp(30, 5000);
    final ws = context.read<SessionController>().workspaceId!;
    final data = ProjectsCompanion(
      name: Value(_name.text.trim()),
      clientId: Value(_clientId),
      color: Value(_color),
      billableDefault: Value(_billable),
      isPublic: Value(_public),
      agentBillable: Value(_agentBillable),
      billedByTicket: Value(_billedByTicket),
      budgetPeriod: Value(_period.name),
      hourlyRateCents: Value(textToCents(_rate.text)),
      budgetHours: Value(int.tryParse(_budget.text.trim())),
      budgetAmountCents: Value(textToCents(_budgetAmount.text)),
      note: Value(_note.text.trim().isEmpty ? null : _note.text.trim()),
      siteLat: Value(site?.$1),
      siteLng: Value(site?.$2),
      siteRadius: Value(site == null ? null : radius),
    );
    final String projectId;
    if (widget.project == null) {
      projectId = await catalogRepo.createProject(ws, data);
    } else {
      final project = widget.project!;
      projectId = project.id;
      await catalogRepo.updateProject(project.id, data);
      final rate = data.hourlyRateCents.value;
      if (rate != project.hourlyRateCents && mounted) {
        final catalog = context.read<CatalogController>();
        await offerRateChange(context,
            projectId: project.id, rateFor: (e) => rate ?? catalog.memberOf(e.userId)?.hourlyRateCents);
      }
    }
    for (final id in _removedCredits) {
      await modulesRepo.deleteBudgetCredit(id);
    }
    for (final c in _newCredits) {
      await modulesRepo.addBudgetCredit(ws, projectId, day: c.day, seconds: c.seconds, amountCents: c.amountCents, note: c.note);
    }
    if (mounted) Navigator.pop(context);
  }

  Future<void> _addCredit() async {
    final credit = await showDialog<_Credit>(context: context, builder: (_) => const _CreditDialog());
    if (credit != null) setState(() => _newCredits.add(credit));
  }

  /// Recharges du carnet : celles déjà enregistrées, puis les nouvelles ; leur total.
  Widget _creditsEditor(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final locale = context.localeTag;
    final currency = context.read<SessionController>().workspace!.currency;
    Widget tile(DateTime day, int seconds, int? amountCents, String? note, VoidCallback onDelete) => ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: Text([
            DateFormat.yMMMd(locale).format(day),
            budgetHours(seconds, locale),
            if (amountCents != null) formatMoney(amountCents / 100, currency, locale),
          ].join(' · ')),
          subtitle: note == null ? null : Text(note),
          trailing: IconButton(tooltip: l.delete, icon: const Icon(Icons.delete_outline), onPressed: onDelete),
        );
    return StreamBuilder<List<BudgetCredit>>(
      stream: _credits,
      builder: (context, snap) {
        final saved = [for (final c in snap.data ?? const <BudgetCredit>[]) if (!_removedCredits.contains(c.id)) c];
        final total = saved.fold<int>(0, (n, c) => n + c.seconds) + _newCredits.fold<int>(0, (n, c) => n + c.seconds);
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(l.budgetCredits, style: theme.textTheme.labelLarge)),
            if (total > 0) Text(l.budgetCreditsTotal(budgetHours(total, locale)), style: theme.textTheme.bodySmall),
          ]),
          if (saved.isEmpty && _newCredits.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(l.noBudgetCredits, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline)),
            ),
          for (final c in saved)
            tile(parseDay(c.creditedOn), c.seconds, c.amountCents, c.note, () => setState(() => _removedCredits.add(c.id))),
          for (final c in _newCredits) tile(c.day, c.seconds, c.amountCents, c.note, () => setState(() => _newCredits.remove(c))),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(onPressed: _addCredit, icon: const Icon(Icons.add), label: Text(l.addBudgetCredit)),
          ),
        ]);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final catalog = context.watch<CatalogController>();
    final session = context.read<SessionController>();
    return AlertDialog(
      title: Text(widget.project == null ? l.newProject : l.editProject),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextField(controller: _name, autofocus: true, decoration: InputDecoration(labelText: l.name)),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: DropdownButtonFormField<String?>(
                  initialValue: _clientId,
                  decoration: InputDecoration(labelText: l.client),
                  items: [
                    DropdownMenuItem(value: null, child: Text(l.noClient)),
                    for (final c in catalog.clients.where((c) => !c.archived || c.id == _clientId))
                      DropdownMenuItem(value: c.id, child: Text(c.name)),
                  ],
                  onChanged: (v) => setState(() => _clientId = v),
                ),
              ),
              IconButton(
                tooltip: l.newClient,
                icon: const Icon(Icons.add),
                onPressed: () async {
                  final name = await promptText(context, title: l.newClient, label: l.name);
                  if (name == null || name.trim().isEmpty) return;
                  final id = await catalogRepo.createClient(session.workspaceId!, name: name);
                  if (mounted) setState(() => _clientId = id);
                },
              ),
            ]),
            const SizedBox(height: 16),
            Text(l.color, style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 8),
            ColorPalettePicker(value: _color, onChanged: (c) => setState(() => _color = c)),
            const SizedBox(height: 16),
            TextField(
              controller: _rate,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: l.hourlyRate, suffixText: '${session.workspace!.currency}${l.perHour}'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<BudgetPeriod>(
              initialValue: _period,
              decoration: InputDecoration(
                labelText: l.budgetPeriod,
                helperText: '${switch (_period) {
                  BudgetPeriod.total => l.budgetPeriodTotalHelp,
                  BudgetPeriod.month => l.budgetPeriodMonthHelp,
                  BudgetPeriod.prepaid => l.budgetPeriodPrepaidHelp,
                }} ${l.budgetCountsBillable}',
                helperMaxLines: 3,
              ),
              items: [
                DropdownMenuItem(value: BudgetPeriod.total, child: Text(l.budgetPeriodTotal)),
                DropdownMenuItem(value: BudgetPeriod.month, child: Text(l.budgetPeriodMonth)),
                DropdownMenuItem(value: BudgetPeriod.prepaid, child: Text(l.budgetPeriodPrepaid)),
              ],
              onChanged: (v) => setState(() => _period = v ?? BudgetPeriod.total),
            ),
            const SizedBox(height: 12),
            if (_period == BudgetPeriod.prepaid)
              _creditsEditor(context)
            else
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: _budget,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                        labelText: _period == BudgetPeriod.month ? l.budgetHoursMonth : l.budgetHours, suffixText: 'h'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _budgetAmount,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                        labelText: _period == BudgetPeriod.month ? l.budgetAmountMonth : l.budgetAmount,
                        suffixText: session.workspace!.currency),
                  ),
                ),
              ]),
            SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(l.billableByDefault), value: _billable, onChanged: (v) => setState(() => _billable = v)),
            if (catalog.agents.isNotEmpty || _agentBillable != null)
              DropdownButtonFormField<bool?>(
                initialValue: _agentBillable,
                decoration: InputDecoration(labelText: l.agentBilling, helperText: l.agentBillableHelp, helperMaxLines: 3),
                items: [
                  DropdownMenuItem(value: null, child: Text(l.agentBillableWorkspace)),
                  DropdownMenuItem(value: true, child: Text(l.billable)),
                  DropdownMenuItem(value: false, child: Text(l.nonBillable)),
                ],
                onChanged: (v) => setState(() => _agentBillable = v),
              ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l.billedByTicket),
              subtitle: Text(l.billedByTicketHelp),
              value: _billedByTicket,
              onChanged: (v) => setState(() => _billedByTicket = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l.publicProject),
              subtitle: Text(l.publicProjectHelp),
              value: _public,
              onChanged: (v) => setState(() => _public = v),
            ),
            TextField(controller: _note, maxLines: 3, decoration: InputDecoration(labelText: l.note)),
            const SizedBox(height: 12),
            SiteFields(position: _site, radius: _radius),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
        FilledButton(onPressed: _save, child: Text(l.save)),
      ],
    );
  }
}

/// Recharge saisie, écrite à l'enregistrement du projet.
typedef _Credit = ({DateTime day, int seconds, int? amountCents, String? note});

/// « Ajouter une recharge » : date, heures achetées, prix payé et note facultatifs.
class _CreditDialog extends StatefulWidget {
  const _CreditDialog();

  @override
  State<_CreditDialog> createState() => _CreditDialogState();
}

class _CreditDialogState extends State<_CreditDialog> {
  DateTime _day = startOfDay(DateTime.now());
  final _hours = TextEditingController();
  final _amount = TextEditingController();
  final _note = TextEditingController();
  String? _hoursError;

  @override
  void dispose() {
    _hours.dispose();
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  void _save() {
    final seconds = parseDuration(_hours.text);
    if (seconds == null || seconds <= 0) {
      setState(() => _hoursError = context.l10n.estimateHint);
      return;
    }
    final note = _note.text.trim();
    Navigator.pop<_Credit>(
        context, (day: _day, seconds: seconds, amountCents: textToCents(_amount.text), note: note.isEmpty ? null : note));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final currency = context.read<SessionController>().workspace!.currency;
    return AlertDialog(
      title: Text(l.addBudgetCredit),
      content: SizedBox(
        width: 360,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.event_outlined),
            title: Text(l.date),
            subtitle: Text(DateFormat.yMMMd(context.localeTag).format(_day)),
            onTap: () async {
              final d = await showDatePicker(context: context, firstDate: DateTime(2020), lastDate: DateTime(2100), initialDate: _day);
              if (d != null) setState(() => _day = d);
            },
          ),
          TextField(
            controller: _hours,
            autofocus: true,
            decoration: InputDecoration(labelText: l.budgetCreditHours, hintText: l.estimateHint, suffixText: 'h', errorText: _hoursError),
            onSubmitted: (_) => _save(),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: l.budgetCreditAmount, suffixText: currency),
          ),
          const SizedBox(height: 12),
          TextField(controller: _note, decoration: InputDecoration(labelText: l.note)),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
        FilledButton(onPressed: _save, child: Text(l.add)),
      ],
    );
  }
}
