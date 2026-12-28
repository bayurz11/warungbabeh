import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:restopos_mobile/features/auth/data/auth_repository.dart';

final pushNotificationServiceProvider = Provider<PushNotificationService>((ref) {
  return PushNotificationService(ref.watch(authRepositoryProvider));
});

class PushNotificationService {
  PushNotificationService(this._authRepository);

  final AuthRepository _authRepository;
  StreamSubscription<String>? _tokenRefreshSubscription;

  bool get _isReadyForAndroid =>
      defaultTargetPlatform == TargetPlatform.android && Firebase.apps.isNotEmpty;

  Future<void> syncToken(String accessToken) async {
    if (!_isReadyForAndroid) return;

    try {
      var settings = await FirebaseMessaging.instance.getNotificationSettings();
      if (settings.authorizationStatus == AuthorizationStatus.notDetermined) {
        settings = await FirebaseMessaging.instance.requestPermission(
          alert: true,
          badge: true,
          sound: true,
        );
      }

      if (settings.authorizationStatus != AuthorizationStatus.authorized &&
          settings.authorizationStatus != AuthorizationStatus.provisional) {
        return;
      }

      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) {
        await _authRepository.registerPushToken(
          accessToken: accessToken,
          fcmToken: token,
        );
      }

      await _tokenRefreshSubscription?.cancel();
      _tokenRefreshSubscription = FirebaseMessaging.instance.onTokenRefresh
          .listen((refreshedToken) async {
            try {
              await _authRepository.registerPushToken(
                accessToken: accessToken,
                fcmToken: refreshedToken,
              );
            } catch (_) {
              // The next app start will retry token registration.
            }
          });
    } catch (_) {
      // Push setup must not block sign-in when Firebase is temporarily offline.
    }
  }

  Future<void> unregisterToken(String accessToken) async {
    if (!_isReadyForAndroid) return;

    await _tokenRefreshSubscription?.cancel();
    _tokenRefreshSubscription = null;
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) {
        await _authRepository.unregisterPushToken(
          accessToken: accessToken,
          fcmToken: token,
        );
      }
    } catch (_) {
      // Local sign-out should still complete if token cleanup fails.
    }
  }
}
