import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../core/config/backend_config.dart';
import '../features/auth/data/firebase_auth_repository.dart';
import '../features/auth/data/firestore_user_profile_repository.dart';
import '../features/auth/data/functions_account_service.dart';
import '../features/calendar_sync/data/google_calendar_auth.dart';
import '../features/events/data/firestore_event_repository.dart';
import '../features/lists/data/firestore_todo_repository.dart';
import '../features/messages/data/fcm_push_service.dart';
import '../features/messages/data/firestore_message_repository.dart';
import '../features/photos/data/functions_photo_service.dart';
import '../features/rooms/data/firestore_room_repository.dart';
import '../features/rooms/data/functions_room_actions.dart';
import 'providers.dart';

/// Swaps the demo/local implementations for the Firebase ones.
/// Only call after `Firebase.initializeApp()` succeeded.
List<Override> firebaseOverrides() => [
      authRepositoryProvider.overrideWith(
        (ref) => FirebaseAuthRepository(
          auth: FirebaseAuth.instance,
          googleSignIn: GoogleSignIn.instance,
          profiles: FirestoreUserProfileRepository(FirebaseFirestore.instance),
          logger: ref.watch(loggerProvider),
        ),
      ),
      roomRepositoryProvider.overrideWith(
        (ref) => FirestoreRoomRepository(
          FirebaseFirestore.instance,
          ref.watch(loggerProvider),
        ),
      ),
      roomActionsProvider.overrideWith(
        (ref) => FunctionsRoomActions(
          FirebaseFunctions.instanceFor(region: functionsRegion),
          ref.watch(loggerProvider),
        ),
      ),
      messageRepositoryProvider.overrideWith(
        (ref) => FirestoreMessageRepository(
          FirebaseFirestore.instance,
          FirebaseFunctions.instanceFor(region: functionsRegion),
          ref.watch(loggerProvider),
        ),
      ),
      accountServiceProvider.overrideWith(
        (ref) => FunctionsAccountService(
          FirebaseFunctions.instanceFor(region: functionsRegion),
          ref.watch(loggerProvider),
        ),
      ),
      todoRepositoryProvider.overrideWith(
        (ref) => FirestoreTodoRepository(
          FirebaseFirestore.instance,
          ref.watch(loggerProvider),
        ),
      ),
      photoServiceProvider.overrideWith(
        (ref) => FunctionsPhotoService(
          FirebaseFirestore.instance,
          FirebaseFunctions.instanceFor(region: functionsRegion),
          ref.watch(loggerProvider),
        ),
      ),
      calendarAuthProvider.overrideWith((ref) => GoogleCalendarAuth()),
      pushServiceProvider.overrideWith(
        (ref) => FcmPushService(
          FirebaseMessaging.instance,
          FirebaseFirestore.instance,
          ref.watch(loggerProvider),
        ),
      ),
      eventRepositoryProvider.overrideWith(
        (ref) => FirestoreEventRepository(
          FirebaseFirestore.instance,
          ref.watch(loggerProvider),
        ),
      ),
    ];
