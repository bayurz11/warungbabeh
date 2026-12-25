import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:heroicons_flutter/heroicons_flutter.dart';
import 'package:restopos_mobile/app/debug/app_logger.dart';
import 'package:restopos_mobile/app/session/access_profile.dart';
import 'package:restopos_mobile/app/widgets/app_back_button.dart';
import 'package:restopos_mobile/app/widgets/responsive_content.dart';
import 'package:restopos_mobile/app/widgets/swipe_back_wrapper.dart';
import 'package:restopos_mobile/features/bills/data/bills_repository.dart';
import 'package:restopos_mobile/features/dashboard/data/dashboard_repository.dart';
import 'package:restopos_mobile/features/notifications/data/notifications_repository.dart';
import 'package:restopos_mobile/features/operations/data/operations_repository.dart';
import 'package:restopos_mobile/features/tables/data/tables_repository.dart';

class MasterDataScreen extends ConsumerStatefulWidget {
  const MasterDataScreen({super.key, required this.profile});

  final AppAccessProfile profile;

  @override
  ConsumerState<MasterDataScreen> createState() => _MasterDataScreenState();
}

class _MasterDataScreenState extends ConsumerState<MasterDataScreen> {
  String? _navigatingRoute;

  static const _brandGreen = Color(0xFF0D6B3A);
  static const _brandDeepGreen = Color(0xFF004B36);
  static const _outline = Color(0xFFFFE8A3);
  static const _brandCream = Color(0xFFFFF6D8);

  @override
  Widget build(BuildContext context) {
    final horizontalPadding = ResponsiveContent.horizontalPagePadding(context);
    final items = <_MasterEntry>[
      if (widget.profile.canManageTables)
        const _MasterEntry(
          title: 'Data Meja',
          subtitle: 'Tambah, ubah, dan hapus meja.',
          icon: HeroiconsOutline.squares2x2,
          route: '/settings/master-data/tables',
        ),
      if (widget.profile.canManageMenus)
        const _MasterEntry(
          title: 'Kategori Menu',
          subtitle: 'Atur kelompok makanan dan minuman.',
          icon: HeroiconsOutline.tag,
          route: '/settings/master-data/categories',
        ),
      if (widget.profile.canManageMenus)
        const _MasterEntry(
          title: 'Data Menu',
          subtitle: 'Kelola menu, harga, foto, dan ketersediaan.',
          icon: HeroiconsOutline.clipboardDocumentList,
          route: '/settings/master-data/menus',
        ),
      if (widget.profile.canManageMenus)
        const _MasterEntry(
          title: 'Stok Barang',
          subtitle:
              'Catat barang belanja, stok tersedia, dan harga modal menu.',
          icon: HeroiconsOutline.archiveBox,
          route: '/settings/master-data/ingredients',
        ),
      if (widget.profile.canManageCustomers)
        const _MasterEntry(
          title: 'Data Pelanggan',
          subtitle: 'Kelola pelanggan dan catatan layanan.',
          icon: HeroiconsOutline.userGroup,
          route: '/settings/master-data/customers',
        ),
      if (widget.profile.canManageReservations ||
          widget.profile.canOperateReservations ||
          widget.profile.canViewReservations)
        const _MasterEntry(
          title: 'Data Reservasi',
          subtitle: 'Catat jadwal kedatangan dan kebutuhan tamu.',
          icon: HeroiconsOutline.calendarDays,
          route: '/settings/master-data/reservations',
        ),
    ];

    return SwipeBackWrapper(
      fallbackRoute: '/settings',
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: const AppTopBackButton(fallbackRoute: '/settings'),
          title: const Text('Master Data'),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(0, 8, 0, 24),
          children: [
            ResponsiveContent(
              horizontalPadding: horizontalPadding,
              child: Container(
                padding: EdgeInsets.all(
                  ResponsiveContent.isDesktop(context) ? 24 : 20,
                ),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [_brandGreen, _brandDeepGreen],
                  ),
                  borderRadius: BorderRadius.circular(28),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pusat Master Data',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Gunakan halaman ini untuk menjaga data inti restoran tetap rapi dan siap dipakai.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: _brandCream.withValues(alpha: 0.95),
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        _HeaderPill(label: '${items.length} menu utama'),
                        _HeaderPill(label: 'Data restoran'),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            ResponsiveContent(
              horizontalPadding: horizontalPadding,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  final crossAxisCount = width >= 1480
                      ? 3
                      : width >= 700
                      ? 2
                      : 1;
                  final mainAxisExtent = width >= 1480
                      ? 156.0
                      : width >= 700
                      ? 148.0
                      : 136.0;

                  return GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: items.length,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: crossAxisCount,
                      crossAxisSpacing: 14,
                      mainAxisSpacing: 14,
                      mainAxisExtent: mainAxisExtent,
                    ),
                    itemBuilder: (context, index) {
                      final item = items[index];

                      return Material(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(24),
                          onTap: () => _openRoute(item.route),
                          child: Ink(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(color: _outline),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Container(
                                  width: 54,
                                  height: 54,
                                  decoration: BoxDecoration(
                                    color: _brandGreen.withValues(alpha: 0.10),
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Icon(
                                    item.icon,
                                    color: _brandDeepGreen,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.title,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium
                                            ?.copyWith(
                                              fontWeight: FontWeight.w800,
                                              color: _brandDeepGreen,
                                            ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        item.subtitle,
                                        maxLines: crossAxisCount == 1 ? 2 : 3,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              color: const Color(0xFF6E776C),
                                              height: 1.45,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                const Icon(
                                  HeroiconsOutline.chevronRight,
                                  color: _brandDeepGreen,
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _refreshOperationalContext() async {
    ref.invalidate(dashboardSummaryProvider);
    ref.invalidate(tablesListProvider);
    ref.invalidate(activeBillsProvider);
    ref.invalidate(recentBillsProvider);
    ref.invalidate(notificationsProvider);
    ref.invalidate(roleQueueProvider);

    await Future.wait([
      ref.refresh(dashboardSummaryProvider.future),
      ref.refresh(tablesListProvider.future),
      ref.refresh(activeBillsProvider.future),
      ref.refresh(recentBillsProvider.future),
      ref.refresh(notificationsProvider.future),
      ref.refresh(roleQueueProvider.future),
    ]);
  }

  Future<void> _openRoute(String route) async {
    if (_navigatingRoute != null) {
      AppLogger.log(
        'MASTER_DATA',
        'ignored push while navigating | current=${GoRouterState.of(context).uri.path} | target=$route | pending=$_navigatingRoute',
      );
      return;
    }

    if (GoRouterState.of(context).uri.path == route) {
      AppLogger.log(
        'MASTER_DATA',
        'ignored push to current route | route=$route',
      );
      return;
    }

    AppLogger.log(
      'MASTER_DATA',
      'push requested | from=${GoRouterState.of(context).uri.path} | to=$route',
    );
    setState(() => _navigatingRoute = route);

    try {
      await context.push(route);
      if (mounted) {
        await _refreshOperationalContext();
      }
      AppLogger.log('MASTER_DATA', 'push completed | target=$route');
    } catch (error, stackTrace) {
      AppLogger.logError(
        'MASTER_DATA',
        error,
        stackTrace: stackTrace,
        message: 'push failed | target=$route',
      );
      rethrow;
    } finally {
      if (mounted) {
        setState(() => _navigatingRoute = null);
      }
    }
  }
}

class _MasterEntry {
  const _MasterEntry({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.route,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final String route;
}

class _HeaderPill extends StatelessWidget {
  const _HeaderPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
