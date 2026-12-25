import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:heroicons_flutter/heroicons_flutter.dart';
import 'package:restopos_mobile/app/session/access_profile.dart';

enum AppNavItem { dashboard, bills, orders, history, operations, tables }

class AppBottomNavigation extends StatelessWidget {
  const AppBottomNavigation({
    super.key,
    required this.currentItem,
    required this.profile,
  });

  final AppNavItem currentItem;
  final AppAccessProfile profile;

  static const _brandDeepGreen = Color(0xFF004B36);
  static const _surface = Colors.white;

  static AppNavItem? itemForLocation({
    required String location,
    required AppAccessProfile profile,
  }) {
    if (location == '/dashboard') {
      return AppNavItem.dashboard;
    }

    if (location == '/bills') {
      return AppNavItem.bills;
    }

    if (location == '/orders/new') {
      return AppNavItem.orders;
    }

    if (location == '/history' || location == '/operations/history') {
      return AppNavItem.history;
    }

    if (location == '/operations/queue') {
      return AppNavItem.operations;
    }

    if (location == '/tables') {
      return AppNavItem.tables;
    }

    return null;
  }

  @override
  Widget build(BuildContext context) {
    final items = _items();
    final useCenterButton = items.length == 5;

    if (items.isEmpty) {
      return const SizedBox.shrink();
    }

    if (!useCenterButton) {
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Container(
            height: 78,
            decoration: BoxDecoration(
              color: _surface,
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: _brandDeepGreen.withValues(alpha: 0.08),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Row(
              children: items
                  .map(
                    (entry) => Expanded(
                      child: _NavButton(
                        label: entry.label,
                        icon: entry.icon,
                        selected: currentItem == entry.item,
                        onTap: () => _goIfNeeded(
                          context,
                          currentItem,
                          entry.item,
                          entry.route,
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
        ),
      );
    }

    final centerItem = items[2];
    final leftItems = items.take(2).toList();
    final rightItems = items.skip(3).toList();

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: SizedBox(
          height: 102,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  height: 78,
                  decoration: BoxDecoration(
                    color: _surface,
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: [
                      BoxShadow(
                        color: _brandDeepGreen.withValues(alpha: 0.08),
                        blurRadius: 24,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      ...leftItems.map(
                        (entry) => Expanded(
                          child: _NavButton(
                            label: entry.label,
                            icon: entry.icon,
                            selected: currentItem == entry.item,
                            onTap: () => _goIfNeeded(
                              context,
                              currentItem,
                              entry.item,
                              entry.route,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 88),
                      ...rightItems.map(
                        (entry) => Expanded(
                          child: _NavButton(
                            label: entry.label,
                            icon: entry.icon,
                            selected: currentItem == entry.item,
                            onTap: () => _goIfNeeded(
                              context,
                              currentItem,
                              entry.item,
                              entry.route,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                top: 0,
                child: _CenterNavButton(
                  label: centerItem.label,
                  icon: centerItem.icon,
                  selected: currentItem == centerItem.item,
                  onTap: () => _goIfNeeded(
                    context,
                    currentItem,
                    centerItem.item,
                    centerItem.route,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<_NavEntry> _items() {
    if (profile.isKitchen || profile.isBar) {
      return [
        _NavEntry(
          item: AppNavItem.dashboard,
          label: 'Beranda',
          icon: HeroiconsOutline.home,
          route: '/dashboard',
          visible: profile.canViewDashboard,
        ),
        _NavEntry(
          item: AppNavItem.operations,
          label: profile.isKitchen ? 'Dapur' : 'Bar',
          icon: profile.isKitchen
              ? HeroiconsOutline.fire
              : HeroiconsOutline.beaker,
          route: '/operations/queue',
          visible: profile.canUseOperationsQueue,
        ),
        _NavEntry(
          item: AppNavItem.history,
          label: 'Riwayat',
          icon: HeroiconsOutline.clock,
          route: '/operations/history',
          visible: profile.canViewOperationsHistory,
        ),
      ].where((item) => item.visible).toList();
    }

    final items = <_NavEntry>[
      _NavEntry(
        item: AppNavItem.dashboard,
        label: 'Beranda',
        icon: HeroiconsOutline.home,
        route: '/dashboard',
        visible: profile.canViewDashboard,
      ),
      _NavEntry(
        item: AppNavItem.bills,
        label: 'Tagihan',
        icon: HeroiconsOutline.receiptPercent,
        route: '/bills',
        visible: profile.canViewBills,
      ),
      _NavEntry(
        item: AppNavItem.orders,
        label: 'Pesanan',
        icon: HeroiconsOutline.plusCircle,
        route: '/orders/new',
        visible: profile.canCreateOrder,
      ),
      _NavEntry(
        item: AppNavItem.history,
        label: 'Riwayat',
        icon: HeroiconsOutline.clock,
        route: profile.canViewOperationsHistory
            ? '/operations/history'
            : '/history',
        visible: profile.canViewHistory || profile.canViewOperationsHistory,
      ),
      _NavEntry(
        item: AppNavItem.operations,
        label: profile.isKitchen
            ? 'Dapur'
            : profile.isBar
            ? 'Bar'
            : profile.isWaiter
            ? 'Antrean'
            : 'Operasi',
        icon: profile.isWaiter
            ? HeroiconsOutline.truck
            : profile.isKitchen
            ? HeroiconsOutline.fire
            : profile.isBar
            ? HeroiconsOutline.beaker
            : HeroiconsOutline.queueList,
        route: '/operations/queue',
        visible: profile.canUseOperationsQueue,
      ),
      _NavEntry(
        item: AppNavItem.tables,
        label: 'Meja',
        icon: HeroiconsOutline.squares2x2,
        route: '/tables',
        visible: profile.canViewTables,
      ),
    ];

    return items.where((item) => item.visible).toList();
  }

  void _goIfNeeded(
    BuildContext context,
    AppNavItem current,
    AppNavItem target,
    String location,
  ) {
    if (current == target) {
      return;
    }

    context.go(location);
  }
}

class _NavEntry {
  const _NavEntry({
    required this.item,
    required this.label,
    required this.icon,
    required this.route,
    required this.visible,
  });

  final AppNavItem item;
  final String label;
  final IconData icon;
  final String route;
  final bool visible;
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.label,
    required this.icon,
    required this.selected,
    this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback? onTap;

  static const _brandGreen = Color(0xFF0D6B3A);
  static const _muted = Color(0xFF8A958B);

  @override
  Widget build(BuildContext context) {
    final foreground = selected ? _brandGreen : _muted;

    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: foreground, size: 22),
            const SizedBox(height: 5),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: foreground,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CenterNavButton extends StatelessWidget {
  const _CenterNavButton({
    required this.label,
    required this.icon,
    required this.selected,
    this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback? onTap;

  static const _brandGreen = Color(0xFF0D6B3A);
  static const _brandDeepGreen = Color(0xFF004B36);
  static const _brandYellow = Color(0xFFFFD23C);

  @override
  Widget build(BuildContext context) {
    final background = selected ? _brandGreen : _brandDeepGreen;
    final foreground = selected ? _brandYellow : Colors.white;

    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: background,
              border: Border.all(color: Colors.white, width: 5),
              boxShadow: [
                BoxShadow(
                  color: background.withValues(alpha: 0.24),
                  blurRadius: 24,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: Icon(icon, color: foreground, size: 28),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: _brandDeepGreen,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
