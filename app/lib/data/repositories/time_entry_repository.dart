import 'package:drift/drift.dart';

import '../../core/format.dart' show addDays;
import '../drift/database.dart';

/// Une entrée de temps, les identifiants de ses tags et, pour une entrée d'agent Claude, son usage IA (plan 10, D17).
class EntryRow {
  const EntryRow(this.entry, this.tagIds, {this.aiTokens = 0, this.aiCostMicros});
  final TimeEntry entry;
  final List<String> tagIds;

  /// Tokens traités (entrée, sortie, écriture et lecture du cache) ; 0 sans usage connu.
  final int aiTokens;

  /// Coût estimé au tarif de l'API, en millionièmes de dollar ; null sans tarif ni usage.
  final int? aiCostMicros;

  int get seconds {
    final e = entry;
    final end = e.endAt ?? DateTime.now().toUtc();
    return end.difference(e.startAt).inSeconds.clamp(0, 1 << 31);
  }
}

/// Un seul chronomètre en cours par tâche (une tâche joue le rôle d'un ticket, plan 04) :
/// [running] vise la même cible si l'un des deux a une tâche et que c'est la même, quelle que soit
/// la description ; sans tâche, s'il a le même projet (ou aucun) et la même description.
bool sameTimerTarget(TimeEntry running, {required String description, String? projectId, String? taskId}) {
  if (taskId != null || running.taskId != null) return running.taskId == taskId;
  return running.projectId == projectId && running.description.trim() == description.trim();
}

/// Paramètres d'une nouvelle entrée ou d'un nouveau chronomètre.
class EntryDraft {
  EntryDraft({
    this.description = '',
    this.projectId,
    this.taskId,
    this.billable = true,
    this.hourlyRateCents,
    this.tagIds = const [],
  });

  String description;
  String? projectId;
  String? taskId;
  bool billable;
  int? hourlyRateCents;
  List<String> tagIds;
}

/// Une personne et ses horaires dans une saisie groupée (pointage d'équipe, « ajouter du temps pour d'autres »).
class MemberSlot {
  const MemberSlot({required this.userId, required this.start, required this.end, this.hourlyRateCents});
  final String userId;
  final DateTime start;
  final DateTime end;
  final int? hourlyRateCents;
}

/// Toutes les lectures/écritures d'entrées de temps passent par la base locale.
/// PowerSync se charge d'envoyer les modifications au serveur et de récupérer
/// celles des autres appareils.
class TimeEntryRepository {
  TimeEntryRepository(this.db);
  final AppDatabase db;

  /// Chronomètre en cours de l'utilisateur dans le workspace.
  Stream<TimeEntry?> watchRunning(String workspaceId, String userId) {
    final q = db.select(db.timeEntries)
      ..where((t) =>
          t.workspaceId.equals(workspaceId) & t.userId.equals(userId) & t.endAt.isNull() & t.deletedAt.isNull())
      ..orderBy([(t) => OrderingTerm.desc(epoch(t.startAt))])
      ..limit(1);
    return q.watchSingleOrNull();
  }

  /// Chronomètres en cours de l'utilisateur dans le workspace, les plus récents d'abord
  /// (plusieurs quand `workspaces.max_running_timers` le permet).
  Stream<List<TimeEntry>> watchRunningAll(String workspaceId, String userId) {
    final q = db.select(db.timeEntries)
      ..where((t) =>
          t.workspaceId.equals(workspaceId) & t.userId.equals(userId) & t.endAt.isNull() & t.deletedAt.isNull())
      ..orderBy([(t) => OrderingTerm.desc(epoch(t.startAt))]);
    return q.watch();
  }

  /// Chronomètres en cours de plusieurs membres (les agents d'un pilote : bandeau « Claude travaille »),
  /// les plus anciens d'abord.
  Stream<List<TimeEntry>> watchRunningOf(String workspaceId, List<String> userIds) {
    if (userIds.isEmpty) return Stream.value(const []);
    final q = db.select(db.timeEntries)
      ..where((t) =>
          t.workspaceId.equals(workspaceId) & t.userId.isIn(userIds) & t.endAt.isNull() & t.deletedAt.isNull())
      ..orderBy([(t) => OrderingTerm.asc(epoch(t.startAt))]);
    return q.watch();
  }

