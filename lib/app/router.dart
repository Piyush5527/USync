import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/presentation/auth_providers.dart';
import '../features/auth/presentation/welcome_screen.dart';
import '../features/events/domain/event.dart';
import '../features/events/presentation/event_details_screen.dart';
import '../features/events/presentation/event_form_screen.dart';
import '../features/events/presentation/events_screen.dart';
import '../features/rooms/presentation/create_room_screen.dart';
import '../features/rooms/presentation/join_room_screen.dart';
import '../features/rooms/presentation/room_details_screen.dart';
import '../features/rooms/presentation/rooms_screen.dart';
import '../features/settings/presentation/settings_screen.dart';
import '../shared/widgets/widgets.dart';
import 'main_shell.dart';

abstract final class AppRoutes {
  static const splash = '/splash';
  static const welcome = '/welcome';
  static const events = '/events';
  static const settings = '/settings';
  static const newEvent = '/events/new';
  static const rooms = '/rooms';
  static const newRoom = '/rooms/new';
  static const joinRoom = '/rooms/join';
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen(authStateProvider, (_, __) => refresh.value++);
  ref.onDispose(refresh.dispose);

  final rootKey = GlobalKey<NavigatorState>();

  String? redirect(BuildContext context, GoRouterState state) {
    final auth = ref.read(authStateProvider);
    final location = state.matchedLocation;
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
        path: AppRoutes.splash,
        builder: (_, __) => const Scaffold(body: LoadingView()),
      ),
      GoRoute(
        path: AppRoutes.welcome,
        builder: (_, __) => const WelcomeScreen(),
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
              path: AppRoutes.settings,
              builder: (_, __) => const SettingsScreen(),
            ),
          ]),
        ],
      ),
      GoRoute(
        path: AppRoutes.newEvent,
        parentNavigatorKey: rootKey,
        builder: (_, state) => EventFormScreen(
          initialCategory: EventCategory.values
              .asNameMap()[state.uri.queryParameters['category']],
        ),
      ),
      GoRoute(
        path: AppRoutes.newRoom,
        parentNavigatorKey: rootKey,
        builder: (_, __) => const CreateRoomScreen(),
      ),
      GoRoute(
        path: AppRoutes.joinRoom,
        parentNavigatorKey: rootKey,
        builder: (_, __) => const JoinRoomScreen(),
      ),
      GoRoute(
        path: '${AppRoutes.rooms}/:id',
        parentNavigatorKey: rootKey,
        builder: (_, state) =>
            RoomDetailsScreen(roomId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '${AppRoutes.events}/:id',
        parentNavigatorKey: rootKey,
        builder: (_, state) =>
            EventDetailsScreen(eventId: state.pathParameters['id']!),
        routes: [
          GoRoute(
            path: 'edit',
            parentNavigatorKey: rootKey,
            builder: (_, state) =>
                EventFormScreen(eventId: state.pathParameters['id']),
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
