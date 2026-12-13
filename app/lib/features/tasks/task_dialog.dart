import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/catalog.dart';
import '../../core/di.dart';
import '../../core/format.dart';
import '../../core/l10n.dart';
import '../../core/session.dart';
import '../../core/tickets.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/pickers.dart' show showTagPicker;
import '../../core/widgets/teammates.dart' show memberName;
import '../../data/drift/database.dart';
import '../../data/repositories/catalog_repository.dart' show maxTaskDescription;
import 'task_fields.dart';

/// Nouvelle tâche, ou modification de [task] : nom, ticket du client (tâches de premier niveau,
/// plans/19-tickets-clients.md), description (Markdown, plans/23-fiche-de-tache.md), personne assignée, priorité et
/// échéance (plans/25-assignation-priorite-echeance.md) et, pour les managers, estimation, qui s'écrit comme une durée
/// (« 4h », « 1:30 », « 2,5 »). Sans [project] (liste des tâches), le projet se choisit dans le dialogue. Renvoie l'id
/// de la tâche.
Future<String?> showTaskDialog(BuildContext context, {Project? project, Task? task}) =>
    showDialog<String>(context: context, builder: (_) => _TaskDialog(project: project, task: task));

class _TaskDialog extends StatefulWidget {
  const _TaskDialog({this.project, this.task});
  final Project? project;
  final Task? task;

  @override
  State<_TaskDialog> createState() => _TaskDialogState();
}

class _TaskDialogState extends State<_TaskDialog> {
  late final _name = TextEditingController(text: widget.task?.name ?? '');
  late final _ticket = TextEditingController(text: widget.task?.ticketUrl ?? widget.task?.ticketKey ?? '');
  late final _description = TextEditingController(text: widget.task?.description ?? '');
  late final _estimate =
      TextEditingController(text: widget.task?.estimateSeconds == null ? '' : formatHm(widget.task!.estimateSeconds!));
  late String? _projectId = widget.project?.id ?? widget.task?.projectId;
  late String? _assignee = widget.task?.assigneeId;
  late String? _priority = widget.task?.priority;
  late String? _due = widget.task?.dueOn;
  late List<String> _tags = widget.task == null ? [] : [...context.read<CatalogController>().tagIdsOf(widget.task!.id)];
  String? _ticketError;
  String? _estimateError;

  @override
  void dispose() {
    _name.dispose();
    _ticket.dispose();
    _description.dispose();
    _estimate.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l = context.l10n;
    final t = widget.task;
    final catalog = context.read<CatalogController>();
    final project = catalog.project(_projectId);
    if (project == null) return;
    final ticketText = _ticket.text.trim();
    final ticket = ticketText.isEmpty ? null : parseTicket(ticketText);
    final seconds = _estimate.text.trim().isEmpty ? null : parseDuration(_estimate.text);
    setState(() {
      _ticketError = ticketText.isNotEmpty && ticket == null ? l.ticketInvalid : null;
      _estimateError = _estimate.text.trim().isNotEmpty && seconds == null ? l.estimateHint : null;
    });
    if (_ticketError != null || _estimateError != null) return;
    // Un ticket, une tâche par projet : celle qui l'a déjà est signalée plutôt que doublée.
    final owner = ticket == null ? null : catalog.ticketTask(ticket, projectId: project.id, withDone: true);
    if (owner != null && owner.id != t?.id) {
      setState(() => _ticketError = l.ticketTaskExists(owner.name));
      return;
    }
    // Nouvelle tâche d'un ticket : « ENG-123 · Titre », sauf si le nom porte déjà la clé.
    var name = _name.text.trim();
    if (t == null && ticket != null && !(ticket.key != null && name.toUpperCase().contains(ticket.key!.toUpperCase()))) {
      name = ticketTaskName(ticket, name);
    }
    if (name.isEmpty) return;
    final estimate = Value(seconds == 0 ? null : seconds);
    String id;
    if (t == null) {
      id = await catalogRepo.createTask(project.workspaceId, project.id, name,
          ticket: ticket, description: _description.text, assigneeId: _assignee, priority: _priority, dueOn: _due);
      if (seconds != null && seconds > 0) await catalogRepo.updateTask(id, estimateSeconds: estimate);
    } else {
      id = t.id;
      await catalogRepo.updateTask(t.id,
          name: name,
          estimateSeconds: _estimates ? estimate : const Value.absent(),
          ticket: t.parentId == null ? Value(ticket) : const Value.absent(),
          description: Value(_description.text),
          assigneeId: Value(_assignee),
          priority: Value(_priority),
          dueOn: Value(_due));
    }
    await catalogRepo.setTaskTags(project.workspaceId, id, _tags);
    if (mounted) Navigator.pop(context, id);
  }