  /// Usage IA d'une entrée d'agent, par modèle et effort (les plus gros d'abord).
  Stream<List<AgentUsageRow>> watchUsage(String entryId) {
    final q = db.select(db.agentUsage)
      ..where((u) => u.timeEntryId.equals(entryId) & u.deletedAt.isNull())
      ..orderBy([(u) => OrderingTerm.desc(u.costMicros), (u) => OrderingTerm.asc(u.model)]);
    return q.watch();
  }

  /// Entrées démarrées dans [from, to[ (UTC), les plus récentes d'abord.
  /// [userId] null = toute l'équipe (selon ce que la sync a fourni).
  Stream<List<EntryRow>> watchEntries({
    required String workspaceId,
    String? userId,
    required DateTime from,
    required DateTime to,
    bool includeRunning = false,
  }) {
    final where = StringBuffer(
        'te.workspace_id = ?1 AND te.deleted_at IS NULL AND unixepoch(te.start_at) >= ?2 AND unixepoch(te.start_at) < ?3');
    final vars = <Variable>[
      Variable<String>(workspaceId),
      epochOf(from),
      epochOf(to),
    ];
    if (userId != null) {
      where.write(' AND te.user_id = ?4');
      vars.add(Variable<String>(userId));
    }
    if (!includeRunning) where.write(' AND te.end_at IS NOT NULL');

    return db
        .customSelect(
          'SELECT te.*, (SELECT group_concat(tet.tag_id) FROM time_entry_tags tet '
          'WHERE tet.time_entry_id = te.id) AS tag_ids, $_aiColumns '
          'FROM time_entries te WHERE $where ORDER BY unixepoch(te.start_at) DESC',
          variables: vars,
          readsFrom: {db.timeEntries, db.timeEntryTags, db.agentUsage},
        )
        .watch()
        .map((rows) => rows.map(_toEntryRow).toList());
  }

  /// Entrées par identifiants (proposition de l'assistant, plan 13, lot 12), dans l'ordre chronologique ; celles qui
  /// ne sont pas (ou plus) dans la base locale sont absentes.
  Future<List<EntryRow>> rowsByIds(List<String> ids) async {
    if (ids.isEmpty) return const [];
    final marks = List.filled(ids.length, '?').join(', ');
    final rows = await db.customSelect(
      'SELECT te.*, (SELECT group_concat(tet.tag_id) FROM time_entry_tags tet '
      'WHERE tet.time_entry_id = te.id) AS tag_ids, $_aiColumns '
      'FROM time_entries te WHERE te.deleted_at IS NULL AND te.id IN ($marks) ORDER BY unixepoch(te.start_at)',
      variables: [for (final id in ids) Variable<String>(id)],
      readsFrom: {db.timeEntries, db.timeEntryTags, db.agentUsage},
    ).get();
    return rows.map(_toEntryRow).toList();
  }

  /// Entrées de [taskIds] (une tâche et ses sous-tâches : fiche de tâche, plans/23-fiche-de-tache.md), les plus
  /// récentes d'abord, en cours comprises : celles que la sync a fournies à cet appareil (les siennes, celles de son
  /// agent Claude, celles de l'équipe pour un manager ou un chef d'équipe).
  Stream<List<EntryRow>> watchTaskEntries(String workspaceId, List<String> taskIds) {
    if (taskIds.isEmpty) return Stream.value(const []);
    final marks = List.filled(taskIds.length, '?').join(', ');
    return db
        .customSelect(
          'SELECT te.*, (SELECT group_concat(tet.tag_id) FROM time_entry_tags tet '
          'WHERE tet.time_entry_id = te.id) AS tag_ids, $_aiColumns '
          'FROM time_entries te WHERE te.workspace_id = ? AND te.deleted_at IS NULL AND te.task_id IN ($marks) '
          'ORDER BY unixepoch(te.start_at) DESC',
          variables: [Variable<String>(workspaceId), for (final id in taskIds) Variable<String>(id)],
          readsFrom: {db.timeEntries, db.timeEntryTags, db.agentUsage},
        )
        .watch()
        .map((rows) => rows.map(_toEntryRow).toList());
  }

