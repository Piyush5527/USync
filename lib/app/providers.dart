import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'theme/app_theme.dart';
import 'theme/app_skin.dart';
import 'theme/theme_mode_store.dart';

import '../core/logging/app_logger.dart';
import '../core/time/clock.dart';
import '../core/time/time_zone_service.dart';
import '../core/utils/id_generator.dart';
import '../features/auth/data/demo_account_service.dart';
import '../features/lists/data/in_memory_todo_repository.dart';
import '../features/maintenance/data/in_memory_maintenance_service.dart';
import '../features/maintenance/domain/maintenance_service.dart';
import '../features/lists/domain/todo_repository.dart';
import '../features/photos/data/device_photo_picker.dart';
import '../features/photos/data/in_memory_photo_service.dart';
import '../features/photos/domain/photo_service.dart';
import '../features/auth/data/demo_auth_repository.dart';
import '../features/auth/domain/account_service.dart';
import '../features/auth/domain/auth_repository.dart';
import '../features/calendar_sync/data/in_memory_calendar.dart';
import '../features/calendar_sync/domain/calendar_api.dart';
import '../features/calendar_sync/domain/calendar_sync_engine.dart';
import '../features/calendar_sync/domain/calendar_sync_store.dart';
import '../features/events/data/event_local_data_source.dart';
import '../features/events/data/event_repository_impl.dart';
import '../features/events/domain/event_repository.dart';
import '../features/events/domain/event_use_cases.dart';
import '../features/events/domain/event_validator.dart';
import '../features/home_widget/domain/home_widget_service.dart';
import '../features/messages/data/in_memory_message_repository.dart';
import '../features/messages/domain/message_repository.dart';
import '../features/rooms/data/in_memory_room_service.dart';
import '../features/rooms/domain/invite_code_store.dart';
import '../features/rooms/domain/room_actions.dart';
import '../features/rooms/domain/room_repository.dart';
import '../features/reminders/domain/reminder_scheduler.dart';

/// Composition root. Platform-bound values are supplied in `main()`;
/// tests override any provider here with a fake.

final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('Override in main()'),
);

final timeZoneServiceProvider = Provider<TimeZoneService>(
  (ref) => throw UnimplementedError('Override in main()'),
);

final clockProvider = Provider<Clock>((ref) => const SystemClock());

final idGeneratorProvider = Provider<IdGenerator>((ref) => RandomIdGenerator());

final loggerProvider = Provider<AppLogger>((ref) => const DebugAppLogger());

final authRepositoryProvider =
    Provider<AuthRepository>((ref) => DemoAuthRepository());

/// One in-memory backend shared by the room read and command providers.
/// Used in demo mode and tests; Firebase mode overrides both providers.
final _demoRoomServiceProvider = Provider<InMemoryRoomService>(
  (ref) => InMemoryRoomService(
    currentUser: () => ref.read(authRepositoryProvider).currentUser,
    clock: ref.watch(clockProvider),
    ids: ref.watch(idGeneratorProvider),
  ),
);

final roomRepositoryProvider = Provider<RoomRepository>(
  (ref) => ref.watch(_demoRoomServiceProvider),
);

final roomActionsProvider = Provider<RoomActions>(
  (ref) => ref.watch(_demoRoomServiceProvider),
);

final accountServiceProvider =
    Provider<AccountService>((ref) => DemoAccountService());

final maintenanceServiceProvider =
    Provider<MaintenanceService>((ref) => InMemoryMaintenanceService());

final maintenanceProvider =
    NotifierProvider<MaintenanceController, MaintenanceStatus>(
        MaintenanceController.new);

class MaintenanceController extends Notifier<MaintenanceStatus> {
  @override
  MaintenanceStatus build() {
    final service = ref.watch(maintenanceServiceProvider);
    final sub = service.changes.listen((status) => state = status);
    ref.onDispose(sub.cancel);
    return service.current;
  }
}

final todoRepositoryProvider = Provider<TodoRepository>(
  (ref) => InMemoryTodoRepository(
    currentUser: () => ref.read(authRepositoryProvider).currentUser,
    rooms: ref.watch(roomRepositoryProvider),
  ),
);

final photoServiceProvider = Provider<PhotoService>(
  (ref) => InMemoryPhotoService(
    currentUser: () => ref.read(authRepositoryProvider).currentUser,
    rooms: ref.watch(roomRepositoryProvider),
  ),
);

