import 'package:clockifai/core/billing_time.dart';
import 'package:clockifai/data/drift/database.dart';
import 'package:flutter_test/flutter_test.dart';

DateTime at(int hour, [int minute = 0]) => DateTime.utc(2026, 11, 4, hour, minute);

TimeEntry entry(String id, DateTime start, DateTime? end, {String? task, String user = 'claude', String? source = 'agent'}) =>
    TimeEntry(id: id, workspaceId: 'w', userId: user, taskId: task, description: '', startAt: start, endAt: end,
        billable: true, locked: false, source: source);

const parents = {'validation': 'ticket', 'paiement': 'ticket'};

/// La tâche de premier niveau, comme `catalog.rootTask`.
String? rootOf(TimeEntry e) => parents[e.taskId] ?? e.taskId;

Map<String, int> billed(List<TimeEntry> entries, {Set<String> invoiced = const {}, DateTime? now}) =>
    billedSeconds(entries, rootOf: rootOf, invoiced: invoiced, now: now ?? at(23));

int hours(int n) => n * 3600;

void main() {
  sessionMinimumTests();

  test('deux tickets en parallèle s\'additionnent', () {
    expect(billed([entry('a', at(9), at(11), task: 'ENG-1'), entry('b', at(9), at(11), task: 'ENG-2')]),
        {'a': hours(2), 'b': hours(2)});
  });

  test('deux sessions sur le même ticket ne comptent qu\'une fois', () {
    expect(billed([entry('a', at(9), at(11), task: 'ticket'), entry('b', at(9), at(11), task: 'ticket')]),
        {'a': hours(2), 'b': 0});
  });

  test('chevauchement partiel : seule la part commune disparaît', () {
    expect(billed([entry('b', at(10), at(12), task: 'ticket'), entry('a', at(9), at(11), task: 'ticket')]),
        {'a': hours(2), 'b': hours(1)});
  });

  test('une entrée comprise dans une autre ne compte pas', () {
    expect(billed([entry('a', at(9), at(12), task: 'ticket'), entry('b', at(10), at(11), task: 'ticket')]),
        {'a': hours(3), 'b': 0});
  });

  test('les sous-tâches d\'une tâche comptent ensemble', () {
    expect(billed([entry('a', at(9), at(11), task: 'validation'), entry('b', at(9), at(11), task: 'paiement')]),
        {'a': hours(2), 'b': 0});
  });

  test('sans ticket : même objectif une fois, deux objectifs additionnés', () {
    expect(billed([entry('a', at(9), at(11), task: 'Refonte'), entry('b', at(9), at(11), task: 'Refonte')]),
        {'a': hours(2), 'b': 0});
    expect(billed([entry('a', at(9), at(11), task: 'Refonte'), entry('b', at(9), at(11), task: 'Audit')]),
        {'a': hours(2), 'b': hours(2)});
  });

  test('sans tâche, chaque session compte', () {
    expect(billed([entry('a', at(9), at(11)), entry('b', at(9), at(11))]), {'a': hours(2), 'b': hours(2)});
  });

  test('les agents de deux pilotes s\'additionnent', () {
    expect(billed([entry('a', at(9), at(11), task: 'ticket'), entry('b', at(9), at(11), task: 'ticket', user: 'autre')]),
        {'a': hours(2), 'b': hours(2)});
  });

  test('le temps des humains ne change pas', () {
    expect(billed([entry('a', at(9), at(11), task: 'ticket', source: null), entry('b', at(9), at(11), task: 'ticket', source: 'manual')]),
        {'a': hours(2), 'b': hours(2)});
  });

  test('un humain et Claude sur un ticket s\'additionnent', () {
    expect(billed([entry('a', at(9), at(11), task: 'ticket'), entry('b', at(9), at(11), task: 'ticket', user: 'moi', source: null)]),
        {'a': hours(2), 'b': hours(2)});
  });

  test('une entrée déjà facturée compte d\'abord', () {
    expect(billed([entry('a', at(9), at(11), task: 'ticket'), entry('b', at(9), at(11), task: 'ticket')], invoiced: {'b'})['a'], 0);
  });

  test('entrée déjà facturée commencée après : le début de l\'autre reste à facturer', () {
    expect(billed([entry('a', at(9), at(11), task: 'ticket'), entry('b', at(10), at(12), task: 'ticket')], invoiced: {'b'})['a'], hours(1));
  });

  test('entrée en cours : jusqu\'à maintenant', () {
    expect(billed([entry('a', at(9), at(11), task: 'ticket'), entry('b', at(10), null, task: 'ticket')], now: at(12)),
        {'a': hours(2), 'b': hours(1)});
  });

  test('sans chevauchement, chaque entrée garde sa durée, même si elles se touchent', () {
    expect(billed([entry('a', at(9), at(10, 7), task: 'ticket'), entry('b', at(10, 7), at(11), task: 'ticket')]),
        {'a': hours(1) + 7 * 60, 'b': 53 * 60});
  });

  test('trois sessions : les plages couvertes s\'assemblent', () {
    final seconds = billed([
      entry('a', at(9), at(10), task: 'ticket'),
      entry('b', at(11), at(12), task: 'ticket'),
      entry('c', at(9, 30), at(11, 30), task: 'ticket'),
    ]);
    expect(seconds, {'a': hours(1), 'c': 90 * 60, 'b': 30 * 60});
    expect(seconds.values.reduce((a, b) => a + b), hours(3));
  });
}

