// Fiche de tâche et liste des tâches (plans/23-fiche-de-tache.md, lots 1 à 3), personne assignée, priorité et
// échéance (plans/25-assignation-priorite-echeance.md), tags et filtre par personne (plans/27-etiquettes-des-taches.md),
// sur base Drift en mémoire.
import 'package:clockifai/core/catalog.dart';
import 'package:clockifai/core/di.dart';
import 'package:clockifai/core/session.dart';
import 'package:clockifai/data/drift/database.dart';
import 'package:clockifai/data/repositories/catalog_repository.dart';
import 'package:clockifai/data/repositories/team_repository.dart';
import 'package:clockifai/data/repositories/time_entry_repository.dart';
import 'package:clockifai/data/repositories/workspace_repository.dart';
import 'package:clockifai/features/tasks/task_fields.dart';
import 'package:clockifai/features/tasks/task_sheet_page.dart';
import 'package:clockifai/features/tasks/tasks_api.dart';
import 'package:clockifai/features/tasks/task_stage.dart';
import 'package:clockifai/features/tasks/tasks_page.dart';
import 'package:clockifai/features/today/due_tasks.dart';
import 'package:clockifai/l10n/app_localizations.dart';
import 'package:clockifai/router.dart' show resumesAfterLogin;
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'time_entry_repository_test.dart' show TestDb;

const ws = 'ws-1';
const me = 'user-1';
const claude = 'agent-1';
const marc = 'user-2';

class _Session extends ChangeNotifier implements SessionController {
  _Session(this.workspace, {this.isManager = true, this.hasSynced = true});
  @override
  final Workspace workspace;
  @override
  final bool isManager;
  @override
  String? get workspaceId => workspace.id;
  @override
  String? get userId => me;
  @override
  bool get isAdmin => false;
  @override
  bool get canCreateTasks => true;
  @override
  final bool hasSynced;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late TestDb db;
  late CatalogController catalog;
  late Workspace workspace;
  late Map<String, String> ids;
  late String project;

  Future<void> entry(String user, String task, DateTime start, int minutes, {String description = ''}) => db
      .into(db.timeEntries)
      .insert(TimeEntriesCompanion.insert(
        workspaceId: ws,
        userId: user,
        projectId: Value(project),
        taskId: Value(task),
        description: Value(description),
        startAt: start,
        endAt: Value(start.add(Duration(minutes: minutes))),
      ));

  setUp(() async {
    db = TestDb();
    await db.into(db.workspaces).insert(WorkspacesCompanion.insert(id: const Value(ws), name: 'Atelier'));
    workspace = await db.select(db.workspaces).getSingle();
    await db.into(db.workspaceMembers).insert(
        WorkspaceMembersCompanion.insert(workspaceId: ws, userId: me, displayName: const Value('Yannick')));
    await db.into(db.workspaceMembers).insert(
        WorkspaceMembersCompanion.insert(workspaceId: ws, userId: marc, displayName: const Value('Marc')));
    await db.into(db.workspaceMembers).insert(WorkspaceMembersCompanion.insert(
        workspaceId: ws,
        userId: claude,
        displayName: const Value('Claude (Yannick)'),
        kind: const Value('agent'),
        agentOwnerId: const Value(me)));
    final repo = CatalogRepository(db);
    getIt
      ..registerSingleton<CatalogRepository>(repo)
      ..registerSingleton<TimeEntryRepository>(TimeEntryRepository(db));
    project = await repo.createProject(ws, ProjectsCompanion.insert(workspaceId: ws, name: 'Clockifai'));
    final sheet = await repo.createTask(ws, project, 'Fiche de tâche');
    ids = {
      'Fiche de tâche': sheet,
      'Export': await repo.createTask(ws, project, 'Export', parentId: sheet),
      'Écran des projets': await repo.createTask(ws, project, 'Écran des projets'),
      'Ancienne': await repo.createTask(ws, project, 'Ancienne'),
    };
    // Numéros posés par le serveur (jamais par l'app) ; « Écran des projets » vient d'être créée hors ligne.
    for (final (name, n) in [('Fiche de tâche', 42), ('Export', 43), ('Ancienne', 7)]) {
      await (db.update(db.tasks)..where((t) => t.id.equals(ids[name]!))).write(TasksCompanion(number: Value(n)));
    }
    await repo.updateTask(ids['Ancienne']!, status: 'done');
    await entry(me, ids['Fiche de tâche']!, DateTime.utc(2026, 12, 1, 9), 90, description: 'Maquette');
    await entry(claude, ids['Export']!, DateTime.utc(2026, 12, 2, 14), 45);
    await entry(claude, ids['Fiche de tâche']!, DateTime.utc(2026, 12, 3, 10), 30);
    catalog = CatalogController(repo, WorkspaceRepository(db), TeamRepository(db))..bind(ws);
    TasksApi.plansOverride = (_) async => (enabled: false, plans: const <TaskPlan>[]);
    await Future<void>.delayed(const Duration(milliseconds: 100));
  });

