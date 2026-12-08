import '../../core/services_api.dart';

/// Un commit rattaché à une tâche par l'entrée d'agent de sa session (`GET /api/tasks/<id>/code`).
class TaskCommit {
  const TaskCommit({
    required this.sha,
    required this.subject,
    required this.repository,
    required this.taskId,
    this.branch,
    this.at,
    this.url,
    this.authorUserId,
  });

  factory TaskCommit.fromJson(Map<String, dynamic> json) => TaskCommit(
        sha: json['sha'] as String,
        subject: json['subject'] as String? ?? '',
        repository: json['repository'] as String? ?? '',
        taskId: json['task_id'] as String,
        branch: json['branch'] as String?,
        at: DateTime.tryParse(json['at'] as String? ?? ''),
        url: json['url'] as String?,
        authorUserId: json['author_user_id'] as String?,
      );

  final String sha;
  final String subject;
  final String repository;

  /// La tâche ou la sous-tâche de l'entrée.
  final String taskId;
  final String? branch;
  final DateTime? at;

  /// Page du commit sur la forge (GitHub, GitLab, Bitbucket), sinon null.
  final String? url;
  final String? authorUserId;

  String get shortSha => sha.length > 7 ? sha.substring(0, 7) : sha;
}

/// Un plan de Claude joint à une tâche (`GET /api/tasks/<id>/plans`, plans/23-fiche-de-tache.md, lot 3) : le fichier
/// Markdown qu'il a fait valider, rattaché par l'entrée d'agent de sa session.
class TaskPlan {
  const TaskPlan({
    required this.id,
    required this.fileName,
    required this.content,
    required this.savedAt,
    required this.taskId,
    required this.pilotUserId,
    this.title,
    this.canDelete = false,
  });

  factory TaskPlan.fromJson(Map<String, dynamic> json) => TaskPlan(
        id: json['id'] as String,
        fileName: json['file_name'] as String? ?? '',
        content: json['content'] as String? ?? '',
        savedAt: DateTime.parse(json['saved_at'] as String),
        taskId: json['task_id'] as String,
        pilotUserId: json['pilot_user_id'] as String,
        title: json['title'] as String?,
        canDelete: json['can_delete'] as bool? ?? false,
      );

  final String id;
  final String fileName;
  final String content;
  final DateTime savedAt;

  /// La tâche ou la sous-tâche de l'entrée.
  final String taskId;

  /// La personne dont Claude a écrit le plan.
  final String pilotUserId;
  final String? title;

  /// Son pilote ou un manager.
  final bool canDelete;
}

/// Plans d'une tâche que l'utilisateur peut lire, et réglage du workspace (`enabled`, nul quand la tâche n'est pas
/// encore sur le serveur).
typedef TaskPlans = ({bool? enabled, List<TaskPlan> plans});

/// Partie en ligne de la fiche de tâche (plans/23-fiche-de-tache.md, lots 1 et 3).
class TasksApi {
  /// Remplace la lecture des commits (tests, sans serveur).
  static Future<List<TaskCommit>> Function(String taskId)? override;

  /// Remplace la lecture et la suppression des plans (tests, sans serveur).
  static Future<TaskPlans> Function(String taskId)? plansOverride;
  static Future<void> Function(String planId)? deletePlanOverride;

  static Future<List<TaskCommit>> commits(String taskId) async {
    if (override case final load?) return load(taskId);
    final json = await _get('/api/tasks/$taskId/code');
    if (json == null) return const [];
    return [for (final c in (json['commits'] as List? ?? const []).cast<Map<String, dynamic>>()) TaskCommit.fromJson(c)];
  }

  static Future<TaskPlans> plans(String taskId) async {
    if (plansOverride case final load?) return load(taskId);
    final json = await _get('/api/tasks/$taskId/plans');
    if (json == null) return (enabled: null, plans: const <TaskPlan>[]);
    return (
      enabled: json['enabled'] as bool? ?? false,
      plans: [for (final p in (json['plans'] as List? ?? const []).cast<Map<String, dynamic>>()) TaskPlan.fromJson(p)],
    );
  }

  /// Réponse de Flask, ou null sur un 404 : la tâche, créée sur cet appareil, n'est pas encore arrivée au serveur (ni
  /// commit ni plan à montrer, et ce n'est pas une panne).
  static Future<Map<String, dynamic>?> _get(String path) async {
    try {
      return await ServicesApi.get(path, const {});
    } on ServicesException catch (e) {
      if (e.status == 404) return null;
      rethrow;
    }
  }

    /// Supprime le plan pour de bon (son pilote ou un manager).
  static Future<void> deletePlan(String planId) async {
    if (deletePlanOverride case final delete?) return delete(planId);
    await ServicesApi.delete('/api/task-plans/$planId', const {});
  }
}
