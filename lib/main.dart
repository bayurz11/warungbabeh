import 'dart:ui';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:restopos_mobile/app/debug/app_logger.dart';
import 'package:restopos_mobile/app/resto_pos_app.dart';
import 'package:restopos_mobile/app/session/session_controller.dart';
import 'package:restopos_mobile/firebase_options.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppLogger.init();
  if (defaultTargetPlatform == TargetPlatform.android) {
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      FirebaseMessaging.onBackgroundMessage(
        firebaseMessagingBackgroundHandler,
      );
    } catch (error, stackTrace) {
      AppLogger.logError(
        'FIREBASE_INIT_ERROR',
        error,
        stackTrace: stackTrace,
      );
    }
  }
  final preferences = await SharedPreferences.getInstance();
  const secureStorage = FlutterSecureStorage();
  var initialSessionJson = await secureStorage.read(key: 'app_session');
  final legacySessionJson = preferences.getString('app_session');

  FlutterError.onError = (details) {
    AppLogger.logError(
      'FLUTTER_ERROR',
      details.exception,
      stackTrace: details.stack,
      message: details.library,
    );
    FlutterError.presentError(details);
  };

  PlatformDispatcher.instance.onError = (error, stack) {
    AppLogger.logError(
      'PLATFORM_ERROR',
      error,
      stackTrace: stack,
    );
    return false;
  };

  if ((initialSessionJson == null || initialSessionJson.isEmpty) &&
      legacySessionJson != null &&
      legacySessionJson.isNotEmpty) {
    await secureStorage.write(key: 'app_session', value: legacySessionJson);
    await preferences.remove('app_session');
    initialSessionJson = legacySessionJson;
  }

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        secureStorageProvider.overrideWithValue(secureStorage),
        initialSessionJsonProvider.overrideWithValue(initialSessionJson),
      ],
      child: const RestoPosApp(),
    ),
  );
}
