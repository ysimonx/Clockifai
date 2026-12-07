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

/// Partie en ligne de la fiche de tâche (plans/23-fiche-de-tache.md, lot 1).
class TasksApi {
  /// Remplace la lecture (tests, sans serveur).
  static Future<List<TaskCommit>> Function(String taskId)? override;

  static Future<List<TaskCommit>> commits(String taskId) async {
    if (override case final load?) return load(taskId);
    final json = await ServicesApi.get('/api/tasks/$taskId/code', const {});
    return [for (final c in (json['commits'] as List? ?? const []).cast<Map<String, dynamic>>()) TaskCommit.fromJson(c)];
  }
}
