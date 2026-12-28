import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/about/presentation/about_screen.dart';
import '../features/auth/presentation/auth_providers.dart';
import '../features/auth/presentation/welcome_screen.dart';
import '../features/events/presentation/event_details_screen.dart';
import '../features/events/presentation/events_screen.dart';
import '../features/rooms/presentation/room_details_screen.dart';
import '../features/rooms/presentation/rooms_screen.dart';
import '../features/lists/presentation/list_screen.dart';
import '../features/lists/presentation/lists_screen.dart';
import '../features/maintenance/presentation/maintenance_screen.dart';
import '../features/messages/presentation/room_chat_screen.dart';
import 'providers.dart';
import '../features/reminders/presentation/alarm_screen.dart';
import '../features/settings/presentation/settings_screen.dart';
import '../shared/widgets/widgets.dart';
import 'main_shell.dart';

abstract final class AppRoutes {
  static const splash = '/splash';
  static const welcome = '/welcome';
  static const events = '/events';
  static const settings = '/settings';
  static const rooms = '/rooms';
  static const about = '/about';
  static const lists = '/lists';
  static const maintenance = '/maintenance';
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen(authStateProvider, (_, __) => refresh.value++);
  ref.listen(maintenanceProvider, (_, __) => refresh.value++);
  ref.onDispose(refresh.dispose);

  final rootKey = GlobalKey<NavigatorState>();

  String? redirect(BuildContext context, GoRouterState state) {
    final auth = ref.read(authStateProvider);
    final location = state.matchedLocation;
    if (ref.read(maintenanceProvider).isOn) {
      // A ringing alarm can still be dismissed.
      return location == AppRoutes.maintenance || location.startsWith('/alarm/')
          ? null
          : AppRoutes.maintenance;
    }
    if (location == AppRoutes.maintenance) return AppRoutes.events;
    if (auth.isLoading) {
      return location == AppRoutes.splash ? null : AppRoutes.splash;
    }
    if (auth.valueOrNull == null) {
      return location == AppRoutes.welcome ? null : AppRoutes.welcome;
    }
    if (location == AppRoutes.welcome || location == AppRoutes.splash) {
      return AppRoutes.events;
    }
    return null;
  }

  final router = GoRouter(
    navigatorKey: rootKey,
    initialLocation: AppRoutes.events,
    refreshListenable: refresh,
    redirect: redirect,
    routes: [
      GoRoute(
        path: '/alarm/:key',
        parentNavigatorKey: rootKey,
        builder: (_, state) =>
            AlarmScreen(reminderKey: state.pathParameters['key']!),
      ),
      GoRoute(
        path: AppRoutes.about,
        parentNavigatorKey: rootKey,
        builder: (_, __) => const AboutScreen(),
      ),
      GoRoute(
        path: AppRoutes.maintenance,
        builder: (_, __) => const DoubleBackToExit(child: MaintenanceScreen()),
      ),
      GoRoute(
        path: AppRoutes.splash,
        builder: (_, __) => const Scaffold(body: LoadingView()),
      ),
      GoRoute(
        path: AppRoutes.welcome,
        builder: (_, __) => const DoubleBackToExit(child: WelcomeScreen()),
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, __, shell) => MainShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(
              path: AppRoutes.events,
              builder: (_, __) => const EventsScreen(),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: AppRoutes.rooms,
              builder: (_, __) => const RoomsScreen(),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: AppRoutes.lists,
              builder: (_, __) => const ListsScreen(),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: AppRoutes.settings,
              builder: (_, __) => const SettingsScreen(),
            ),
          ]),
        ],
      ),
      GoRoute(
        path: '${AppRoutes.rooms}/:id',
        parentNavigatorKey: rootKey,
        builder: (_, state) =>
            RoomChatScreen(roomId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '${AppRoutes.rooms}/:id/info',
        parentNavigatorKey: rootKey,
        builder: (_, state) =>
            RoomDetailsScreen(roomId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '${AppRoutes.lists}/:id',
        parentNavigatorKey: rootKey,
        builder: (_, state) =>
            TodoListScreen(listId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '${AppRoutes.events}/:id',
        parentNavigatorKey: rootKey,
        builder: (_, state) =>
            EventDetailsScreen(eventId: state.pathParameters['id']!),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
