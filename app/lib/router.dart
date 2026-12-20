import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'core/session.dart';
import 'core/widgets/app_shell.dart';
import 'features/approvals/approvals_page.dart';
import 'features/auth/login_page.dart';
import 'features/calendar/calendar_page.dart';
import 'features/clients/clients_page.dart';
import 'features/integrations/connect_page.dart';
import 'features/invoices/invoices_page.dart';
import 'features/kiosk/kiosk_page.dart';
import 'features/projects/projects_page.dart';
import 'features/reports/reports_page.dart';
import 'features/schedule/schedule_page.dart';
import 'features/settings/settings_page.dart';
import 'features/tasks/task_sheet_page.dart';
import 'features/tasks/tasks_page.dart';
import 'features/tags/tags_page.dart';
import 'features/team/team_page.dart';
import 'features/team_entry/team_entry_page.dart';
import 'features/time_off/time_off_page.dart';
import 'features/time_entries/time_entries_page.dart';
import 'features/timesheet/timesheet_page.dart';
import 'features/today/today_page.dart';

/// Adresse reprise après la connexion : le lien d'un poste (plans/21-installation-simple-du-plugin.md) ou la fiche
/// d'une tâche (issue #5 : `url` rendue par l'API des tâches). Un chemin interne seulement, jamais une autre adresse.
bool resumesAfterLogin(String path) =>
    !path.startsWith('//') && !path.contains('://') && (path.startsWith('/connect/') || path.startsWith('/tasks/'));

GoRouter buildRouter(SessionController session) {
  Page<void> page(Widget child) => NoTransitionPage(child: child);

  return GoRouter(
    // Accueil : la journée (plans/13-ux-moderne.md, lot 2) ; « Suivi du temps » reste la liste complète.
    initialLocation: '/today',
    refreshListenable: session,
    redirect: (context, state) {
      final atLogin = state.matchedLocation == '/login';
      // Le mode kiosque fonctionne sans compte utilisateur (jeton d'appareil).
      if (state.matchedLocation == '/kiosk') return null;
      final link = resumesAfterLogin(state.matchedLocation) ? state.matchedLocation : null;
      if (!session.isSignedIn) {
        if (atLogin) return null;
        return link == null ? '/login' : Uri(path: '/login', queryParameters: {'next': link}).toString();
      }
      if (atLogin || state.matchedLocation == '/auth/callback') {
        final next = state.uri.queryParameters['next'];
        return next != null && resumesAfterLogin(next) ? next : '/today';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (_, _) => const LoginPage()),
      GoRoute(path: '/kiosk', builder: (_, _) => const KioskPage()),
      GoRoute(path: '/connect/:code', builder: (_, state) => ConnectComputerPage(code: state.pathParameters['code']!)),
      // Retour des liens magiques / confirmations (web) : supabase_flutter lit le code dans l'URL.
      GoRoute(path: '/auth/callback', builder: (_, _) => const Scaffold(body: Center(child: CircularProgressIndicator()))),
      ShellRoute(
        builder: (context, state, child) => AppShell(location: state.uri.path, child: child),
        routes: [
          // Personne affichée (?user=…) : un collaborateur ou son agent Claude, comme dans la grille et le calendrier.
          GoRoute(
            path: '/',
            pageBuilder: (_, state) {
              final user = state.uri.queryParameters['user'];
              return page(TimeEntriesPage(key: ValueKey(user), initialUserId: user));
            },
          ),
          GoRoute(
            path: '/today',
            pageBuilder: (_, state) {
              final day = DateTime.tryParse(state.uri.queryParameters['day'] ?? '');
              return page(TodayPage(key: ValueKey(day), initialDay: day));
            },
          ),
          // La semaine : grille, liste (?view=list) ou calendrier, la même semaine (?week=2026-10-19) et la même
          // personne (?user=…).
          GoRoute(
            path: '/timesheet',
            pageBuilder: (_, state) {
              final week = DateTime.tryParse(state.uri.queryParameters['week'] ?? '');
              final view = state.uri.queryParameters['view'] == 'list' ? 'list' : 'grid';
              final user = state.uri.queryParameters['user'];
              return page(TimesheetPage(key: ValueKey('$view $week $user'), initialWeek: week, view: view, initialUserId: user));
            },
          ),
          GoRoute(
            path: '/calendar',
            pageBuilder: (_, state) {
              final week = DateTime.tryParse(state.uri.queryParameters['week'] ?? '');
              final user = state.uri.queryParameters['user'];
              return page(CalendarPage(key: ValueKey('$week $user'), initialWeek: week, initialUserId: user));
            },
          ),
          GoRoute(path: '/reports', pageBuilder: (_, _) => page(const ReportsPage())),
          GoRoute(path: '/schedule', pageBuilder: (_, _) => page(const SchedulePage())),
          GoRoute(path: '/team-entry', pageBuilder: (_, _) => page(const TeamEntryPage())),
          GoRoute(path: '/time-off', pageBuilder: (_, _) => page(const TimeOffPage())),
          GoRoute(path: '/approvals', pageBuilder: (_, _) => page(const ApprovalsPage())),
          GoRoute(path: '/invoices', pageBuilder: (_, _) => page(const InvoicesPage())),
          GoRoute(path: '/projects', pageBuilder: (_, _) => page(const ProjectsPage())),
          // Tâches (plans/23-fiche-de-tache.md) : la liste, et la fiche d'une tâche ; ?from= : la page du retour.
          GoRoute(path: '/tasks', pageBuilder: (_, _) => page(const TasksPage())),
          GoRoute(
            path: '/tasks/:id',
            pageBuilder: (_, state) {
              final id = state.pathParameters['id']!;
              final from = state.uri.queryParameters['from'];
              final local = from != null && from.startsWith('/') && !from.startsWith('//');
              return page(TaskSheetPage(key: ValueKey(id), taskId: id, from: local ? from : null));
            },
          ),
          GoRoute(path: '/clients', pageBuilder: (_, _) => page(const ClientsPage())),
          GoRoute(path: '/tags', pageBuilder: (_, _) => page(const TagsPage())),
          GoRoute(path: '/team', pageBuilder: (_, _) => page(const TeamPage())),
          GoRoute(path: '/settings', pageBuilder: (_, _) => page(const SettingsPage())),
        ],
      ),
    ],
  );
}