  /// Début de l'entrée la plus récente de chaque tâche (liste des tâches, plan 23), parmi les entrées de l'appareil.
  Stream<Map<String, DateTime>> watchLastActivity(String workspaceId) => db
      .customSelect(
        'SELECT task_id, MAX(unixepoch(start_at)) AS last FROM time_entries '
        'WHERE workspace_id = ?1 AND deleted_at IS NULL AND task_id IS NOT NULL GROUP BY task_id',
        variables: [Variable<String>(workspaceId)],
        readsFrom: {db.timeEntries},
      )
      .watch()
      .map((rows) => {
            for (final r in rows)
              r.read<String>('task_id'): DateTime.fromMillisecondsSinceEpoch(r.read<int>('last') * 1000, isUtc: true),
          });

  /// Dernières entrées terminées de l'utilisateur, une par couple description / projet / tâche
  /// (la plus récente) : ce qu'on relance d'un clic (« Continuer »).
  Stream<List<EntryRow>> watchRecent(String workspaceId, String userId, {int limit = 5}) {
    return db
        .customSelect(
          'SELECT te.*, (SELECT group_concat(tet.tag_id) FROM time_entry_tags tet '
          'WHERE tet.time_entry_id = te.id) AS tag_ids '
          'FROM time_entries te WHERE te.workspace_id = ?1 AND te.user_id = ?2 AND te.deleted_at IS NULL '
          'AND te.end_at IS NOT NULL ORDER BY unixepoch(te.start_at) DESC LIMIT 100',
          variables: [Variable<String>(workspaceId), Variable<String>(userId)],
          readsFrom: {db.timeEntries, db.timeEntryTags},
        )
        .watch()
        .map((rows) {
      final seen = <String>{};
      return [
        for (final row in rows.map(_toEntryRow))
          if (seen.add('${row.entry.description}\u0000${row.entry.projectId}\u0000${row.entry.taskId}')) row,
      ].take(limit).toList();
    });
  }

  /// Usage IA cumulé de l'entrée `te` (D17).
  static const _aiColumns = '(SELECT SUM(COALESCE(au.input_tokens, 0) + COALESCE(au.output_tokens, 0) '
      '+ COALESCE(au.cache_write_5m_tokens, 0) + COALESCE(au.cache_write_1h_tokens, 0) + COALESCE(au.cache_read_tokens, 0)) '
      'FROM agent_usage au WHERE au.time_entry_id = te.id AND au.deleted_at IS NULL) AS ai_tokens, '
      '(SELECT SUM(au.cost_micros) FROM agent_usage au WHERE au.time_entry_id = te.id AND au.deleted_at IS NULL) '
      'AS ai_cost_micros';

  EntryRow _toEntryRow(QueryRow row) {
    final entry = db.timeEntries.map(row.data);
    final raw = row.data['tag_ids'] as String?;
    return EntryRow(entry, raw == null || raw.isEmpty ? const [] : raw.split(','),
        aiTokens: row.data['ai_tokens'] as int? ?? 0, aiCostMicros: row.data['ai_cost_micros'] as int?);
  }

