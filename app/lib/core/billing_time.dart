import 'dart:math' as math;

import '../data/drift/database.dart';
import 'format.dart' show roundSeconds;

/// Règle de durée du workspace (Paramètres › Arrondi des durées) : aucune, arrondi au plus proche entrée par entrée,
/// ou minimum par séance de travail (plans/22-minimum-facture.md).
class DurationRule {
  const DurationRule(this.minutes, {this.minimum = false});

  DurationRule.of(Workspace ws) : this(ws.roundingMinutes, minimum: ws.roundingMode == 'minimum');

  static const none = DurationRule(0);

  final int minutes;
  final bool minimum;

  bool get isNone => minutes <= 0;

  /// Secondes retenues de chaque entrée de [seconds] (par id). Au plus proche : chaque entrée arrondie. Minimum :
  /// [sessionMinimum] sur les entrées facturables de [entries], les autres gardent leurs secondes.
  Map<String, int> apply(Iterable<TimeEntry> entries, Map<String, int> seconds,
      {required String? Function(TimeEntry) clientOf, DateTime? now}) {
    if (isNone) return seconds;
    if (!minimum) return seconds.map((id, s) => MapEntry(id, roundSeconds(s, minutes)));
    return sessionMinimum(entries.where((e) => e.billable && seconds.containsKey(e.id)), seconds,
        minutes: minutes, clientOf: clientOf, now: now ?? DateTime.now());
  }
}

/// Minimum par séance de travail (plans/22-minimum-facture.md) : par personne et par client, les entrées triées par
/// début forment des séances ; une entrée qui commence plus de [minutes] après la fin des précédentes en ouvre une
/// nouvelle. Une séance compte au moins [minutes], sinon la somme des [seconds] de ses entrées ; le complément va à sa
/// première entrée. Une séance sans aucune seconde (déjà couverte par ailleurs) ne reçoit rien. Chaque client est
/// facturé pour lui-même : le temps d'un autre client ne réduit rien (docs/architecture/donnees.md, « Temps facturé »).
Map<String, int> sessionMinimum(Iterable<TimeEntry> entries, Map<String, int> seconds,
    {required int minutes, required String? Function(TimeEntry) clientOf, required DateTime now}) {
  final out = Map.of(seconds);
  final step = minutes * 60;
  final groups = <(String, String?), List<TimeEntry>>{};
  for (final e in entries) {
    groups.putIfAbsent((e.userId, clientOf(e)), () => []).add(e);
  }
  for (final list in groups.values) {
    list.sort((a, b) => a.startAt.compareTo(b.startAt));
    TimeEntry? first;
    var end = list.first.startAt;
    var total = 0;
    void close() {
      final f = first;
      if (f != null && total > 0 && total < step) out[f.id] = out[f.id]! + step - total;
    }

    for (final e in list) {
      if (first == null || e.startAt.difference(end).inSeconds > step) {
        close();
        first = e;
        total = 0;
      }
      total += seconds[e.id] ?? 0;
      final eEnd = e.endAt ?? now;
      if (eEnd.isAfter(end)) end = eEnd;
    }
    close();
  }
  return out;
}

/// Temps à facturer (plans/19-tickets-clients.md, lot 4) : deux tâches menées en parallèle s'additionnent, mais un
/// même agent ne facture qu'une fois la tâche que deux de ses sessions mènent en même temps. Le temps des humains et
/// celui sans tâche gardent leur durée.

/// Secondes à facturer de chaque entrée, par id : chaque ligne de facture additionne celles de ses entrées.
/// [rootOf] : la tâche de premier niveau de l'entrée (le ticket), null sans tâche. [invoiced] : les entrées déjà
/// facturées, comptées d'abord pour ne pas refacturer leur plage. [now] : la fin d'une entrée en cours.
Map<String, int> billedSeconds(Iterable<TimeEntry> entries,
    {required String? Function(TimeEntry) rootOf, Set<String> invoiced = const {}, required DateTime now}) {
  final seconds = <String, int>{};
  final shared = <(String, String), List<TimeEntry>>{};
  for (final e in entries) {
    final root = rootOf(e);
    if (e.source == 'agent' && root != null) {
      shared.putIfAbsent((e.userId, root), () => []).add(e);
    } else {
      seconds[e.id] = (e.endAt ?? now).difference(e.startAt).inSeconds;
    }
  }
  int rank(TimeEntry e) => invoiced.contains(e.id) ? 0 : 1;
  for (final list in shared.values) {
    list.sort((a, b) => rank(a) != rank(b) ? rank(a) - rank(b) : a.startAt.compareTo(b.startAt));
    final covered = <(int, int)>[];
    for (final e in list) {
      final fresh = _cover(covered, e.startAt.microsecondsSinceEpoch, (e.endAt ?? now).microsecondsSinceEpoch);
      seconds[e.id] = fresh ~/ Duration.microsecondsPerSecond;
    }
  }
  return seconds;
}

/// Ajoute la plage [start]-[end] à [covered], des plages sans chevauchement, et rend sa part encore non couverte.
int _cover(List<(int, int)> covered, int start, int end) {
  var fresh = end - start;
  var from = start, to = end;
  covered.removeWhere((c) {
    if (c.$2 <= start || end <= c.$1) return false;
    fresh -= math.min(c.$2, end) - math.max(c.$1, start);
    from = math.min(from, c.$1);
    to = math.max(to, c.$2);
    return true;
  });
  covered.add((from, to));
  return fresh;
}
