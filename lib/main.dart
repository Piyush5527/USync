import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'app/firebase_overrides.dart';
import 'app/providers.dart';
import 'app/theme/theme_mode_store.dart';
import 'core/logging/app_logger.dart';
import 'core/time/clock.dart';
import 'core/time/time_zone_service.dart';
import 'features/calendar_sync/data/prefs_calendar_sync_store.dart';
import 'features/home_widget/data/android_home_widget_service.dart';
import 'features/maintenance/data/remote_config_maintenance_service.dart';
import 'features/messages/data/fcm_push_service.dart';
import 'features/reminders/data/local_notification_scheduler.dart';
import 'features/reminders/data/prefs_acknowledgement_store.dart';
import 'features/reminders/data/prefs_alarm_preference.dart';
import 'features/rooms/data/prefs_invite_code_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final zones = await TzTimeZoneService.fromDevice();
  final firebaseReady = await _initFirebase(const DebugAppLogger());

  final reminders = await LocalNotificationScheduler.create();

  // Before anything reads the database, in case the kill switch is on.
  RemoteConfigMaintenanceService? maintenance;
  if (firebaseReady) {
    maintenance = RemoteConfigMaintenanceService(
      FirebaseRemoteConfig.instance,
      (online) => online
          ? FirebaseFirestore.instance.enableNetwork()
          : FirebaseFirestore.instance.disableNetwork(),
      const DebugAppLogger(),
    );
    await maintenance.start();
  }

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        timeZoneServiceProvider.overrideWithValue(zones),
        reminderSchedulerProvider.overrideWithValue(reminders),
        acknowledgementStoreProvider
            .overrideWithValue(PrefsAcknowledgementStore()),
        alarmPreferenceProvider.overrideWithValue(PrefsAlarmPreference(prefs)),
        themeModeStoreProvider.overrideWithValue(PrefsThemeModeStore(prefs)),
        inviteCodeStoreProvider.overrideWithValue(
            PrefsInviteCodeStore(prefs, const SystemClock())),
        calendarSyncStoreProvider
            .overrideWithValue(PrefsCalendarSyncStore(prefs)),
        homeWidgetServiceProvider.overrideWithValue(AndroidHomeWidgetService()),
        fontProvider.overrideWithValue(GoogleFonts.hankenGroteskTextTheme),
        if (firebaseReady) ...firebaseOverrides(),
        if (maintenance != null)
          maintenanceServiceProvider.overrideWithValue(maintenance),
      ],
      child: const UsyncApp(),
    ),
  );
}

/// Without Firebase config the app still runs in local demo mode.
Future<bool> _initFirebase(AppLogger logger) async {
  try {
    await Firebase.initializeApp();
    FirebaseMessaging.onBackgroundMessage(onPushInBackground);
    return true;
  } on Object catch (e, s) {
    logger.error('firebase.init_failed_using_demo_mode', e, s);
    return false;
  }
}