  /// Consommation des budgets (plans/18-rapports-presence-alertes-partage.md, lot 2), entrées terminées depuis le
  /// début : par projet, temps et montant facturable (taux de l'entrée, sinon du projet, sinon du membre, durées
  /// brutes) ; par tâche, le temps (les sous-tâches se cumulent à l'affichage). Même calcul que le job serveur.
  /// [userId] null = toutes les entrées présentes localement (équipe si synchronisée).
  Stream<({Map<String?, ({int seconds, int amountCents})> projects, Map<String, int> tasks})> watchBudgetUsage(String workspaceId,
      {String? userId}) {
    final vars = <Variable>[Variable<String>(workspaceId)];
    var where = 'te.workspace_id = ?1 AND te.deleted_at IS NULL AND te.end_at IS NOT NULL';
    if (userId != null) {
      where += ' AND te.user_id = ?2';
      vars.add(Variable<String>(userId));
    }
    return db
        .customSelect(
          'SELECT te.project_id, te.task_id, SUM(unixepoch(te.end_at) - unixepoch(te.start_at)) AS secs, '
          'SUM(CASE WHEN te.billable = 1 THEN (unixepoch(te.end_at) - unixepoch(te.start_at)) / 3600.0 '
          '* COALESCE(te.hourly_rate_cents, p.hourly_rate_cents, m.hourly_rate_cents, 0) ELSE 0 END) AS amount '
          'FROM time_entries te LEFT JOIN projects p ON p.id = te.project_id '
          'LEFT JOIN workspace_members m ON m.workspace_id = te.workspace_id AND m.user_id = te.user_id '
          'WHERE $where GROUP BY te.project_id, te.task_id',
          variables: vars,
          readsFrom: {db.timeEntries, db.projects, db.workspaceMembers},
        )
        .watch()
        .map((rows) {
      final projects = <String?, ({int seconds, int amountCents})>{};
      final tasks = <String, int>{};
      for (final r in rows) {
        final secs = r.read<int?>('secs') ?? 0;
        final amount = (r.read<double?>('amount') ?? 0).round();
        final p = r.read<String?>('project_id');
        final prev = projects[p];
        projects[p] = (seconds: (prev?.seconds ?? 0) + secs, amountCents: (prev?.amountCents ?? 0) + amount);
        final t = r.read<String?>('task_id');
        if (t != null) tasks[t] = (tasks[t] ?? 0) + secs;
      }
      return (projects: projects, tasks: tasks);
    });
  }

  /// Démarre un chronomètre. Au-delà de [maxRunning] chronomètres en cours (0 = illimité),
  /// les plus anciens sont arrêtés dans la même transaction, comme le fait le trigger serveur (0011).
  /// Si la même tâche tourne déjà ([sameTimerTarget]), rien ne change et son id est renvoyé.
  Future<String> start({
    required String workspaceId,
    required String userId,
    required EntryDraft draft,
    DateTime? at,
    int maxRunning = 1,
  }) async {
    final now = (at ?? DateTime.now()).toUtc();
    var id = newId();
    await db.transaction(() async {
      final running = await (db.select(db.timeEntries)
            ..where((t) =>
                t.workspaceId.equals(workspaceId) &
                t.userId.equals(userId) &
                t.endAt.isNull() &
                t.deletedAt.isNull())
            ..orderBy([(t) => OrderingTerm.desc(epoch(t.startAt))]))
          .get();
      // Filet : la tâche tourne déjà, on la laisse tourner (l'interface prévient avant d'arriver ici).
      final same = running
          .where((r) => sameTimerTarget(r, description: draft.description, projectId: draft.projectId, taskId: draft.taskId))
          .firstOrNull;
      if (same != null) {
        id = same.id;
        return;
      }
      final toStop = maxRunning == 0 ? const <TimeEntry>[] : running.skip(maxRunning - 1);
      for (final r in toStop) {
        final end = now.isBefore(r.startAt) ? r.startAt : now;
        await (db.update(db.timeEntries)..where((t) => t.id.equals(r.id))).write(
            TimeEntriesCompanion(endAt: Value(end), durationSeconds: Value(end.difference(r.startAt).inSeconds)));
      }
      await db.into(db.timeEntries).insert(TimeEntriesCompanion.insert(
            id: Value(id),
            workspaceId: workspaceId,
            userId: userId,
            projectId: Value(draft.projectId),
            taskId: Value(draft.taskId),
            description: Value(draft.description.trim()),
            startAt: now,
            billable: Value(draft.billable),
            hourlyRateCents: Value(draft.hourlyRateCents),
            createdBy: Value(userId),
          ));
      await _insertTags(id, workspaceId, userId, draft.tagIds);
    });
    return id;
  }

