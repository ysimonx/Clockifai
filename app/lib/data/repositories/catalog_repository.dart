import 'package:drift/drift.dart';

import '../../core/tickets.dart';
import '../drift/database.dart';

/// Référentiel d'un workspace : clients, projets, tâches, tags.
/// Écritures soumises à la RLS côté serveur (manager+) : un refus remonte via
/// SyncService.rejections et la donnée locale est corrigée à la sync suivante.
class CatalogRepository {
  CatalogRepository(this.db);
  final AppDatabase db;

  // ------------------------------------------------------------------ lectures
  Stream<List<Project>> watchProjects(String workspaceId) => (db.select(db.projects)
        ..where((t) => t.workspaceId.equals(workspaceId) & t.deletedAt.isNull())
        ..orderBy([(t) => OrderingTerm.asc(t.name.collate(Collate.noCase))]))
      .watch();

  Stream<List<ClientItem>> watchClients(String workspaceId) => (db.select(db.clients)
        ..where((t) => t.workspaceId.equals(workspaceId) & t.deletedAt.isNull())
        ..orderBy([(t) => OrderingTerm.asc(t.name.collate(Collate.noCase))]))
      .watch();

  Stream<List<Task>> watchTasks(String workspaceId) => (db.select(db.tasks)
        ..where((t) => t.workspaceId.equals(workspaceId) & t.deletedAt.isNull())
        ..orderBy([(t) => OrderingTerm.asc(t.name.collate(Collate.noCase))]))
      .watch();

  Stream<List<Tag>> watchTags(String workspaceId) => (db.select(db.tags)
        ..where((t) => t.workspaceId.equals(workspaceId) & t.deletedAt.isNull())
        ..orderBy([(t) => OrderingTerm.asc(t.name.collate(Collate.noCase))]))
      .watch();

  /// Étiquettes posées sur les tâches du workspace (plans/27-etiquettes-des-taches.md).
  Stream<List<TaskTag>> watchTaskTags(String workspaceId) =>
      (db.select(db.taskTags)..where((t) => t.workspaceId.equals(workspaceId))).watch();

  // ------------------------------------------------------------------ clients
  Future<String> createClient(String workspaceId,
      {required String name, String? note, String? currency, String? address, String? email}) async {
    final id = newId();
    await db.into(db.clients).insert(ClientsCompanion.insert(
          id: Value(id),
          workspaceId: workspaceId,
          name: name.trim(),
          note: Value(_blankToNull(note)),
          currencyOverride: Value(_blankToNull(currency)),
          address: Value(_blankToNull(address)),
          email: Value(_blankToNull(email)),
        ));
    return id;
  }

  Future<void> updateClient(String id,
          {String? name, String? note, String? currency, String? address, String? email, bool? archived}) =>
      (db.update(db.clients)..where((t) => t.id.equals(id))).write(ClientsCompanion(
        name: name == null ? const Value.absent() : Value(name.trim()),
        note: note == null ? const Value.absent() : Value(_blankToNull(note)),
        currencyOverride: currency == null ? const Value.absent() : Value(_blankToNull(currency)),
        address: address == null ? const Value.absent() : Value(_blankToNull(address)),
        email: email == null ? const Value.absent() : Value(_blankToNull(email)),
        archived: archived == null ? const Value.absent() : Value(archived),
      ));

  Future<void> deleteClient(String id) =>
      (db.update(db.clients)..where((t) => t.id.equals(id))).write(ClientsCompanion(deletedAt: Value(nowUtc())));

  /// Annuler la suppression de [before] (lu avant [deleteClient]).
  Future<void> restoreClient(ClientItem before) => db.transaction(() => db.restoreRow(db.clients, before.toCompanion(false)));

  // ------------------------------------------------------------------ projets
  Future<String> createProject(String workspaceId, ProjectsCompanion data) async {
    final id = newId();
    await db.into(db.projects).insert(data.copyWith(id: Value(id), workspaceId: Value(workspaceId)));
    return id;
  }

  Future<void> updateProject(String id, ProjectsCompanion data) =>
      (db.update(db.projects)..where((t) => t.id.equals(id))).write(data);

  Future<void> deleteProject(String id) =>
      (db.update(db.projects)..where((t) => t.id.equals(id))).write(ProjectsCompanion(deletedAt: Value(nowUtc())));

  /// Annuler la suppression de [before] (lu avant [deleteProject]).
  Future<void> restoreProject(Project before) => db.transaction(() => db.restoreRow(db.projects, before.toCompanion(false)));

  // ------------------------------------------------------------------ tâches
  /// Nouvelle tâche du projet, ou sous-tâche de [parentId] (même projet, un seul niveau : le serveur le vérifie).
  /// [ticket] : la tâche d'un ticket client (plans/19-tickets-clients.md), de premier niveau seulement.
  /// [assigneeId], [priority] et [dueOn] (`yyyy-MM-dd`) : plans/25-assignation-priorite-echeance.md.
  Future<String> createTask(String workspaceId, String projectId, String name,
      {String? parentId, TicketRef? ticket, String? description, String? assigneeId, String? priority, String? dueOn}) async {
    final id = newId();
    await db.into(db.tasks).insert(TasksCompanion.insert(
          id: Value(id),
          workspaceId: workspaceId,
          projectId: projectId,
          parentId: Value(parentId),
          name: name.trim(),
          ticketUrl: Value(ticket?.url),
          ticketKey: Value(ticket?.key),
          description: Value(cleanDescription(description)),
          assigneeId: Value(assigneeId),
          priority: Value(priority),
          dueOn: Value(dueOn),
        ));
    return id;
  }

