import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';

import '../../core/di.dart';
import '../../core/l10n.dart';
import '../../data/drift/database.dart';

/// Étape affichée d'une tâche (plans/23-fiche-de-tache.md, lot 2) : « À faire » (étape nulle ou `todo`),
/// « En cours » (`in_progress`), « Terminée » (`status = 'done'`, quelle que soit l'étape).
enum TaskStage {
  todo,
  inProgress,
  done;

  static TaskStage of(Task t) => t.status == 'done' ? done : (t.stage == 'in_progress' ? inProgress : todo);

  String label(AppLocalizations l) => switch (this) {
        todo => l.stageTodo,
        inProgress => l.stageInProgress,
        done => l.taskDone,
      };

  IconData get icon => switch (this) {
        todo => Icons.radio_button_unchecked,
        inProgress => Icons.timelapse,
        done => Icons.check_circle,
      };

  /// Terminer une tâche, ou la rouvrir, reste aux managers (`tasks_guard`) ; l'étape d'une tâche ouverte, à tous.
  static bool canSet(Task t, TaskStage to, {required bool manager}) =>
      manager || (to != done && t.status != 'done');
}

/// Passe [task] à l'étape [to] : « Terminée » la clôt ; une autre étape rouvre d'abord une tâche terminée (avec sa
/// tâche, pour une sous-tâche).
Future<void> setTaskStage(Task task, TaskStage to) async {
  if (to == TaskStage.done) {
    await catalogRepo.updateTask(task.id, status: 'done');
    return;
  }
  if (task.status == 'done') await catalogRepo.reopenTask(task.id);
  await catalogRepo.updateTask(task.id, stage: Value(to == TaskStage.inProgress ? 'in_progress' : 'todo'));
}
