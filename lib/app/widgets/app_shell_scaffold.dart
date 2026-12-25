import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:restopos_mobile/app/session/access_profile.dart';
import 'package:restopos_mobile/app/session/session_controller.dart';
import 'package:restopos_mobile/app/widgets/app_bottom_navigation.dart';

class AppShellScaffold extends ConsumerWidget {
  const AppShellScaffold({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionControllerProvider).session;
    final profile = AppAccessProfile.fromSession(session);
    final location = GoRouterState.of(context).uri.path;
    final currentItem = AppBottomNavigation.itemForLocation(
      location: location,
      profile: profile,
    );

    return Scaffold(
      body: child,
      bottomNavigationBar: currentItem == null
          ? null
          : AppBottomNavigation(currentItem: currentItem, profile: profile),
    );
  }
}
