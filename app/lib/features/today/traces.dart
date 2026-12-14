import '../../core/l10n.dart';
import '../../core/services_api.dart';
import 'day_plan.dart';

/// Traces d'une journée (plans/13-ux-moderne.md, lots 4 et 11) : événements de son agenda, ses commits et ses
/// enregistrements de réunions et d'appels (plans/26-enregistrements-plaud.md), lus par le serveur
/// (`GET /api/traces`). En ligne seulement : hors ligne, la journée se propose sans elles.
class DayTraces {
  const DayTraces({this.events = const [], this.commits = const [], this.recordings = const [], this.calendar = 'none'});
  final List<CalendarEvent> events;
  final List<CommitTrace> commits;
  final List<RecordingTrace> recordings;

  /// `ok`, `none` (pas d'agenda), ou la raison d'un échec de lecture.
  final String calendar;

  bool get isEmpty => events.isEmpty && commits.isEmpty && recordings.isEmpty;
  static const empty = DayTraces();
}

/// Lecture des traces, gardées cinq minutes par jour (la page se reconstruit souvent).
class TracesApi {
  static final _cache = <String, (DateTime, DayTraces)>{};

  /// Remplace la lecture (tests, sans serveur).
  static Future<DayTraces> Function(String workspaceId, DateTime day)? override;

  static Future<DayTraces> day(String workspaceId, DateTime day) async {
    if (override case final load?) return load(workspaceId, day);
    final key = '$workspaceId ${dayKey(day)}';
    final hit = _cache[key];
    if (hit != null && DateTime.now().difference(hit.$1).inMinutes < 5) return hit.$2;
    final from = DateTime(day.year, day.month, day.day);
    final json = await ServicesApi.get('/api/traces', {
      'workspace_id': workspaceId,
      'from': from.toUtc().toIso8601String(),
      'to': addDays(from, 1).toUtc().toIso8601String(),
    });
    final traces = DayTraces(
      calendar: json['calendar'] as String? ?? 'none',
      events: [
        for (final e in (json['events'] as List? ?? const []).cast<Map<String, dynamic>>())
          CalendarEvent(
            id: e['id'] as String,
            start: DateTime.parse(e['start'] as String),
            end: DateTime.parse(e['end'] as String),
            title: e['title'] as String? ?? '',
          ),
      ],
      commits: [
        for (final c in (json['commits'] as List? ?? const []).cast<Map<String, dynamic>>())
          CommitTrace(
            sha: c['sha'] as String,
            subject: c['subject'] as String? ?? '',
            at: DateTime.parse(c['at'] as String),
            repository: c['repository'] as String? ?? '',
            projectId: c['project_id'] as String?,
          ),
      ],
      recordings: [
        for (final r in (json['recordings'] as List? ?? const []).cast<Map<String, dynamic>>())
          RecordingTrace(
            ref: r['ref'] as String,
            start: DateTime.parse(r['start'] as String),
            end: DateTime.parse(r['end'] as String),
            title: r['title'] as String? ?? '',
            description: r['description'] as String? ?? '',
            folder: r['folder'] as String? ?? '',
            projectId: r['project_id'] as String?,
            taskId: r['task_id'] as String?,
          ),
      ],
    );
    _cache[key] = (DateTime.now(), traces);
    return traces;
  }

  /// Après un changement d'agenda : tout est relu.
  static void forget() => _cache.clear();

  /// `{configured, host}` : l'adresse elle-même n'est jamais renvoyée.
  static Future<Map<String, dynamic>> calendarSource() => ServicesApi.get('/api/traces/calendar', const {});

  static Future<Map<String, dynamic>> setCalendar(String url) async {
    final res = await ServicesApi.put('/api/traces/calendar', {'url': url});
    forget();
    return res;
  }

  static Future<void> removeCalendar() async {
    await ServicesApi.delete('/api/traces/calendar', const {});
    forget();
  }
}

/// Un dossier d'enregistrements et sa correspondance (plan 26) : le projet (et la tâche) où ranger ses enregistrements.
/// [mappedFolder] est le dossier de la correspondance appliquée : lui-même, ou un dossier parent.
class RecordingFolder {
  const RecordingFolder({required this.source, required this.folder, this.recordings = 0, this.mappedFolder, this.projectId,
      this.taskId});
  final String source;
  final String folder;
  final int recordings;
  final String? mappedFolder;
  final String? projectId;
  final String? taskId;

  /// La correspondance vient du dossier lui-même (pas d'un parent) : on peut la retirer.
  bool get ownMapping => mappedFolder != null && mappedFolder!.toLowerCase() == folder.toLowerCase();
}

/// Correspondances dossier → projet de ses enregistrements (`/api/recordings/folders`), propres à chacun.
class RecordingsApi {
  /// Remplace les écritures (tests, sans serveur) : `PUT` ou `DELETE`, et ce qui serait envoyé.
  static Future<void> Function(String method, Map<String, dynamic> body)? writer;

  static Future<List<RecordingFolder>> folders(String workspaceId) async {
    final json = await ServicesApi.get('/api/recordings/folders', {'workspace_id': workspaceId});
    return [
      for (final f in (json['folders'] as List? ?? const []).cast<Map<String, dynamic>>())
        RecordingFolder(
          source: f['source'] as String,
          folder: f['folder'] as String,
          recordings: f['recordings'] as int? ?? 0,
          mappedFolder: (f['mapping'] as Map<String, dynamic>?)?['folder'] as String?,
          projectId: (f['mapping'] as Map<String, dynamic>?)?['project_id'] as String?,
          taskId: (f['mapping'] as Map<String, dynamic>?)?['task_id'] as String?,
        ),
    ];
  }

  /// Range [folder] (et ses sous-dossiers sans correspondance propre) dans [projectId] ; les traces sont relues.
  static Future<void> setFolder(String workspaceId, String folder, String projectId, String? taskId,
      {String source = 'plaud'}) async {
    final body = {'workspace_id': workspaceId, 'source': source, 'folder': folder, 'project_id': projectId, 'task_id': taskId};
    await (writer?.call('PUT', body) ?? ServicesApi.put('/api/recordings/folders', body));
    TracesApi.forget();
  }

  /// Message d'un rangement qui échoue : refusé (400) quand le projet ou la tâche, tout juste créés dans le sélecteur,
  /// ne sont pas encore arrivés sur le serveur ; sinon, serveur injoignable.
  static String errorText(AppLocalizations l, Object error) =>
      error is ServicesException && error.status == 400 ? l.recordingFolderNotSynced : l.recordingFolderOffline;

  static Future<void> removeFolder(String workspaceId, String folder, {String source = 'plaud'}) async {
    final query = {'workspace_id': workspaceId, 'source': source, 'folder': folder};
    await (writer?.call('DELETE', query) ?? ServicesApi.delete('/api/recordings/folders', query));
    TracesApi.forget();
  }
}
