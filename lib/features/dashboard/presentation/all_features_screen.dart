import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:restopos_mobile/app/navigation/app_feature_catalog.dart';
import 'package:restopos_mobile/app/session/access_profile.dart';
import 'package:restopos_mobile/app/session/session_controller.dart';
import 'package:restopos_mobile/app/widgets/app_back_button.dart';
import 'package:restopos_mobile/app/widgets/app_feature_action_tile.dart';
import 'package:restopos_mobile/app/widgets/responsive_content.dart';
import 'package:restopos_mobile/app/widgets/swipe_back_wrapper.dart';

class AllFeaturesScreen extends ConsumerWidget {
  const AllFeaturesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = AppAccessProfile.fromSession(
      ref.watch(sessionControllerProvider).session,
    );
    final features = buildAvailableFeatures(profile);
    final horizontalPadding = ResponsiveContent.horizontalPagePadding(context);

    return SwipeBackWrapper(
      fallbackRoute: '/dashboard',
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: const AppTopBackButton(fallbackRoute: '/dashboard'),
          title: const Text('Semua Fitur'),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(0, 8, 0, 28),
          children: [
            ResponsiveContent(
              horizontalPadding: horizontalPadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Fitur Operasional',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: const Color(0xFF004B36),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Menu yang tersedia telah disesuaikan dengan hak akses akun Anda.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: const Color(0xFF6E776C),
                    ),
                  ),
                  const SizedBox(height: 20),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final width = constraints.maxWidth;
                      final columns = width >= 720
                          ? 6
                          : width >= 300
                          ? 4
                          : 3;
                      final gridWidth = width > 960 ? 960.0 : width;
                      final spacing = width < 600 ? 6.0 : 10.0;

                      return Align(
                        alignment: Alignment.centerLeft,
                        child: SizedBox(
                          width: gridWidth,
                          child: GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: features.length,
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: columns,
                                  crossAxisSpacing: spacing,
                                  mainAxisSpacing: spacing,
                                  mainAxisExtent: width < 600 ? 112 : 120,
                                ),
                            itemBuilder: (context, index) {
                              final feature = features[index];
                              return AppFeatureActionTile(
                                title: feature.title,
                                icon: feature.icon,
                                iconColor: feature.color,
                                onTap: () => context.push(feature.route),
                              );
                            },
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
