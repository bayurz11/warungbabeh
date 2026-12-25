import 'package:flutter/material.dart';
import 'package:heroicons_flutter/heroicons_flutter.dart';

enum AppToastType { success, error, info }

class AppToast {
  const AppToast._();

  static void success(BuildContext context, String message) {
    _show(context, message, AppToastType.success);
  }

  static void error(BuildContext context, String message) {
    _show(context, message, AppToastType.error);
  }

  static void info(BuildContext context, String message) {
    _show(context, message, AppToastType.info);
  }

  static void _show(BuildContext context, String message, AppToastType type) {
    final style = _ToastStyle.fromType(type);
    final overlay = Overlay.maybeOf(context);

    if (overlay == null) {
      return;
    }

    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (context) {
        final mediaQuery = MediaQuery.of(context);
        final topInset = mediaQuery.padding.top + 16;
        final maxWidth = mediaQuery.size.width >= 900 ? 380.0 : 340.0;

        return Positioned(
          top: topInset,
          right: 16,
          child: IgnorePointer(
            child: Material(
              color: Colors.transparent,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxWidth, minWidth: 220),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: style.background,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: style.border),
                    boxShadow: [
                      BoxShadow(
                        color: style.shadow,
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: style.iconBackground,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          style.icon,
                          color: style.iconColor,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Text(
                          message,
                          style: const TextStyle(
                            color: Color(0xFF123126),
                            fontWeight: FontWeight.w600,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );

    overlay.insert(entry);

    Future<void>.delayed(const Duration(seconds: 3), () {
      entry.remove();
    });
  }
}

class _ToastStyle {
  const _ToastStyle({
    required this.background,
    required this.border,
    required this.shadow,
    required this.iconBackground,
    required this.iconColor,
    required this.icon,
  });

  final Color background;
  final Color border;
  final Color shadow;
  final Color iconBackground;
  final Color iconColor;
  final IconData icon;

  factory _ToastStyle.fromType(AppToastType type) {
    return switch (type) {
      AppToastType.success => const _ToastStyle(
        background: Color(0xFFF2FFF7),
        border: Color(0xFFB9E7C9),
        shadow: Color(0x220D6B3A),
        iconBackground: Color(0x1F0D6B3A),
        iconColor: Color(0xFF0D6B3A),
        icon: HeroiconsOutline.checkCircle,
      ),
      AppToastType.error => const _ToastStyle(
        background: Color(0xFFFFF4F2),
        border: Color(0xFFF1C1B9),
        shadow: Color(0x22A94438),
        iconBackground: Color(0x1FA94438),
        iconColor: Color(0xFFA94438),
        icon: HeroiconsOutline.xCircle,
      ),
      AppToastType.info => const _ToastStyle(
        background: Color(0xFFFFFBEF),
        border: Color(0xFFFFE8A3),
        shadow: Color(0x22004B36),
        iconBackground: Color(0x1FE3B51C),
        iconColor: Color(0xFF004B36),
        icon: HeroiconsOutline.informationCircle,
      ),
    };
  }
}
