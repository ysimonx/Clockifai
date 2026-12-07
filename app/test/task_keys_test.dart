// Clés de tâche « CLK-42 » (plans/04-tickets.md §3) : mêmes cas que services/tests/test_task_keys.py.
import 'package:clockifai/core/task_keys.dart';
import 'package:clockifai/data/drift/database.dart';
import 'package:flutter_test/flutter_test.dart';

Task _task(String name, {int? number}) =>
    Task(id: 't', workspaceId: 'w', projectId: 'p', name: name, status: 'active', number: number);

void main() {
  test('clé d’une tâche, avec ou sans numéro', () {
    expect(taskKey(_task('Export', number: 42), null), 'CLK-42');
    expect(taskKey(_task('Export'), null), isNull, reason: 'créée hors ligne, pas encore numérotée');
  });

  test('numéros cités dans un texte', () {
    expect(taskNumbers('CLK-42 : export, voir aussi clk-7', 'CLK'), [42, 7]);
    expect(taskNumbers('clk-42-ajout-export', 'CLK'), [42], reason: 'nom de branche');
    expect(taskNumbers('yannick/CLK-42', 'CLK'), [42]);
    expect(taskNumbers('XCLK-42 CLK-420 CLK42 CLK-', 'CLK'), [420], reason: 'bornes');
    expect(taskNumbers('CLK-42 puis CLK-42', 'CLK'), [42]);
    expect(taskNumbers(null, 'CLK'), isEmpty);
    expect(taskNumbers('ACME-3 et CLK-3', 'ACME'), [3]);
  });

  test('clé donnée seule', () {
    expect(taskNumber('CLK-42', 'CLK'), 42);
    expect(taskNumber(' clk-42 ', 'CLK'), 42);
    for (final other in ['CLK-42a', 'ENG-42', 'https://acme.atlassian.net/browse/CLK-42', 'CLK-', '', null, 'CLK-1234567890']) {
      expect(taskNumber(other, 'CLK'), isNull, reason: '$other');
    }
  });

  test('nom de branche proposé', () {
    expect(branchName(_task('Écran des projets : « tâches » !', number: 42), null), 'clk-42-ecran-des-projets-taches');
    expect(branchName(_task('Export', number: null), null), isNull);
    expect(branchName(_task('mot ' * 30, number: 7), null)!.length, lessThanOrEqualTo(60));
  });

  test('préfixe valide', () {
    for (final ok in ['CLK', 'AB', 'ACME2026', 'A123456789']) {
      expect(taskKeyPrefixPattern.hasMatch(ok), isTrue, reason: ok);
    }
    for (final bad in ['C', 'clk', '1CLK', 'CLK-', 'ABCDEFGHIJK']) {
      expect(taskKeyPrefixPattern.hasMatch(bad), isFalse, reason: bad);
    }
  });
}
