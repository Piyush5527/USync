import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'app/firebase_overrides.dart';
import 'app/providers.dart';
import 'core/logging/app_logger.dart';
import 'core/time/time_zone_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final zones = await TzTimeZoneService.fromDevice();
  final firebaseReady = await _initFirebase(const DebugAppLogger());

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        timeZoneServiceProvider.overrideWithValue(zones),
        if (firebaseReady) ...firebaseOverrides(),
      ],
      child: const UsyncApp(),
    ),
  );
}

/// Without Firebase config the app still runs in local demo mode.
Future<bool> _initFirebase(AppLogger logger) async {
  try {
    await Firebase.initializeApp();
    return true;
  } on Object catch (e, s) {
    logger.error('firebase.init_failed_using_demo_mode', e, s);
    return false;
  }
}