  Future<void> stop(String entryId, {DateTime? at}) async {
    final end = (at ?? DateTime.now()).toUtc();
    final entry = await (db.select(db.timeEntries)..where((t) => t.id.equals(entryId))).getSingleOrNull();
    if (entry == null || entry.endAt != null) return; // déjà arrêté (deux clics, deux appareils) : sa fin reste
    // Un chronomètre ne peut pas finir avant d'avoir commencé (horloges désynchronisées).
    final safeEnd = end.isBefore(entry.startAt) ? entry.startAt : end;
    await (db.update(db.timeEntries)..where((t) => t.id.equals(entryId)))
        .write(TimeEntriesCompanion(endAt: Value(safeEnd), durationSeconds: Value(safeEnd.difference(entry.startAt).inSeconds)));
  }

  /// Entrée saisie manuellement (déjà terminée). [createdBy] : auteur de la saisie
  /// (affichage immédiat de « saisi par » ; le serveur pose la valeur définitive).
  Future<String> createManual({
    required String workspaceId,
    required String userId,
    required EntryDraft draft,
    required DateTime start,
    required DateTime end,
    String? createdBy,
  }) async {
    final ids = await createForMembers(
      workspaceId: workspaceId,
      slots: [MemberSlot(userId: userId, start: start, end: end, hourlyRateCents: draft.hourlyRateCents)],
      draft: draft,
      createdBy: createdBy,
    );
    return ids.single;
  }

  /// Une entrée terminée par personne (hors ligne compris). Une transaction locale par personne :
  /// le connecteur envoie chaque transaction à part, un refus du serveur (période approuvée,
  /// périmètre modifié entre-temps…) n'emporte donc que l'entrée de la personne concernée.
  Future<List<String>> createForMembers({
    required String workspaceId,
    required List<MemberSlot> slots,
    required EntryDraft draft,
    String? createdBy,
  }) async {
    final ids = <String>[];
    for (final slot in slots) {
      final id = newId();
      ids.add(id);
      await db.transaction(() async {
        await db.into(db.timeEntries).insert(TimeEntriesCompanion.insert(
              id: Value(id),
              workspaceId: workspaceId,
              userId: slot.userId,
              projectId: Value(draft.projectId),
              taskId: Value(draft.taskId),
              description: Value(draft.description.trim()),
              startAt: slot.start.toUtc(),
              endAt: Value(slot.end.toUtc()),
              durationSeconds: Value(slot.end.difference(slot.start).inSeconds),
              billable: Value(draft.billable),
              hourlyRateCents: Value(slot.hourlyRateCents),
              createdBy: Value(createdBy ?? slot.userId),
            ));
        await _insertTags(id, workspaceId, slot.userId, draft.tagIds);
      });
    }
    return ids;
  }

  /// Met à jour les champs d'une entrée (null = inchangé, sauf [clearProject]).
  Future<void> update(
    TimeEntry entry, {
    String? description,
    String? projectId,
    bool clearProject = false,
    String? taskId,
    bool clearTask = false,
    bool? billable,
    int? hourlyRateCents,
    DateTime? start,
    DateTime? end,
    List<String>? tagIds,
  }) =>
      db.transaction(() => _updateOne(entry,
          description: description,
          projectId: projectId,
          clearProject: clearProject,
          taskId: taskId,
          clearTask: clearTask,
          billable: billable,
          hourlyRateCents: hourlyRateCents,
          start: start,
          end: end,
          tagIds: tagIds));

  /// Même modification pour plusieurs entrées (groupe d'entrées similaires), sans toucher aux horaires.
  /// [hourlyRateFor] : nouveau taux d'une entrée dont le projet change (null : taux inchangé).
  Future<void> updateMany(
    List<TimeEntry> entries, {
    required String description,
    String? projectId,
    String? taskId,
    required bool billable,
    required List<String> tagIds,
    int? Function(TimeEntry entry)? hourlyRateFor,
  }) =>
      db.transaction(() async {
        for (final e in entries) {
          await _updateOne(e,
              description: description,
              projectId: projectId,
              clearProject: projectId == null,
              taskId: taskId,
              clearTask: taskId == null,
              billable: billable,
              hourlyRateCents: projectId != e.projectId ? hourlyRateFor?.call(e) : null,
              tagIds: tagIds);
        }
      });

