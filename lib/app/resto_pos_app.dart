import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:restopos_mobile/app/router/app_router.dart';
import 'package:restopos_mobile/app/session/session_controller.dart';
import 'package:restopos_mobile/app/theme/app_theme.dart';

class RestoPosApp extends ConsumerStatefulWidget {
  const RestoPosApp({super.key});

  @override
  ConsumerState<RestoPosApp> createState() => _RestoPosAppState();
}

class _RestoPosAppState extends ConsumerState<RestoPosApp> {
  late final GoRouter _router;
  late final ProviderSubscription<SessionState> _sessionSubscription;

  @override
  void initState() {
    super.initState();
    _router = ref.read(appRouterProvider);
    _sessionSubscription = ref.listenManual<SessionState>(
      sessionControllerProvider,
      (_, _) => _router.refresh(),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(sessionControllerProvider.notifier).refreshCurrentUser();
    });
  }

  @override
  void dispose() {
    _sessionSubscription.close();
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
    );
  }
}