  tearDown(() async {
    TasksApi.override = null;
    TasksApi.plansOverride = null;
    TasksApi.deletePlanOverride = null;
    catalog.dispose();
    await getIt.reset();
    await db.close();
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pumpAndSettle();
    }
  }

  Future<void> show(WidgetTester tester, Widget page, {bool manager = true}) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<SessionController>.value(value: _Session(workspace, isManager: manager)),
        ChangeNotifierProvider<CatalogController>.value(value: catalog),
      ],
      child: MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Scaffold(body: page),
      ),
    ));
    await settle(tester);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(Duration.zero);
  }

  test('temps d’une tâche : humains, Claude, par personne et par tâche', () async {
    final rows = await TimeEntryRepository(db).watchTaskEntries(ws, [ids['Fiche de tâche']!, ids['Export']!]).first;
    final time = TaskTime.of(rows, (u) => u == claude);
    expect((time.total, time.humans, time.agents), (165 * 60, 90 * 60, 75 * 60));
    expect(time.people.map((p) => (p.userId, p.seconds)), [(me, 90 * 60), (claude, 75 * 60)]);
    expect(time.byTask[ids['Export']!], 45 * 60);
    expect(time.last, DateTime.utc(2026, 12, 3, 10));
  });

  test('liste : ouvertes de premier niveau, recherche par clé, numéro ou nom, sous-tâches comprises', () async {
    final last = await TimeEntryRepository(db).watchLastActivity(ws).first;
    List<String> names({String query = '', bool done = false}) =>
        taskList(catalog, prefix: 'CLK', lastActivity: last, query: query, done: done).map((t) => t.name).toList();
    // Travaillée le plus récemment d'abord (sous-tâches comprises), puis les autres.
    expect(names(), ['Fiche de tâche', 'Écran des projets']);
    // Sans activité : la plus récente d'abord, une tâche pas encore numérotée (créée hors ligne) en tête.
    expect(names(done: true), ['Fiche de tâche', 'Écran des projets', 'Ancienne']);
    expect(names(query: 'clk-43'), ['Export']);
    expect(names(query: '42'), ['Fiche de tâche']);
    expect(names(query: 'ecran'), ['Écran des projets']);
    expect(names(query: 'fiche'), ['Fiche de tâche', 'Export'], reason: 'le chemin « Fiche de tâche › Export »');
    await catalogRepo.updateTask(ids['Écran des projets']!, stage: const Value('in_progress'));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(taskList(catalog, prefix: 'CLK', lastActivity: last, stage: TaskStage.inProgress).map((t) => t.name),
        ['Écran des projets']);
    expect(taskList(catalog, prefix: 'CLK', lastActivity: last, stage: TaskStage.todo).map((t) => t.name),
        ['Fiche de tâche'], reason: 'étape nulle : « À faire »');
  });

  testWidgets('fiche : clé, temps des humains et de Claude, sous-tâches, branche et commits', (tester) async {
    TasksApi.override = (taskId) async => [
          TaskCommit(
            sha: 'a1b2c3d4e5f6',
            subject: 'CLK-42 : export PDF',
            repository: 'clockifai',
            taskId: ids['Export']!,
            branch: 'clk-42-fiche-de-tache',
            url: 'https://github.com/acme/clockifai/commit/a1b2c3d4e5f6',
          ),
        ];
    await show(tester, TaskSheetPage(taskId: ids['Fiche de tâche']!));
    expect(find.text('CLK-42'), findsOneWidget);
    expect(find.text('Fiche de tâche'), findsNWidgets(2), reason: 'le titre, et l’entrée de Claude sans description');
    expect(find.text('À faire'), findsOneWidget, reason: 'étape nulle : « À faire »');
    // Total, humains, Claude.
    expect(find.text('2:45'), findsOneWidget);
    expect(find.text('1:30'), findsNWidgets(3), reason: 'les humains, Yannick, et son entrée');
    expect(find.text('1:15'), findsNWidgets(2), reason: 'Claude, et son agent');
    expect(find.text('Claude (Yannick)'), findsOneWidget);
    // Sous-tâche et son temps ; branche ; commit.
    expect(find.textContaining('Export'), findsWidgets);
    expect(find.text('0:45'), findsWidgets);
    expect(find.text('clk-42-fiche-de-tache'), findsOneWidget);
    expect(find.text('CLK-42 : export PDF'), findsOneWidget);
    expect(find.text('a1b2c3d'), findsOneWidget);
    // Entrées récentes.
    expect(find.text('Maquette'), findsOneWidget);
    await close(tester);
  });

  testWidgets('fiche d’une tâche pas encore numérotée, commits indisponibles hors ligne', (tester) async {
    TasksApi.override = (_) async => throw Exception('hors ligne');
    await show(tester, TaskSheetPage(taskId: ids['Écran des projets']!), manager: false);
    expect(find.text('Clé attribuée à la prochaine synchronisation'), findsNWidgets(2), reason: 'en-tête et branche');
    expect(find.text('Aucun temps sur cette tâche pour l\'instant.'), findsOneWidget);
    expect(find.text('Commits indisponibles : le serveur ne répond pas.'), findsOneWidget);
    expect(find.byTooltip('Modifier la tâche'), findsNothing, reason: 'actions des managers');
    await close(tester);
  });

  Future<Task> task(WidgetTester tester, String name) async =>
      (await tester.runAsync(() => (db.select(db.tasks)..where((t) => t.id.equals(ids[name]!))).getSingle()))!;

  testWidgets('étape : un membre passe la tâche en cours, sans pouvoir la terminer', (tester) async {
    TasksApi.override = (_) async => const [];
    await show(tester, TaskSheetPage(taskId: ids['Écran des projets']!), manager: false);
    final done = tester.widget<SegmentedButton<TaskStage>>(find.byType(SegmentedButton<TaskStage>));
    expect(done.segments.firstWhere((s) => s.value == TaskStage.done).enabled, isFalse);
    await tester.tap(find.text('En cours'));
    await settle(tester);
    expect((await task(tester, 'Écran des projets')).stage, 'in_progress');
    await close(tester);
  });

  testWidgets('étape : un manager termine la tâche, puis la rouvre « À faire »', (tester) async {
    TasksApi.override = (_) async => const [];
    await show(tester, TaskSheetPage(taskId: ids['Écran des projets']!));
    await tester.tap(find.text('Terminée'));
    await settle(tester);
    expect((await task(tester, 'Écran des projets')).status, 'done');
    await tester.tap(find.text('À faire'));
    await settle(tester);
    final t = await task(tester, 'Écran des projets');
    expect((t.status, t.stage), ('active', 'todo'));
    await close(tester);
  });

  testWidgets('description : rendue en Markdown, sans charger les images', (tester) async {
    TasksApi.override = (_) async => const [];
    await tester.runAsync(() => catalogRepo.updateTask(ids['Fiche de tâche']!,
        description: const Value('  ## Besoin\n- Export **PDF**\n\n![maquette](https://exemple.fr/m.png)  ')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    expect((await task(tester, 'Fiche de tâche')).description, startsWith('## Besoin'), reason: 'blancs retirés');
    await show(tester, TaskSheetPage(taskId: ids['Fiche de tâche']!));
    expect(find.textContaining('Besoin', findRichText: true), findsOneWidget);
    expect(find.textContaining('PDF', findRichText: true), findsOneWidget);
    expect(find.text('maquette'), findsOneWidget, reason: 'le texte de l’image, pas l’image');
    expect(find.byType(Image), findsNothing);
    await close(tester);
  });

  testWidgets('fiche sans description', (tester) async {
    TasksApi.override = (_) async => const [];
    await show(tester, TaskSheetPage(taskId: ids['Export']!));
    expect(find.textContaining('Pas encore de description'), findsOneWidget);
    await close(tester);
  });

  testWidgets('plans de Claude : le plus récent déplié, suppression par son pilote', (tester) async {
    TasksApi.override = (_) async => const [];
    final recent = TaskPlan(
      id: 'plan-1',
      fileName: 'fiche.md',
      title: 'Plan de la fiche',
      content: '## Étapes\n- Export **CSV**',
      savedAt: DateTime.utc(2026, 12, 8, 9),
      taskId: ids['Export']!,
      pilotUserId: me,
      canDelete: true,
    );
    final older = TaskPlan(
      id: 'plan-2',
      fileName: 'ancien.md',
      content: 'Ancien contenu',
      savedAt: DateTime.utc(2026, 12, 1, 9),
      taskId: ids['Fiche de tâche']!,
      pilotUserId: me,
    );
    var plans = [recent, older];
    final deleted = <String>[];
    TasksApi.plansOverride = (_) async => (enabled: true, plans: plans);
    TasksApi.deletePlanOverride = (id) async {
      deleted.add(id);
      plans = plans.where((p) => p.id != id).toList();
    };
    await show(tester, TaskSheetPage(taskId: ids['Fiche de tâche']!), manager: false);
    expect(find.text('Plans de Claude'), findsOneWidget);
    expect(find.text('Plan de la fiche'), findsOneWidget);
    expect(find.textContaining('Étapes', findRichText: true), findsOneWidget, reason: 'le plus récent, déplié');
    expect(find.textContaining('Yannick · fiche.md · Export'), findsOneWidget, reason: 'pilote, fichier, sous-tâche');
    expect(find.text('ancien.md'), findsOneWidget, reason: 'sans titre, le nom du fichier');
    expect(find.textContaining('Ancien contenu', findRichText: true), findsNothing, reason: 'replié');
    expect(find.widgetWithText(TextButton, 'Supprimer'), findsOneWidget, reason: 'seul le pilote ou un manager');
    await tester.tap(find.widgetWithText(TextButton, 'Supprimer'));
    await settle(tester);
    expect(find.text('Supprimer ce plan ?'), findsOneWidget);
    await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('Supprimer')));
    await settle(tester);
    expect(deleted, ['plan-1']);
    expect(find.text('Plan de la fiche'), findsNothing);
    expect(find.textContaining('Ancien contenu', findRichText: true), findsOneWidget, reason: 'le suivant, déplié');
    await close(tester);
  });

  testWidgets('plans : rien si le workspace ne les accepte pas, une invite s’il les accepte', (tester) async {
    TasksApi.override = (_) async => const [];
    await show(tester, TaskSheetPage(taskId: ids['Fiche de tâche']!));
    expect(find.text('Plans de Claude'), findsNothing);
    await close(tester);
    TasksApi.plansOverride = (_) async => (enabled: true, plans: const <TaskPlan>[]);
    await show(tester, TaskSheetPage(taskId: ids['Fiche de tâche']!));
    expect(find.text('Aucun plan pour l\'instant : Claude joint le sien quand vous le validez.'), findsOneWidget);
    await close(tester);
  });

  testWidgets('tâche pas encore sur le serveur (404) : ni panne affichée, ni plans hors réglage', (tester) async {
    // TasksApi rend ceci sur un 404 : la tâche vient d'être créée sur l'appareil, la sync ne l'a pas encore envoyée.
    TasksApi.override = (_) async => const [];
    TasksApi.plansOverride = (_) async => (enabled: null, plans: const <TaskPlan>[]);
    await show(tester, TaskSheetPage(taskId: ids['Fiche de tâche']!));
    expect(find.text('Plans de Claude'), findsNothing);
    expect(find.text('Réessayer'), findsNothing);
    await close(tester);
    workspace = workspace.copyWith(agentPlans: const Value(true));
    await show(tester, TaskSheetPage(taskId: ids['Fiche de tâche']!));
    expect(find.text('Aucun plan pour l\'instant : Claude joint le sien quand vous le validez.'), findsOneWidget);
    expect(find.text('Réessayer'), findsNothing);
    await close(tester);
  });

  testWidgets('fiche d’une tâche inconnue', (tester) async {
    await show(tester, const TaskSheetPage(taskId: 'inconnue'));
    expect(find.text('Tâche introuvable'), findsOneWidget);
    await close(tester);
  });

  testWidgets('lien ouvert avant la première synchronisation : on attend la tâche, pas « introuvable »', (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<SessionController>.value(value: _Session(workspace, hasSynced: false)),
        ChangeNotifierProvider<CatalogController>.value(value: catalog),
      ],
      child: MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const Scaffold(body: TaskSheetPage(taskId: 'inconnue')),
      ),
    ));
    await tester.pump(); // pas de pumpAndSettle : la roue tourne sans fin
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Tâche introuvable'), findsNothing);
    await close(tester);
  });

  test('adresses reprises après la connexion : lien d’un poste ou fiche d’une tâche, chemin interne seulement', () {
    expect(resumesAfterLogin('/tasks/7d0c5a1e'), isTrue);
    expect(resumesAfterLogin('/connect/abc'), isTrue);
    expect(resumesAfterLogin('/today'), isFalse);
    expect(resumesAfterLogin('//evil.example/tasks/x'), isFalse);
    expect(resumesAfterLogin('https://evil.example/tasks/x'), isFalse);
    expect(resumesAfterLogin('/tasks/x?next=https://evil.example'), isFalse);
  });

  testWidgets('liste des tâches', (tester) async {
    await show(tester, const TasksPage());
    expect(find.text('Tâches'), findsOneWidget);
    expect(find.textContaining('CLK-42  Fiche de tâche'), findsOneWidget);
    expect(find.textContaining('Ancienne'), findsNothing);
    await tester.tap(find.text('Terminées'));
    await settle(tester);
    expect(find.textContaining('CLK-7  Ancienne'), findsOneWidget);
    await close(tester);
  });

  // ------------------------------------------------------------ plan 25 : personne assignée, priorité, échéance
  Future<void> plan(String name, {String? assignee, String? priority, String? due}) async {
    await catalogRepo.updateTask(ids[name]!, assigneeId: Value(assignee), priority: Value(priority), dueOn: Value(due));
  }

  test('liste : mes tâches, en retard, priorité, tris par priorité et par échéance', () async {
    final now = DateTime(2026, 12, 9, 10);
    await plan('Fiche de tâche', assignee: me, priority: 'low', due: '2026-12-08');
    await plan('Écran des projets', assignee: marc, priority: 'urgent', due: '2026-12-10');
    await plan('Export', assignee: marc, due: '2026-12-07');
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final last = await TimeEntryRepository(db).watchLastActivity(ws).first;
    List<String> names({String? assignee, bool late = false, TaskPriority? priority, TaskSort sort = TaskSort.recent}) =>
        taskList(catalog,
                prefix: 'CLK', lastActivity: last, assigneeId: assignee, late: late, priority: priority, sort: sort, now: now)
            .map((t) => t.name)
            .toList();
    expect(names(assignee: me), ['Fiche de tâche']);
    expect(names(assignee: marc), ['Export', 'Écran des projets'],
        reason: 'la sous-tâche de Marc vient seule : sa tâche est à Yannick');
    expect(names(late: true), ['Fiche de tâche'], reason: 'sa sous-tâche en retard reste sous elle');
    expect(names(priority: TaskPriority.urgent), ['Écran des projets']);
    expect(names(sort: TaskSort.priority), ['Écran des projets', 'Fiche de tâche']);
    expect(names(sort: TaskSort.due), ['Fiche de tâche', 'Écran des projets']);
    expect(dueState(catalog.task(ids['Fiche de tâche'])!, now), DueState.late);
    expect(dueState(catalog.task(ids['Écran des projets'])!, DateTime(2026, 12, 10, 23)), DueState.today);
  });

  test('mes tâches dues : en retard puis du jour, sans les terminées ni celles à venir', () async {
    final now = DateTime(2026, 12, 9, 10);
    await plan('Fiche de tâche', assignee: me, due: '2026-12-09', priority: 'low');
    await plan('Export', assignee: me, due: '2026-12-09', priority: 'high');
    await plan('Écran des projets', assignee: me, due: '2026-12-01');
    await plan('Ancienne', assignee: me, due: '2026-11-01');
    final later = await catalogRepo.createTask(ws, project, 'Plus tard', assigneeId: me, dueOn: '2026-12-20');
    await catalogRepo.createTask(ws, project, 'Pour Marc', assigneeId: marc, dueOn: '2026-12-01');
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(catalog.task(later)?.dueOn, '2026-12-20');
    expect(dueTasks(catalog, me, now).map((t) => t.name), ['Écran des projets', 'Export', 'Fiche de tâche']);
  });

  testWidgets('fiche : un membre s’assigne la tâche d’un autre, la priorise, puis retire son échéance', (tester) async {
    TasksApi.override = (_) async => const [];
    await tester.runAsync(() => plan('Écran des projets', assignee: marc, due: '2020-01-15'));
    await show(tester, TaskSheetPage(taskId: ids['Écran des projets']!), manager: false);
    expect(find.text('Marc'), findsOneWidget);
    expect(find.text('En retard · 15 janv. 2020'), findsOneWidget);
    await tester.tap(find.text('Marc'));
    await settle(tester);
    await tester.tap(find.text('Yannick').last);
    await settle(tester);
    await tester.tap(find.text('Sans priorité'));
    await settle(tester);
    await tester.tap(find.text('Haute').last);
    await settle(tester);
    await tester.tap(find.byTooltip('Retirer l\'échéance'));
    await settle(tester);
    final t = await task(tester, 'Écran des projets');
    expect((t.assigneeId, t.priority, t.dueOn), (me, 'high', null));
    expect(find.text('Sans échéance'), findsOneWidget);
    await close(tester);
  });

  testWidgets('liste : pastilles de priorité, d’échéance et de personne ; « Mes tâches »', (tester) async {
    await tester.runAsync(() => plan('Écran des projets', assignee: marc, priority: 'urgent', due: '2020-01-15'));
    await tester.runAsync(() => plan('Fiche de tâche', assignee: me));
    await show(tester, const TasksPage());
    expect(find.text('Urgente'), findsOneWidget);
    expect(find.text('En retard · 15 janv. 2020'), findsOneWidget);
    expect(find.text('Marc'), findsOneWidget);
    await tester.tap(find.text('Toutes les personnes'));
    await settle(tester);
    await tester.tap(find.text('Mes tâches').last);
    await settle(tester);
    expect(find.textContaining('Écran des projets'), findsNothing);
    expect(find.textContaining('CLK-42  Fiche de tâche'), findsOneWidget);
    await close(tester);
  });

  testWidgets('carte « Mes tâches dues »', (tester) async {
    await tester.runAsync(() async {
      await plan('Fiche de tâche', assignee: me, priority: 'urgent', due: '2020-01-15');
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await show(tester, DueTasksCard(tasks: [catalog.task(ids['Fiche de tâche'])!]));
    expect(find.text('MES TÂCHES DUES'), findsOneWidget);
    expect(find.textContaining('CLK-42  Fiche de tâche'), findsOneWidget);
    expect(find.text('Urgente'), findsOneWidget);
    expect(find.text('Yannick'), findsNothing, reason: 'ce sont les miennes');
    await close(tester);
  });

  // ------------------------------------------------------------ plan 27 : tags des tâches, filtre par personne
  test('liste : par tag (une sous-tâche seule si sa tâche ne l’a pas), par personne, non assignées', () async {
    final ia = await catalogRepo.createTag(ws, 'IA');
    final client = await catalogRepo.createTag(ws, 'Client');
    await catalogRepo.setTaskTags(ws, ids['Export']!, [ia]);
    await catalogRepo.setTaskTags(ws, ids['Écran des projets']!, [ia, client]);
    await plan('Fiche de tâche', assignee: marc);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final last = await TimeEntryRepository(db).watchLastActivity(ws).first;
    List<String> names({String? tagId, String? assignee, bool unassigned = false}) => taskList(catalog,
            prefix: 'CLK', lastActivity: last, tagId: tagId, assigneeId: assignee, unassigned: unassigned)
        .map((t) => t.name)
        .toList();
    expect(names(tagId: ia), ['Export', 'Écran des projets'], reason: 'la sous-tâche vient seule : sa tâche n’a pas le tag');
    expect(catalog.tagsOfTask(ids['Écran des projets']!).map((t) => t.name), ['Client', 'IA']);
    expect(catalog.taskTagsInUse.map((t) => t.name), ['Client', 'IA']);
    expect(names(assignee: marc), ['Fiche de tâche']);
    expect(names(unassigned: true), ['Écran des projets'], reason: 'ni la terminée, ni la sous-tâche');

    // Retirer un tag supprime la liaison ; remettre le même ne la double pas.
    await catalogRepo.setTaskTags(ws, ids['Écran des projets']!, [client]);
    await catalogRepo.setTaskTags(ws, ids['Écran des projets']!, [client]);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(names(tagId: ia), ['Export']);
    expect(await (db.select(db.taskTags)..where((t) => t.taskId.equals(ids['Écran des projets']!))).get(), hasLength(1));

    // Un tag supprimé disparaît des tâches ; archivé, il reste affiché mais n’est plus proposé.
    await catalogRepo.updateTag(ia, archived: true);
    await catalogRepo.deleteTag(client);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(catalog.tagsOfTask(ids['Écran des projets']!), isEmpty);
    expect(catalog.tagsOfTask(ids['Export']!).single.archived, isTrue);
    expect(catalog.activeTags, isEmpty);
  });

  testWidgets('fiche : un membre crée un tag depuis la tâche, puis le retire', (tester) async {
    TasksApi.override = (_) async => const [];
    await show(tester, TaskSheetPage(taskId: ids['Écran des projets']!), manager: false);
    await tester.tap(find.text('Ajouter des tags'));
    await settle(tester);
    await tester.enterText(find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField)), 'IA');
    await settle(tester);
    await tester.tap(find.text('Créer le tag « IA »'));
    await settle(tester);
    await tester.tap(find.text('Appliquer'));
    await settle(tester);
    expect(find.text('IA'), findsOneWidget);
    final links = await tester.runAsync(() => db.select(db.taskTags).get());
    expect(links!.map((l) => l.taskId), [ids['Écran des projets']]);
    await tester.tap(find.byTooltip('Retirer le tag'));
    await settle(tester);
    expect(find.text('IA'), findsNothing);
    expect(await tester.runAsync(() => db.select(db.taskTags).get()), isEmpty);
    await close(tester);
  });

  testWidgets('liste : tags dans les pastilles, filtres Tag et Personne', (tester) async {
    await tester.runAsync(() async {
      final ia = await catalogRepo.createTag(ws, 'IA', color: '#7C3AED');
      await catalogRepo.setTaskTags(ws, ids['Écran des projets']!, [ia]);
      await plan('Fiche de tâche', assignee: marc);
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await show(tester, const TasksPage());
    expect(find.text('IA'), findsOneWidget);
    await tester.tap(find.text('Tous les tags'));
    await settle(tester);
    await tester.tap(find.text('IA').last);
    await settle(tester);
    expect(find.textContaining('Fiche de tâche'), findsNothing);
    expect(find.textContaining('Écran des projets'), findsOneWidget);
    await tester.tap(find.text('IA').first);
    await settle(tester);
    await tester.tap(find.text('Tous les tags').last);
    await settle(tester);
    await tester.tap(find.text('Toutes les personnes'));
    await settle(tester);
    await tester.tap(find.text('Marc').last);
    await settle(tester);
    expect(find.textContaining('CLK-42  Fiche de tâche'), findsOneWidget);
    expect(find.textContaining('Écran des projets'), findsNothing);
    await close(tester);
  });
}
