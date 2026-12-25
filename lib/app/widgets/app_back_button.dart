import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:heroicons_flutter/heroicons_flutter.dart';
import 'package:restopos_mobile/app/session/access_profile.dart';
import 'package:restopos_mobile/app/session/session_controller.dart';

class AppTopBackButton extends ConsumerWidget {
  const AppTopBackButton({
    super.key,
    this.fallbackRoute,
  });

  final String? fallbackRoute;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionControllerProvider).session;
    final resolvedFallbackRoute =
        fallbackRoute ?? AppAccessProfile.fromSession(session).defaultRoute;

    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: IconButton(
        tooltip: 'Kembali',
        onPressed: () {
          if (context.canPop()) {
            context.pop();
            return;
          }

          context.go(resolvedFallbackRoute);
        },
        icon: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: const Color(0xFFFFF6D8),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFFFE8A3)),
          ),
          child: const Icon(
            HeroiconsOutline.chevronLeft,
            size: 18,
            color: Color(0xFF004B36),
          ),
        ),
      ),
    );
  }
}