  Future<void> _updateOne(
    TimeEntry entry, {
    String? description,
    String? projectId,
    bool clearProject = false,
    String? taskId,
    bool clearTask = false,
    bool? billable,
    int? hourlyRateCents,
    DateTime? start,
    DateTime? end,
    List<String>? tagIds,
  }) async {
    final newStart = start?.toUtc() ?? entry.startAt;
    final newEnd = end?.toUtc() ?? entry.endAt;
    await (db.update(db.timeEntries)..where((t) => t.id.equals(entry.id))).write(TimeEntriesCompanion(
      description: description == null ? const Value.absent() : Value(description.trim()),
      projectId: clearProject ? const Value(null) : (projectId == null ? const Value.absent() : Value(projectId)),
      taskId: (clearTask || clearProject) ? const Value(null) : (taskId == null ? const Value.absent() : Value(taskId)),
      billable: billable == null ? const Value.absent() : Value(billable),
      hourlyRateCents: hourlyRateCents == null ? const Value.absent() : Value(hourlyRateCents),
      startAt: start == null ? const Value.absent() : Value(newStart),
      endAt: end == null ? const Value.absent() : Value(newEnd),
      durationSeconds: (start == null && end == null) || newEnd == null
          ? const Value.absent()
          : Value(newEnd.difference(newStart).inSeconds),
    ));
    if (tagIds != null) await _replaceTags(entry, tagIds);
  }

  /// Même modification sur plusieurs entrées (barre de sélection du « Suivi du temps »), en une transaction.
  Future<void> updateEach(
    List<TimeEntry> entries, {
    String? projectId,
    bool clearProject = false,
    String? taskId,
    bool clearTask = false,
    bool? billable,
    int? Function(TimeEntry entry)? hourlyRateFor,
  }) =>
      db.transaction(() async {
        for (final e in entries) {
          await _updateOne(e,
              projectId: projectId,
              clearProject: clearProject,
              taskId: taskId,
              clearTask: clearTask,
              billable: billable,
              hourlyRateCents: hourlyRateFor?.call(e));
        }
      });

  /// Suppression logique : le serveur garde la trace, les clients la retirent. Renvoie l'entrée telle qu'avant,
  /// pour [restore] (Annuler).
  Future<List<TimeEntry>> delete(String entryId) => deleteMany([entryId]);

  /// Suppression logique de plusieurs entrées (groupe d'entrées similaires) ; renvoie les entrées d'avant.
  Future<List<TimeEntry>> deleteMany(List<String> entryIds) => db.transaction(() async {
        final before = await (db.select(db.timeEntries)..where((t) => t.id.isIn(entryIds))).get();
        await (db.update(db.timeEntries)..where((t) => t.id.isIn(entryIds)))
            .write(TimeEntriesCompanion(deletedAt: Value(nowUtc())));
        return before;
      });

  /// Annuler : remet des entrées supprimées ou modifiées dans l'état lu avant ([AppDatabase.restoreRow]).
  /// Leurs tags n'ont pas bougé côté serveur : ils reviennent avec la synchronisation.
  Future<void> restore(List<TimeEntry> before) => db.transaction(() async {
        for (final e in before) {
          await db.restoreRow(db.timeEntries, e.toCompanion(false));
        }
      });

  Future<List<String>> tagIdsOf(String entryId) async {
    final rows = await (db.select(db.timeEntryTags)..where((t) => t.timeEntryId.equals(entryId))).get();
    return rows.map((r) => r.tagId).toList();
  }

