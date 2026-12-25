import 'package:flutter/material.dart';

enum AppViewportSize {
  mobile,
  tablet,
  desktop,
}

class ResponsiveContent extends StatelessWidget {
  const ResponsiveContent({
    super.key,
    required this.child,
    this.maxWidth = 1320,
    this.horizontalPadding = 20,
  });

  final Widget child;
  final double maxWidth;
  final double horizontalPadding;

  static AppViewportSize viewportOf(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;

    if (width >= 1100) {
      return AppViewportSize.desktop;
    }

    if (width >= 700) {
      return AppViewportSize.tablet;
    }

    return AppViewportSize.mobile;
  }

  static bool isDesktop(BuildContext context) {
    return viewportOf(context) == AppViewportSize.desktop;
  }

  static bool isTablet(BuildContext context) {
    return viewportOf(context) == AppViewportSize.tablet;
  }

  static bool isMobile(BuildContext context) {
    return viewportOf(context) == AppViewportSize.mobile;
  }

  static double horizontalPagePadding(BuildContext context) {
    return switch (viewportOf(context)) {
      AppViewportSize.mobile => 20,
      AppViewportSize.tablet => 28,
      AppViewportSize.desktop => 32,
    };
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
          child: child,
        ),
      ),
    );
  }
}
