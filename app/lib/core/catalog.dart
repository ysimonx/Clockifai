import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/drift/database.dart';
import '../data/repositories/catalog_repository.dart';
import '../data/repositories/team_repository.dart';
import '../data/repositories/workspace_repository.dart';
import 'tickets.dart';

/// Référentiel du workspace courant, gardé en mémoire et tenu à jour par les flux Drift.
/// Les écrans résolvent projets / clients / tags / membres par identifiant sans requête.
class CatalogController extends ChangeNotifier {
  CatalogController(this.repo, this.workspaces, this.teams);

  final CatalogRepository repo;
  final WorkspaceRepository workspaces;
  final TeamRepository teams;

  String? _workspaceId;
  final _subs = <StreamSubscription<dynamic>>[];

  List<Project> projects = const [];
  List<ClientItem> clients = const [];
  List<Task> tasks = const [];
  List<Tag> tags = const [];
  List<TaskTag> taskTags = const [];
  List<WorkspaceMember> members = const [];
  List<UserGroup> groups = const [];
  List<UserGroupMember> groupMembers = const [];
  List<TeamManagerAssignment> assignments = const [];
  List<TeamScopeRow> scope = const [];

  Map<String, Project> _projectById = const {};
  Map<String, ClientItem> _clientById = const {};
  Map<String, Task> _taskById = const {};
  Map<String, Tag> _tagById = const {};
  Map<String, List<String>> _tagIdsByTask = const {};
  Map<String, WorkspaceMember> _memberByUser = const {};

  String? get workspaceId => _workspaceId;

  void bind(String? workspaceId) {
    if (workspaceId == _workspaceId) return;
    _workspaceId = workspaceId;
    for (final s in _subs) {
      s.cancel();
    }
    _subs.clear();
    projects = const [];
    clients = const [];
    tasks = const [];
    tags = const [];
    taskTags = const [];
    members = const [];
    groups = const [];
    groupMembers = const [];
    assignments = const [];
    scope = const [];
    _reindex();
    if (workspaceId == null) return;
    _subs
      ..add(repo.watchProjects(workspaceId).listen((v) => _set(() => projects = v)))
      ..add(repo.watchClients(workspaceId).listen((v) => _set(() => clients = v)))
      ..add(repo.watchTasks(workspaceId).listen((v) => _set(() => tasks = v)))
      ..add(repo.watchTags(workspaceId).listen((v) => _set(() => tags = v)))
      ..add(repo.watchTaskTags(workspaceId).listen((v) => _set(() => taskTags = v)))
      ..add(workspaces.watchMembers(workspaceId).listen((v) => _set(() => members = v)))
      ..add(teams.watchGroups(workspaceId).listen((v) => _set(() => groups = v)))
      ..add(teams.watchGroupMembers(workspaceId).listen((v) => _set(() => groupMembers = v)))
      ..add(teams.watchAssignments(workspaceId).listen((v) => _set(() => assignments = v)))
      ..add(teams.watchScope(workspaceId).listen((v) => _set(() => scope = v)));
  }

  void _set(void Function() apply) {
    apply();
    _reindex();
    notifyListeners();
  }

  void _reindex() {
    _projectById = {for (final p in projects) p.id: p};
    _clientById = {for (final c in clients) c.id: c};
    _taskById = {for (final t in tasks) t.id: t};
    _tagById = {for (final t in tags) t.id: t};
    final byTask = <String, List<String>>{};
    for (final tt in taskTags) {
      (byTask[tt.taskId] ??= []).add(tt.tagId);
    }
    _tagIdsByTask = byTask;
    _memberByUser = {for (final m in members) m.userId: m};
  }

  Project? project(String? id) => id == null ? null : _projectById[id];
  ClientItem? client(String? id) => id == null ? null : _clientById[id];
  Task? task(String? id) => id == null ? null : _taskById[id];
  Tag? tag(String id) => _tagById[id];

  /// Identifiants des étiquettes posées sur la tâche [taskId] (plan 27), supprimées comprises.
  List<String> tagIdsOf(String taskId) => _tagIdsByTask[taskId] ?? const [];

  /// Étiquettes de la tâche [taskId] encore au catalogue (archivées comprises), par nom.
  List<Tag> tagsOfTask(String taskId) =>
      [for (final id in tagIdsOf(taskId)) ?tag(id)]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  /// Étiquettes posées sur au moins une tâche, par nom (filtre de la liste des tâches).
  List<Tag> get taskTagsInUse => {for (final tt in taskTags) ?tag(tt.tagId)}.toList()
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  WorkspaceMember? memberOf(String userId) => _memberByUser[userId];
  ClientItem? clientOfProject(String? projectId) => client(project(projectId)?.clientId);

  /// Agents Claude (plan 10) : membres techniques, un par pilote, qui ne pointent pas.
  bool isAgent(String? userId) => userId != null && memberOf(userId)?.kind == 'agent';
  List<WorkspaceMember> get humans => members.where((m) => m.kind != 'agent').toList();
  List<WorkspaceMember> get agents => members.where((m) => m.kind == 'agent').toList();
  List<WorkspaceMember> agentsOf(String? pilotId) =>
      pilotId == null ? const [] : members.where((m) => m.kind == 'agent' && m.agentOwnerId == pilotId).toList();