  /// Personne assignée : un humain du workspace, ou personne.
  Widget _assigneeField(BuildContext context, CatalogController catalog) {
    final l = context.l10n;
    final people = assignables(catalog, current: _assignee);
    return DropdownButtonFormField<String?>(
      initialValue: people.any((m) => m.userId == _assignee) ? _assignee : null,
      isExpanded: true,
      decoration: InputDecoration(labelText: l.assignee),
      items: [
        DropdownMenuItem(value: null, child: Text(l.unassigned)),
        for (final m in people) DropdownMenuItem(value: m.userId, child: Text(memberName(m), overflow: TextOverflow.ellipsis)),
      ],
      onChanged: (v) => setState(() => _assignee = v),
    );
  }

  /// L'estimation est réservée aux managers (`tasks_guard`).
  bool get _estimates => context.read<SessionController>().isManager;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final catalog = context.watch<CatalogController>();
    final sub = widget.task?.parentId != null;
    final project = catalog.project(_projectId);
    return AlertDialog(
      title: Text(widget.task != null
          ? l.editTask
          : (widget.project == null ? l.newTask : l.newTaskIn(widget.project!.name))),
      content: SizedBox(
        width: 400,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (widget.project == null && widget.task == null) ...[
            DropdownButtonFormField<String>(
              initialValue: _projectId,
              isExpanded: true,
              decoration: InputDecoration(labelText: l.project),
              items: [
                for (final p in catalog.activeProjects)
                  DropdownMenuItem(value: p.id, child: Row(children: [
                    ColorDot(p.color),
                    const SizedBox(width: 8),
                    Flexible(child: Text(p.name, overflow: TextOverflow.ellipsis)),
                  ])),
              ],
              onChanged: (v) => setState(() => _projectId = v),
            ),
            const SizedBox(height: 12),
          ],
          TextField(controller: _name, autofocus: true, decoration: InputDecoration(labelText: l.name)),
          if (!sub) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _ticket,
              keyboardType: TextInputType.url,
              decoration: InputDecoration(labelText: l.ticket, hintText: l.ticketHint, errorText: _ticketError, errorMaxLines: 2),
            ),
          ],
          const SizedBox(height: 12),
          TextField(
            controller: _description,
            minLines: 3,
            maxLines: 8,
            maxLength: maxTaskDescription,
            keyboardType: TextInputType.multiline,
            decoration: InputDecoration(labelText: l.taskDescription, hintText: l.descriptionHint, alignLabelWithHint: true),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: _assigneeField(context, catalog)),
            const SizedBox(width: 12),
            Expanded(
              child: DropdownButtonFormField<String?>(
                initialValue: TaskPriority.of(_priority)?.value,
                isExpanded: true,
                decoration: InputDecoration(labelText: l.priority),
                items: [
                  DropdownMenuItem(value: null, child: Text(l.noPriority)),
                  for (final p in TaskPriority.values)
                    DropdownMenuItem(value: p.value, child: Row(children: [
                      Icon(p.icon, size: 16, color: p.color(context)),
                      const SizedBox(width: 8),
                      Text(p.label(l)),
                    ])),
                ],
                onChanged: (v) => setState(() => _priority = v),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          InkWell(
            onTap: () async {
              final d = await pickDueDate(context, _due);
              if (d != null) setState(() => _due = d);
            },
            child: InputDecorator(
              decoration: InputDecoration(
                labelText: l.dueDate,
                prefixIcon: const Icon(Icons.event, size: 20),
                suffixIcon: _due == null
                    ? null
                    : IconButton(tooltip: l.clearDueDate, icon: const Icon(Icons.close, size: 18), onPressed: () => setState(() => _due = null)),
              ),
              child: Text(_due == null ? l.noDueDate : dueLabel(_due!, context.localeTag, DateTime.now())),
            ),
          ),
          const SizedBox(height: 12),
          InkWell(
            onTap: () async {
              final picked = await showTagPicker(context, _tags, canCreate: true);
              if (picked != null) setState(() => _tags = picked);
            },
            child: InputDecorator(
              decoration: InputDecoration(labelText: l.tags, prefixIcon: const Icon(Icons.sell_outlined, size: 20)),
              child: _tags.isEmpty
                  ? Text(l.noTags)
                  : Wrap(spacing: 12, runSpacing: 4, children: [
                      for (final tag in [for (final id in _tags) ?catalog.tag(id)]) TagLabel(tag),
                    ]),
            ),
          ),
          if (_estimates) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _estimate,
              decoration: InputDecoration(labelText: l.estimate, hintText: l.estimateHint, suffixText: 'h', errorText: _estimateError),
            ),
          ],
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
        FilledButton(onPressed: project == null ? null : _save, child: Text(l.save)),
      ],
    );
  }
}