  /// Ajuste le temps total d'un projet sur une journée (feuille de temps hebdomadaire).
  /// Ajout : nouvelle entrée placée après la dernière de la journée (09:00 par défaut).
  /// Retrait : raccourcit puis supprime les entrées les plus récentes de la cellule.
  Future<void> setDayTotal({
    required String workspaceId,
    required String userId,
    required String? projectId,
    required DateTime dayLocal,
    required int targetSeconds,
    required bool billable,
    int? hourlyRateCents,
    String? createdBy,
  }) async {
    final dayStart = DateTime(dayLocal.year, dayLocal.month, dayLocal.day);
    final dayEnd = addDays(dayStart, 1);
    final all = await (db.select(db.timeEntries)
          ..where((t) =>
              t.workspaceId.equals(workspaceId) &
              t.userId.equals(userId) &
              t.deletedAt.isNull() &
              t.endAt.isNotNull() &
              epoch(t.startAt).isBiggerOrEqual(epochOf(dayStart)) &
              epoch(t.startAt).isSmallerThan(epochOf(dayEnd)))
          ..orderBy([(t) => OrderingTerm.asc(epoch(t.startAt))]))
        .get();
    final cell = all.where((e) => e.projectId == projectId).toList();
    final current = cell.fold<int>(0, (s, e) => s + e.endAt!.difference(e.startAt).inSeconds);
    var delta = targetSeconds - current;
    if (delta == 0) return;

    await db.transaction(() async {
      if (delta > 0) {
        final lastEnd = all.isEmpty ? null : all.map((e) => e.endAt!).reduce((a, b) => a.isAfter(b) ? a : b);
        var start = lastEnd?.toLocal() ?? DateTime(dayStart.year, dayStart.month, dayStart.day, 9);
        if (!start.add(Duration(seconds: delta)).isBefore(dayEnd)) {
          start = dayEnd.subtract(Duration(seconds: delta));
        }
        await db.into(db.timeEntries).insert(TimeEntriesCompanion.insert(
              workspaceId: workspaceId,
              userId: userId,
              projectId: Value(projectId),
              startAt: start.toUtc(),
              endAt: Value(start.add(Duration(seconds: delta)).toUtc()),
              durationSeconds: Value(delta),
              billable: Value(billable),
              hourlyRateCents: Value(hourlyRateCents),
              createdBy: Value(createdBy ?? userId),
            ));
      } else {
        var toRemove = -delta;
        for (final e in cell.reversed) {
          if (toRemove <= 0) break;
          final len = e.endAt!.difference(e.startAt).inSeconds;
          if (len <= toRemove) {
            // Pas de delete() ici : il ouvre sa propre transaction, imbriquée dans celle-ci (refusé par sqlite_async).
            await (db.update(db.timeEntries)..where((t) => t.id.equals(e.id)))
                .write(TimeEntriesCompanion(deletedAt: Value(nowUtc())));
            toRemove -= len;
          } else {
            final newEnd = e.endAt!.subtract(Duration(seconds: toRemove));
            await (db.update(db.timeEntries)..where((t) => t.id.equals(e.id)))
                .write(TimeEntriesCompanion(endAt: Value(newEnd), durationSeconds: Value(len - toRemove)));
            toRemove = 0;
          }
        }
      }
    });
  }

  Future<void> _insertTags(String entryId, String workspaceId, String userId, List<String> tagIds) async {
    for (final tagId in tagIds.toSet()) {
      await db.into(db.timeEntryTags).insert(TimeEntryTagsCompanion.insert(
            workspaceId: workspaceId,
            userId: userId,
            timeEntryId: entryId,
            tagId: tagId,
          ));
    }
  }

  Future<void> _replaceTags(TimeEntry entry, List<String> tagIds) async {
    final existing = await (db.select(db.timeEntryTags)..where((t) => t.timeEntryId.equals(entry.id))).get();
    final wanted = tagIds.toSet();
    for (final row in existing) {
      if (!wanted.remove(row.tagId)) {
        await (db.delete(db.timeEntryTags)..where((t) => t.id.equals(row.id))).go();
      }
    }
    await _insertTags(entry.id, entry.workspaceId, entry.userId, wanted.toList());
  }
}