  List<Project> get activeProjects => projects.where((p) => !p.archived).toList();
  List<Tag> get activeTags => tags.where((t) => !t.archived).toList();
  /// Tâches actives de premier niveau d'un projet ; leurs sous-tâches : [subtasksOf] (plans/16-sous-taches.md).
  List<Task> tasksOf(String? projectId) =>
      tasks.where((t) => t.projectId == projectId && t.parentId == null && t.status == 'active').toList();

  /// Sous-tâches actives d'une tâche.
  List<Task> subtasksOf(String? taskId) =>
      taskId == null ? const [] : tasks.where((t) => t.parentId == taskId && t.status == 'active').toList();

  /// La tâche active d'un ticket (plans/19-tickets-clients.md), retrouvée par sa clé (sans tenir compte de la casse),
  /// sinon par son URL ; dans [projectId] s'il est donné, sinon dans tout l'espace. [withDone] : à défaut, sa tâche
  /// terminée (plans/20-cloture-des-taches.md).
  Task? ticketTask(TicketRef ticket, {String? projectId, bool withDone = false}) => byStatus(tasks.where((t) =>
          t.parentId == null &&
          (withDone || t.status == 'active') &&
          (projectId == null || t.projectId == projectId) &&
          isTicket(ticket, key: t.ticketKey, url: t.ticketUrl)))
      .firstOrNull;

  /// Les tâches actives d'abord, puis les terminées, chacune dans l'ordre d'origine.
  static List<Task> byStatus(Iterable<Task> tasks) =>
      [...tasks.where((t) => t.status == 'active'), ...tasks.where((t) => t.status != 'active')];

  /// La tâche de premier niveau : la tâche elle-même, ou le parent d'une sous-tâche.
  Task? rootTask(String? id) {
    final t = task(id);
    return t?.parentId == null ? t : (task(t!.parentId) ?? t);
  }

  /// « Tâche › Sous-tâche », ou le nom de la tâche.
  String? taskPath(String? id) {
    final t = task(id);
    if (t == null) return null;
    final parent = task(t.parentId);
    return parent == null ? t.name : '${parent.name} › ${t.name}';
  }

  /// Libellés des lignes d'une facture tirée du temps : projets, et tâches en « Tâche › Sous-tâche ».
  Map<String, String> get projectNames => {for (final p in projects) p.id: p.name};
  Map<String, String> get taskPaths => {for (final t in tasks) t.id: taskPath(t.id)!};

  /// Membres actifs d'un groupe.
  List<WorkspaceMember> membersOfGroup(String groupId) => [
        for (final gm in groupMembers)
          if (gm.groupId == groupId) ?memberOf(gm.userId),
      ];

  /// Collaborateurs (humains) encadrés par [managerId] (périmètre calculé par le serveur).
  /// Les lignes qui visent un agent (pilote, ou chef du pilote) n'en font pas un chef d'équipe (plan 10, D15).
  Set<String> managedBy(String? managerId) => managerId == null
      ? const {}
      : {for (final s in scope) if (s.managerId == managerId && !isAgent(s.userId)) s.userId};

  /// Agents dont [userId] voit le temps : le sien, et ceux des personnes qu'il encadre (D15).
  Set<String> agentsSeenBy(String? userId) => userId == null
      ? const {}
      : {for (final s in scope) if (s.managerId == userId && isAgent(s.userId)) s.userId};

  /// Chefs d'équipe de [userId] (aucun pour un agent : il suit son pilote).
  List<WorkspaceMember> managersOf(String userId) => isAgent(userId)
      ? const []
      : [
          for (final s in scope)
            if (s.userId == userId) ?memberOf(s.managerId),
        ];

  /// Taux horaire applicable : projet, sinon membre.
  int? rateFor({required String? projectId, required String userId}) =>
      project(projectId)?.hourlyRateCents ?? memberOf(userId)?.hourlyRateCents;

  /// Taux d'une entrée : celui posé à la saisie, sinon le taux applicable aujourd'hui (entrée saisie avant que le
  /// projet ou le membre ait un taux). Même règle dans les factures et les exports.
  int? entryRate(TimeEntry e) => e.hourlyRateCents ?? rateFor(projectId: e.projectId, userId: e.userId);

  /// Facturable par défaut : selon le projet. Pour un agent Claude, l'exception du projet, sinon le réglage
  /// du workspace ([agentBilling] `never` : jamais), comme `entry_defaults` côté serveur (plan 10, D16).
  bool billableFor({required String? projectId, required String userId, String? agentBilling}) {
    final p = project(projectId);
    if (isAgent(userId) && p?.agentBillable != null) return p!.agentBillable!;
    if (isAgent(userId) && agentBilling == 'never') return false;
    return p?.billableDefault ?? true;
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }
}
