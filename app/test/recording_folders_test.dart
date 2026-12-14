import 'package:clockifai/core/catalog.dart';
import 'package:clockifai/core/services_api.dart';
import 'package:clockifai/core/session.dart';
import 'package:clockifai/data/drift/database.dart';
import 'package:clockifai/data/repositories/catalog_repository.dart';
import 'package:clockifai/data/repositories/team_repository.dart';
import 'package:clockifai/data/repositories/workspace_repository.dart';
import 'package:clockifai/features/integrations/recording_folders_tile.dart';
import 'package:clockifai/features/today/traces.dart';
import 'package:clockifai/l10n/app_localizations.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull, Column;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'team_test.dart' show ws;
import 'time_entry_repository_test.dart' show TestDb;

class _Session extends ChangeNotifier implements SessionController {
  @override
  String? get workspaceId => ws;
  @override
  bool get canCreateTasks => false;
  @override
  bool get isManager => false;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Dossiers des enregistrements dans Paramètres (plans/26-enregistrements-plaud.md, lot 3), sans serveur.
void main() {
  late TestDb db;
  late CatalogController catalog;
  late String fidwork;
  var folders = <RecordingFolder>[];
  final writes = <(String, Map<String, dynamic>)>[];

  setUp(() async {
    db = TestDb();
    await db.into(db.workspaces).insert(WorkspacesCompanion.insert(id: const Value(ws), name: 'Studio'));
    final repo = CatalogRepository(db);
    fidwork = await repo.createProject(ws, ProjectsCompanion.insert(workspaceId: ws, name: 'Fidwork'));
    catalog = CatalogController(repo, WorkspaceRepository(db), TeamRepository(db))..bind(ws);
    writes.clear();
    RecordingFoldersTile.loader = (_) async => folders;
    RecordingsApi.writer = (method, body) async {
      writes.add((method, body));
      if (method == 'DELETE') folders = [for (final f in folders) if (f.folder != body['folder']) f];
    };
  });

  tearDown(() async {
    RecordingFoldersTile.loader = null;
    RecordingsApi.writer = null;
    catalog.dispose();
    await db.close();
  });

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<SessionController>.value(value: _Session()),
        ChangeNotifierProvider<CatalogController>.value(value: catalog),
      ],
      child: const MaterialApp(
        locale: Locale('fr'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Scaffold(body: Column(children: [RecordingFoldersTile()])),
      ),
    ));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();
  }

  testWidgets('sans enregistrement, la tuile ne se montre pas', (tester) async {
    folders = [];
    await open(tester);
    expect(find.text('Dossiers des enregistrements'), findsNothing);
  });

  testWidgets('dossiers rangés, hérités ou non rangés ; un rangement propre se retire', (tester) async {
    folders = [
      RecordingFolder(source: 'plaud', folder: 'Projets', recordings: 2, mappedFolder: 'Projets', projectId: fidwork),
      RecordingFolder(source: 'plaud', folder: 'Projets/Fidwork', recordings: 5, mappedFolder: 'Projets', projectId: fidwork),
      const RecordingFolder(source: 'plaud', folder: 'Perso', recordings: 1),
    ];
    await open(tester);
    expect(find.text('3 dossiers, 2 rangés'), findsOneWidget);
    await tester.tap(find.text('Dossiers des enregistrements'));
    await tester.pumpAndSettle();
    expect(find.text('Par le dossier « Projets »'), findsOneWidget, reason: 'Projets/Fidwork hérite du parent');
    expect(find.text('Non rangé : proposé sans projet'), findsOneWidget);
    expect(find.byTooltip('Retirer le rangement'), findsOneWidget, reason: 'seul un rangement propre au dossier se retire');

    await tester.tap(find.byTooltip('Retirer le rangement'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(writes.single.$1, 'DELETE');
    expect((writes.single.$2['folder'], writes.single.$2['source']), ('Projets', 'plaud'));
    expect(find.text('Projets'), findsNothing);
  });

  testWidgets('un projet pas encore arrivé sur le serveur : le refus le dit, sans parler de réseau', (tester) async {
    folders = [const RecordingFolder(source: 'plaud', folder: 'Perso', recordings: 1)];
    RecordingsApi.writer = (method, body) async {
      writes.add((method, body));
      throw ServicesException(400, 'project_id must be an active project of the workspace');
    };
    await open(tester);
    await tester.tap(find.text('Dossiers des enregistrements'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Perso'));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(Dialog).last, matching: find.text('Fidwork')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(writes.single.$1, 'PUT');
    expect((writes.single.$2['folder'], writes.single.$2['project_id']), ('Perso', fidwork));
    expect(find.text("Ce projet ou cette tâche n'est pas encore arrivé sur le serveur : réessayez dans un instant."), findsOneWidget);
  });

  test('message d\'un rangement qui échoue : refus du serveur ou serveur injoignable', () {
    final l = lookupAppLocalizations(const Locale('fr'));
    expect(RecordingsApi.errorText(l, ServicesException(400, 'x')), l.recordingFolderNotSynced);
    expect(RecordingsApi.errorText(l, ServicesException(502, 'x')), l.recordingFolderOffline);
    expect(RecordingsApi.errorText(l, Exception('réseau')), l.recordingFolderOffline);
  });
}