/// Plan 22 : entrées d'une personne pour un client (le projet tient lieu de client), en minutes depuis 9 h.
TimeEntry work(String id, int from, int to, {String client = 'gotrust', String user = 'moi', bool billable = true}) =>
    TimeEntry(id: id, workspaceId: 'w', userId: user, projectId: client, description: '',
        startAt: at(9, from), endAt: at(9, to), billable: billable, locked: false);

/// Minutes retenues par le minimum de 10 min par séance, au total et par entrée.
Map<String, int> minimum(List<TimeEntry> entries, {Map<String, int>? seconds}) {
  final real = seconds ?? {for (final e in entries) e.id: e.endAt!.difference(e.startAt).inSeconds};
  final out = const DurationRule(10, minimum: true).apply(entries, real, clientOf: (e) => e.projectId, now: at(23));
  return out.map((id, s) => MapEntry(id, s ~/ 60));
}

int total(Map<String, int> minutes) => minutes.values.fold(0, (a, b) => a + b);

void sessionMinimumTests() {
  group('minimum de 10 min par séance (plan 22, règle B)', () {
    test('2 min comptent 10 min, 12 min restent 12', () {
      expect(minimum([work('a', 0, 2)]), {'a': 10});
      expect(minimum([work('a', 0, 12)]), {'a': 12});
    });

    test('12 min en trois morceaux à la suite restent 12', () {
      expect(total(minimum([work('a', 0, 4), work('b', 4, 8), work('c', 8, 12)])), 12);
    });

    test('une pause de 10 min ou moins ne coupe pas la séance', () {
      expect(minimum([work('a', 0, 2), work('b', 5, 9)]), {'a': 6, 'b': 4}, reason: '2 min, pause 3, 4 min : 10 min');
      expect(total(minimum([work('a', 0, 1), work('b', 8, 20)])), 13);
      expect(total(minimum([work('a', 0, 12), work('b', 13, 15)])), 14);
      expect(total(minimum([for (var i = 0; i < 7; i++) work('e$i', i * 9, i * 9 + 2)])), 14,
          reason: '2 min toutes les 9 min pendant une heure : le temps réel, les pauses ne sont jamais comptées');
    });

    test('une pause de plus de 10 min ouvre une nouvelle séance', () {
      expect(minimum([work('a', 0, 2), work('b', 17, 19)]), {'a': 10, 'b': 10});
    });

    test('chaque client est facturé pour lui-même', () {
      expect(minimum([work('a', 0, 2), work('b', 0, 2, client: 'autre')]), {'a': 10, 'b': 10});
    });

    test('chaque personne à part : Claude n\'est pas son pilote', () {
      expect(minimum([work('a', 0, 2), work('b', 1, 3, user: 'claude')]), {'a': 10, 'b': 10});
    });

    test('le temps non facturable garde sa durée', () {
      expect(minimum([work('a', 0, 2, billable: false)]), {'a': 2});
    });

    test('une séance déjà couverte ne reçoit rien', () {
      expect(minimum([work('a', 0, 2)], seconds: {'a': 0}), {'a': 0});
    });
  });

  test('au plus proche : chaque entrée arrondie, une entrée courte tombe à 0', () {
    final entries = [work('a', 0, 4), work('b', 10, 22)];
    final out = const DurationRule(10).apply(entries, {'a': 240, 'b': 720}, clientOf: (e) => e.projectId);
    expect(out, {'a': 0, 'b': 600});
    expect(DurationRule.none.apply(entries, {'a': 240}, clientOf: (e) => e.projectId), {'a': 240});
  });
}