  /// [estimateSeconds] : `Value(null)` retire l'estimation (managers seulement, `tasks_guard`).
  /// [ticket] : `Value(null)` retire le ticket de la tâche.
  /// [description] et [stage] (plans/23-fiche-de-tache.md, lot 2), [assigneeId], [priority] et [dueOn]
  /// (plans/25-assignation-priorite-echeance.md) : tout membre ; le reste, les managers ou le créateur.
  Future<void> updateTask(String id,
          {String? name,
          String? status,
          Value<int?> estimateSeconds = const Value.absent(),
          Value<TicketRef?> ticket = const Value.absent(),
          Value<String?> description = const Value.absent(),
          Value<String?> stage = const Value.absent(),
          Value<String?> assigneeId = const Value.absent(),
          Value<String?> priority = const Value.absent(),
          Value<String?> dueOn = const Value.absent()}) =>
      (db.update(db.tasks)..where((t) => t.id.equals(id))).write(TasksCompanion(
        name: name == null ? const Value.absent() : Value(name.trim()),
        status: status == null ? const Value.absent() : Value(status),
        estimateSeconds: estimateSeconds,
        ticketUrl: ticket.present ? Value(ticket.value?.url) : const Value.absent(),
        ticketKey: ticket.present ? Value(ticket.value?.key) : const Value.absent(),
        description: description.present ? Value(cleanDescription(description.value)) : const Value.absent(),
        stage: stage,
        assigneeId: assigneeId,
        priority: priority,
        dueOn: dueOn,
      ));

  /// Rouvre une tâche terminée, avec sa tâche si c'est une sous-tâche : sinon elle resterait cachée sous une tâche
  /// terminée (plans/20-cloture-des-taches.md). Managers seulement (`tasks_guard`).
  Future<void> reopenTask(String id) async {
    final t = await (db.select(db.tasks)..where((t) => t.id.equals(id))).getSingleOrNull();
    if (t == null) return;
    await (db.update(db.tasks)..where((r) => r.id.isIn([id, ?t.parentId]) & r.status.equals('done')))
        .write(const TasksCompanion(status: Value('active')));
  }

  /// Supprime la tâche et ses sous-tâches (même horodatage : le serveur les rend ensemble à la restauration) ;
  /// renvoie les lignes d'avant, pour [restoreTasks] (Annuler).
  Future<List<Task>> deleteTask(String id) => db.transaction(() async {
        Expression<bool> family($TasksTable t) => (t.id.equals(id) | t.parentId.equals(id)) & t.deletedAt.isNull();
        final before = await (db.select(db.tasks)..where(family)).get();
        await (db.update(db.tasks)..where(family)).write(TasksCompanion(deletedAt: Value(nowUtc())));
        return before;
      });

  /// Annuler une suppression : la tâche d'abord, puis ses sous-tâches.
  Future<void> restoreTasks(List<Task> before) => db.transaction(() async {
        for (final t in [...before.where((t) => t.parentId == null), ...before.where((t) => t.parentId != null)]) {
          await db.restoreRow(db.tasks, t.toCompanion(false));
        }
      });

  // ------------------------------------------------------------------ tags
  Future<String> createTag(String workspaceId, String name, {String color = '#6B7280'}) async {
    final id = newId();
    await db.into(db.tags).insert(TagsCompanion.insert(
          id: Value(id),
          workspaceId: workspaceId,
          name: name.trim(),
          color: Value(color),
        ));
    return id;
  }

  Future<void> updateTag(String id, {String? name, String? color, bool? archived}) =>
      (db.update(db.tags)..where((t) => t.id.equals(id))).write(TagsCompanion(
        name: name == null ? const Value.absent() : Value(name.trim()),
        color: color == null ? const Value.absent() : Value(color),
        archived: archived == null ? const Value.absent() : Value(archived),
      ));

  Future<void> deleteTag(String id) =>
      (db.update(db.tags)..where((t) => t.id.equals(id))).write(TagsCompanion(deletedAt: Value(nowUtc())));

  /// Annuler la suppression de [before] (lu avant [deleteTag]).
  Future<void> restoreTag(Tag before) => db.transaction(() => db.restoreRow(db.tags, before.toCompanion(false)));

  /// Étiquettes de la tâche [taskId] : ajoute celles qui manquent, retire (physiquement) celles qui ne sont plus dans
  /// [tagIds]. Tout membre (plan 27).
  Future<void> setTaskTags(String workspaceId, String taskId, Iterable<String> tagIds) => db.transaction(() async {
        final wanted = tagIds.toSet();
        final existing = await (db.select(db.taskTags)..where((t) => t.taskId.equals(taskId))).get();
        for (final row in existing) {
          if (!wanted.remove(row.tagId)) await (db.delete(db.taskTags)..where((t) => t.id.equals(row.id))).go();
        }
        for (final tagId in wanted) {
          await db.into(db.taskTags).insert(TaskTagsCompanion.insert(workspaceId: workspaceId, taskId: taskId, tagId: tagId));
        }
      });

  static String? _blankToNull(String? v) => (v == null || v.trim().isEmpty) ? null : v.trim();
}

/// Longueur maximale d'une description de tâche (contrainte de la migration 0033).
const maxTaskDescription = 20000;

/// Description enregistrée : sans blancs autour, nulle si vide.
String? cleanDescription(String? text) {
  final t = text?.trim() ?? '';
  return t.isEmpty ? null : t;
}
