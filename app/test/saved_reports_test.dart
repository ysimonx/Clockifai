import 'package:clockifai/data/drift/database.dart' show Project;
import 'package:clockifai/features/reports/saved_reports.dart';
import 'package:flutter_test/flutter_test.dart';

Project _project(String client, {int? hours, int? cents, String? period, bool archived = false}) => Project(
    id: '$client-${hours ?? 0}-${cents ?? 0}-$period-$archived',
    workspaceId: 'ws',
    clientId: client,
    name: 'P',
    color: '#000000',
    billableDefault: true,
    budgetHours: hours,
    budgetAmountCents: cents,
    budgetPeriod: period,
    isPublic: true,
    archived: archived);

void main() {
  test('temps offert d’un suivi : lu du serveur, décoché par défaut (serveur plus ancien)', () {
    Map<String, dynamic> json([bool? offered]) => {
          'id': 'r1', 'kind': 'budget', 'name': 'Suivi', 'period': 'this_month', 'filters': {'client_id': 'acme'},
          'detailed': true, 'show_amounts': true, 'public_path': '/api/reports/public/x',
          'show_offered': ?offered,
        };
    expect(SavedReport.fromJson(json(true)).showOffered, isTrue);
    expect(SavedReport.fromJson(json()).showOffered, isFalse);
  });

  test('destinataires : virgules, points-virgules, espaces ou retours à la ligne', () {
    expect(splitRecipients(' compta@acme.fr, lea@studio.fr;\nzoe@x.fr  '), ['compta@acme.fr', 'lea@studio.fr', 'zoe@x.fr']);
    expect(splitRecipients(' , '), isEmpty);
  });

  test('suivi d’un client : budget (enveloppe, forfait, carnet) ou temps passé, comme budget_lines du serveur', () {
    expect(hasBudget([_project('acme', hours: 10)], 'acme'), isTrue);
    expect(hasBudget([_project('acme', cents: 50000, period: 'month')], 'acme'), isTrue);
    expect(hasBudget([_project('acme', period: 'prepaid')], 'acme'), isTrue, reason: 'un carnet, même sans recharge');
    expect(hasBudget([_project('acme', hours: 0), _project('autre', hours: 10)], 'acme'), isFalse,
        reason: 'facturé au temps passé : aucun projet budgété');
    expect(hasBudget([_project('acme', hours: 10, archived: true)], 'acme'), isFalse);
  });
}
