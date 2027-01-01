import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:restopos_mobile/app/router/app_router.dart';
import 'package:restopos_mobile/app/session/session_controller.dart';
import 'package:restopos_mobile/app/theme/app_theme.dart';
import 'package:restopos_mobile/app/notifications/operational_notification_route.dart';
import 'package:restopos_mobile/app/notifications/push_notification_service.dart';
import 'package:restopos_mobile/app/notifications/windows_operational_popup.dart';
import 'package:restopos_mobile/app/session/access_profile.dart';

class RestoPosApp extends ConsumerStatefulWidget {
  const RestoPosApp({super.key});

  @override
  ConsumerState<RestoPosApp> createState() => _RestoPosAppState();
}

class _RestoPosAppState extends ConsumerState<RestoPosApp> {
  late final GoRouter _router;
  late final ProviderSubscription<SessionState> _sessionSubscription;
  late final StreamSubscription<Map<String, dynamic>> _notificationSubscription;

  @override
  void initState() {
    super.initState();
    _router = ref.read(appRouterProvider);
    _sessionSubscription = ref.listenManual<SessionState>(
      sessionControllerProvider,
      (_, _) {
        _router.refresh();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _openPendingNotification();
        });
      },
    );
    _notificationSubscription = ref
        .read(pushNotificationServiceProvider)
        .openedNotifications
        .listen((_) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _openPendingNotification();
          });
          WidgetsBinding.instance.ensureVisualUpdate();
        });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(sessionControllerProvider.notifier).refreshCurrentUser();
    });
  }

  void _openPendingNotification() {
    final session = ref.read(sessionControllerProvider).session;
    if (session == null) return;
    final data = ref
        .read(pushNotificationServiceProvider)
        .takePendingNotification();
    if (data == null) return;
    final route = operationalNotificationRoute(
      data,
      AppAccessProfile.fromSession(session),
    );
    if (route != null) _router.go(route);
  }

  @override
  void dispose() {
    _sessionSubscription.close();
    _notificationSubscription.cancel();
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Warung Babeh',
      debugShowCheckedModeBanner: false,
      routerConfig: _router,
      theme: AppTheme.light(),
      builder: (context, child) => WindowsOperationalPopup(
        onNavigate: _router.go,
        child: child ?? const SizedBox.shrink(),
      ),
    );
  }
}