final photoPickerProvider =
    Provider<PhotoPicker>((ref) => const DevicePhotoPicker());

/// A pretend calendar until Firebase mode supplies Google's.
final calendarAuthProvider = Provider<CalendarAuth>(
  (ref) => InMemoryCalendar(clock: ref.watch(clockProvider)),
);

final calendarSyncStoreProvider =
    Provider<CalendarSyncStore>((ref) => InMemoryCalendarSyncStore());

final calendarSyncEngineProvider = Provider<CalendarSyncEngine>(
  (ref) => CalendarSyncEngine(
    events: ref.watch(eventRepositoryProvider),
    store: ref.watch(calendarSyncStoreProvider),
    clock: ref.watch(clockProvider),
    zones: ref.watch(timeZoneServiceProvider),
    logger: ref.watch(loggerProvider),
  ),
);

/// Overridden in `main()` with the device implementations.
final reminderSchedulerProvider =
    Provider<ReminderScheduler>((ref) => const NoopReminderScheduler());

final acknowledgementStoreProvider =
    Provider<AcknowledgementStore>((ref) => InMemoryAcknowledgementStore());

final messageRepositoryProvider = Provider<MessageRepository>(
  (ref) => InMemoryMessageRepository(
    currentUser: () => ref.read(authRepositoryProvider).currentUser,
    rooms: ref.watch(roomRepositoryProvider),
    clock: ref.watch(clockProvider),
    ids: ref.watch(idGeneratorProvider),
  ),
);

final pushServiceProvider = Provider<PushService>((ref) => NoopPushService());

final inviteCodeStoreProvider =
    Provider<InviteCodeStore>((ref) => InMemoryInviteCodeStore());

final homeWidgetServiceProvider =
    Provider<HomeWidgetService>((ref) => const NoopHomeWidgetService());

final themeModeStoreProvider =
    Provider<ThemeModeStore>((ref) => InMemoryThemeModeStore());

final themeModeProvider =
    NotifierProvider<ThemeModeController, ThemeMode>(ThemeModeController.new);

class ThemeModeController extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ref.watch(themeModeStoreProvider).load();

  Future<void> set(ThemeMode mode) async {
    state = mode;
    await ref.read(themeModeStoreProvider).save(mode);
  }
}

final skinProvider =
    NotifierProvider<SkinController, AppSkin>(SkinController.new);

class SkinController extends Notifier<AppSkin> {
  @override
  AppSkin build() => ref.watch(themeModeStoreProvider).loadSkin();

  Future<void> set(AppSkin skin) async {
    state = skin;
    await ref.read(themeModeStoreProvider).saveSkin(skin);
  }
}

/// Set in `main()`; null keeps the platform font.
final fontProvider = Provider<FontBuilder?>((ref) => null);

final alarmPreferenceProvider =
    Provider<AlarmPreference>((ref) => InMemoryAlarmPreference());

final eventLocalDataSourceProvider = Provider<EventLocalDataSource>(
  (ref) =>
      SharedPrefsEventLocalDataSource(ref.watch(sharedPreferencesProvider)),
);

final eventRepositoryProvider = Provider<EventRepository>(
  (ref) => EventRepositoryImpl(
    ref.watch(eventLocalDataSourceProvider),
    ref.watch(loggerProvider),
  ),
);

final eventValidatorProvider = Provider<EventValidator>(
  (ref) => EventValidator(
    ref.watch(timeZoneServiceProvider),
    ref.watch(clockProvider),
  ),
);

final saveEventUseCaseProvider = Provider<SaveEventUseCase>(
  (ref) => SaveEventUseCase(
    repository: ref.watch(eventRepositoryProvider),
    validator: ref.watch(eventValidatorProvider),
    clock: ref.watch(clockProvider),
    ids: ref.watch(idGeneratorProvider),
  ),
);

final deleteEventUseCaseProvider = Provider<DeleteEventUseCase>(
  (ref) => DeleteEventUseCase(
    repository: ref.watch(eventRepositoryProvider),
    clock: ref.watch(clockProvider),
  ),
);

final setEventDoneUseCaseProvider = Provider<SetEventDoneUseCase>(
  (ref) => SetEventDoneUseCase(
    repository: ref.watch(eventRepositoryProvider),
    clock: ref.watch(clockProvider),
  ),
);
