import 'package:clockifai/core/billing_time.dart' show DurationRule;
import 'package:clockifai/data/drift/database.dart';
import 'package:clockifai/data/repositories/catalog_repository.dart';
import 'package:clockifai/data/repositories/modules_repository.dart';
import 'package:clockifai/data/repositories/time_entry_repository.dart';
import 'package:clockifai/features/projects/budget_watch.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

class TestDb extends AppDatabase {
  TestDb() : super(NativeDatabase.memory());
  @override
  MigrationStrategy get migration => MigrationStrategy(onCreate: (m) => m.createAll());
}

const ws = 'ws-1';
const me = 'user-1';

void main() {
  late TestDb db;
  late CatalogRepository catalog;
  late TimeEntryRepository entries;
  late ModulesRepository modules;

  setUp(() {
    db = TestDb();
    catalog = CatalogRepository(db);
    entries = TimeEntryRepository(db);
    modules = ModulesRepository(db);
  });
  tearDown(() => db.close());

  Future<void> add(String? project, int hours, {String? task, int? rate, bool billable = true, bool running = false}) =>
      running
          ? entries.start(workspaceId: ws, userId: me, draft: EntryDraft(projectId: project, taskId: task), maxRunning: 0)
          : entries.createManual(
              workspaceId: ws,
              userId: me,
              draft: EntryDraft(projectId: project, taskId: task, hourlyRateCents: rate, billable: billable),
              start: DateTime.utc(2026, 10, 1, 8),
              end: DateTime.utc(2026, 10, 1, 8 + hours),
            );

  Future<BudgetUsage> usage({DurationRule rule = DurationRule.none, DateTime? now}) async => budgetUsage(
        entries: await entries.watchBudgetEntries(ws).first,
        credits: await modules.watchBudgetCredits(ws).first,
        projects: await db.select(db.projects).get(),
        memberRate: (_) => 5000,
        rule: rule,
        now: now,
      );

  test('consommation : temps facturable, montant au taux de l\'entrée, sinon du projet, sinon du membre', () async {
    final withRate = await catalog.createProject(
        ws, ProjectsCompanion.insert(workspaceId: ws, name: 'Régie', hourlyRateCents: const Value(8000)));
    final noRate = await catalog.createProject(ws, ProjectsCompanion.insert(workspaceId: ws, name: 'Forfait'));
    final task = await catalog.createTask(ws, noRate, 'Montage');
    await add(withRate, 2); // 2 × 80
    await add(withRate, 1, rate: 10000); // 1 × 100
    await add(withRate, 3, billable: false); // suivi, pas consommé
    await add(noRate, 2, task: task); // 2 × 50 (membre)
    await add(noRate, 1, running: true); // en cours : ignorée
    final u = await usage();
    expect(u.tracked[withRate], 6 * 3600);
    expect(u.projects[withRate], (seconds: 3 * 3600, amountCents: 26000));
    expect(u.projects[noRate], (seconds: 2 * 3600, amountCents: 10000));
    expect(u.tasks, {task: 2 * 3600});
  });

  test('règle de durée : minimum par séance, par personne et par client (plan 22)', () async {
    final acme = await catalog.createClient(ws, name: 'Acme');
    final other = await catalog.createClient(ws, name: 'Autre');
    final a = await catalog.createProject(ws, ProjectsCompanion.insert(workspaceId: ws, name: 'A', clientId: Value(acme)));
    final b = await catalog.createProject(ws, ProjectsCompanion.insert(workspaceId: ws, name: 'B', clientId: Value(acme)));
    final c = await catalog.createProject(ws, ProjectsCompanion.insert(workspaceId: ws, name: 'C', clientId: Value(other)));
    Future<void> slot(String project, int fromMin, int toMin) => entries.createManual(
          workspaceId: ws,
          userId: me,
          draft: EntryDraft(projectId: project),
          start: DateTime.utc(2026, 10, 1, 8, fromMin),
          end: DateTime.utc(2026, 10, 1, 8, toMin),
        );
    await slot(a, 0, 10);
    await slot(b, 20, 30); // même client, même séance : le complément va à la première entrée
    await slot(c, 25, 35); // autre client : sa propre séance
    final u = await usage(rule: const DurationRule(60, minimum: true));
    expect(u.projects[a]!.seconds, 50 * 60);
    expect(u.projects[b]!.seconds, 10 * 60);
    expect(u.projects[c]!.seconds, 60 * 60);
    expect(u.tracked[a], 10 * 60); // le suivi reste brut
    final nearest = await usage(rule: const DurationRule(15));
    expect(nearest.projects[a]!.seconds, 15 * 60);
  });

  test('forfait mensuel : le mois en cours seulement ; les tâches comptent depuis le début', () async {
    final monthly = await catalog.createProject(ws,
        ProjectsCompanion.insert(workspaceId: ws, name: 'Maintenance', budgetHours: const Value(10), budgetPeriod: const Value('month')));
    final task = await catalog.createTask(ws, monthly, 'Mises à jour');
    Future<void> on(DateTime day, int hours) => entries.createManual(
        workspaceId: ws, userId: me, draft: EntryDraft(projectId: monthly, taskId: task), start: day, end: day.add(Duration(hours: hours)));
    await on(DateTime.utc(2026, 11, 15, 9), 4);
    await on(DateTime.utc(2026, 12, 2, 9), 9);
    final u = await usage(now: DateTime(2026, 12, 8, 12));
    expect(u.projects[monthly]!.seconds, 9 * 3600);
    expect(u.tasks[task], 13 * 3600);
    expect(u.tracked[monthly], 13 * 3600);
    final alerts = budgetWatch(projects: await db.select(db.projects).get(), tasks: const [], usage: u);
    expect([for (final a in alerts) (a.kind, a.monthly, a.percent)], [(BudgetKind.hours, true, 90)]);
  });

  test('carnet d\'heures : recharges, solde dépassé, champ heures ignoré', () async {
    final prepaid = await catalog.createProject(ws,
        ProjectsCompanion.insert(workspaceId: ws, name: 'Carnet', budgetHours: const Value(100), budgetPeriod: const Value('prepaid')));
    final empty = await catalog.createProject(
        ws, ProjectsCompanion.insert(workspaceId: ws, name: 'Vide', budgetPeriod: const Value('prepaid')));
    await modules.addBudgetCredit(ws, prepaid, day: DateTime(2026, 9, 1), seconds: 5 * 3600, amountCents: 40000, note: ' Lot 1 ');
    final gone = await modules.addBudgetCredit(ws, prepaid, day: DateTime(2026, 9, 2), seconds: 20 * 3600);
    await modules.addBudgetCredit(ws, prepaid, day: DateTime(2026, 10, 1), seconds: 3 * 3600);
    await modules.deleteBudgetCredit(gone);
    final credits = await modules.watchBudgetCredits(ws, projectId: prepaid).first;
    expect([for (final c in credits) (c.creditedOn, c.seconds, c.amountCents, c.note)],
        [('2026-09-01', 5 * 3600, 40000, 'Lot 1'), ('2026-10-01', 3 * 3600, null, null)]);
    await add(prepaid, 9);
    await add(empty, 1);
    final u = await usage();
    expect(u.credits, {prepaid: 8 * 3600});
    final alerts = budgetWatch(projects: await db.select(db.projects).get(), tasks: const [], usage: u);
    expect([for (final a in alerts) (a.kind, a.name, a.used, a.budget)], [(BudgetKind.prepaid, 'Carnet', 9 * 3600, 8 * 3600)]);
  });

  test('à surveiller : seuil de 80 %, montant, estimation avec sous-tâches, archivés et tâches finies écartés', () async {
    final big = await catalog.createProject(ws,
        ProjectsCompanion.insert(workspaceId: ws, name: 'Chantier', budgetHours: const Value(10), budgetAmountCents: const Value(100000)));
    final calm = await catalog.createProject(ws, ProjectsCompanion.insert(workspaceId: ws, name: 'Calme', budgetHours: const Value(10)));
    final old = await catalog.createProject(
        ws, ProjectsCompanion.insert(workspaceId: ws, name: 'Ancien', budgetHours: const Value(1), archived: const Value(true)));
    final montage = await catalog.createTask(ws, big, 'Montage');
    final niveau = await catalog.createTask(ws, big, 'Niveau 3', parentId: montage);
    final done = await catalog.createTask(ws, big, 'Fini');
    await (db.update(db.tasks)..where((t) => t.id.equals(montage))).write(const TasksCompanion(estimateSeconds: Value(4 * 3600)));
    await (db.update(db.tasks)..where((t) => t.id.equals(done)))
        .write(const TasksCompanion(estimateSeconds: Value(3600), status: Value('done')));
    final alerts = budgetWatch(
      projects: await db.select(db.projects).get(),
      tasks: await db.select(db.tasks).get(),
      usage: BudgetUsage(
        projects: {big: (seconds: 11 * 3600, amountCents: 85000), calm: (seconds: 7 * 3600, amountCents: 0), old: (seconds: 9 * 3600, amountCents: 0)},
        tasks: {montage: 2 * 3600, niveau: 3600 + 1800, done: 7200},
      ),
    );
    expect([for (final a in alerts) (a.kind, a.name, a.percent)], [
      (BudgetKind.hours, 'Chantier', 110),
      (BudgetKind.estimate, 'Montage', 87), // 3 h 30 sur 4 h, sous-tâche comprise
      (BudgetKind.amount, 'Chantier', 85),
    ]);
    expect(alerts[1].projectName, 'Chantier');
  });
}
