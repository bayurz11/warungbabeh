import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:restopos_mobile/features/auth/data/auth_repository.dart';

final pushNotificationServiceProvider = Provider<PushNotificationService>((
  ref,
) {
  return PushNotificationService(ref.watch(authRepositoryProvider));
});

class PushNotificationService {
  PushNotificationService(this._authRepository);

  final AuthRepository _authRepository;
  StreamSubscription<String>? _tokenRefreshSubscription;
  StreamSubscription<RemoteMessage>? _foregroundMessageSubscription;
  StreamSubscription<RemoteMessage>? _openedMessageSubscription;
  final _opened = StreamController<Map<String, dynamic>>.broadcast();
  Map<String, dynamic>? _pending;
  bool _initialMessageChecked = false;

  Stream<Map<String, dynamic>> get openedNotifications => _opened.stream;

  Map<String, dynamic>? takePendingNotification() {
    final result = _pending;
    _pending = null;
    return result;
  }

  void _open(Map<String, dynamic> data) {
    _pending = data;
    _opened.add(data);
  }

  void _openPayload(String? payload) {
    if (payload == null || payload.isEmpty) return;
    try {
      final data = jsonDecode(payload);
      if (data is Map<String, dynamic>) _open(data);
    } on FormatException {
      // Ignore notifications without a valid payload.
    }
  }

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  bool _localNotificationsReady = false;

  bool get _isReadyForAndroid =>
      defaultTargetPlatform == TargetPlatform.android &&
      Firebase.apps.isNotEmpty;

  Future<void> syncToken(String accessToken) async {
    if (!_isReadyForAndroid) return;

    try {
      await _initializeLocalNotifications();
      _openedMessageSubscription ??= FirebaseMessaging.onMessageOpenedApp
          .listen((message) => _open(message.data));
      if (!_initialMessageChecked) {
        _initialMessageChecked = true;
        final initial = await FirebaseMessaging.instance.getInitialMessage();
        if (initial != null) _open(initial.data);
      }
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

      await _foregroundMessageSubscription?.cancel();
      _foregroundMessageSubscription = FirebaseMessaging.onMessage.listen(
        _showForegroundNotification,
      );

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

  Future<void> _initializeLocalNotifications() async {
    if (_localNotificationsReady) return;
    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    await _localNotifications.initialize(
      const InitializationSettings(android: androidSettings),
      onDidReceiveNotificationResponse: (response) =>
          _openPayload(response.payload),
    );
    final launch = await _localNotifications.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp == true) {
      _openPayload(launch?.notificationResponse?.payload);
    }
    final android = _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        'operational_orders',
        'Notifikasi operasional',
        description: 'Pesanan baru dan pengingat operasional Warung Babeh.',
        importance: Importance.high,
      ),
    );
    _localNotificationsReady = true;
  }

  Future<void> _showForegroundNotification(RemoteMessage message) async {
    if (!_localNotificationsReady) return;
    final title =
        message.notification?.title ?? message.data['title']?.toString();
    final body = message.notification?.body ?? message.data['body']?.toString();
    if ((title == null || title.isEmpty) && (body == null || body.isEmpty))
      return;

    await _localNotifications.show(
      message.messageId?.hashCode ??
          DateTime.now().millisecondsSinceEpoch ~/ 1000,
      title ?? 'Warung Babeh',
      body ?? '',
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'operational_orders',
          'Notifikasi operasional',
          channelDescription:
              'Pesanan baru dan pengingat operasional Warung Babeh.',
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        ),
      ),
      payload: jsonEncode(message.data),
    );
  }

  Future<void> unregisterToken(String accessToken) async {
    if (!_isReadyForAndroid) return;

    await _tokenRefreshSubscription?.cancel();
    _tokenRefreshSubscription = null;
    await _foregroundMessageSubscription?.cancel();
    _foregroundMessageSubscription = null;
    _pending = null;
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
