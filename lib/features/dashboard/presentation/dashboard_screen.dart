import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:heroicons_flutter/heroicons_flutter.dart';
import 'package:restopos_mobile/app/navigation/app_feature_catalog.dart';
import 'package:restopos_mobile/app/debug/app_logger.dart';
import 'package:restopos_mobile/app/session/access_profile.dart';
import 'package:restopos_mobile/app/session/session_controller.dart';
import 'package:restopos_mobile/app/utils/app_label.dart';
import 'package:restopos_mobile/app/widgets/app_feature_action_tile.dart';
import 'package:restopos_mobile/app/widgets/responsive_content.dart';
import 'package:restopos_mobile/app/widgets/swipe_back_wrapper.dart';
import 'package:restopos_mobile/features/dashboard/data/dashboard_repository.dart';
import 'package:restopos_mobile/features/notifications/data/notifications_repository.dart';
import 'package:restopos_mobile/features/operations/data/operations_repository.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  static const _brandGreen = Color(0xFF0D6B3A);
  static const _brandDeepGreen = Color(0xFF004B36);
  static const _brandYellow = Color(0xFFFFD23C);
  static const _brandGold = Color(0xFFE3B51C);
  static const _brandCream = Color(0xFFFFF6D8);
  static const _outline = Color(0xFFFFE8A3);

  static String _currency(double value) {
    final whole = value.round().toString();
    final buffer = StringBuffer();

    for (var i = 0; i < whole.length; i++) {
      final reverseIndex = whole.length - i;
      buffer.write(whole[i]);
      if (reverseIndex > 1 && reverseIndex % 3 == 1) {
        buffer.write('.');
      }
    }

    return 'Rp ${buffer.toString()}';
  }

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  Timer? _pollingTimer;
  bool _pollingRefreshInProgress = false;
  String? _navigatingRoute;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startDashboardPolling();
    });
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionControllerProvider).session;
    final accessProfile = AppAccessProfile.fromSession(session);
    final dashboardState = ref.watch(dashboardSummaryProvider);
    final shouldWatchOperations = _shouldRefreshQueue(accessProfile);
    final operationsState = shouldWatchOperations
        ? ref.watch(roleQueueProvider)
        : const AsyncValue<List<RoleQueueItem>>.data(<RoleQueueItem>[]);
    final persona = _DashboardPersona.fromSession(
      roleNames: session?.user.roles ?? const [],
      permissions: session?.user.permissions ?? const [],
    );
    final horizontalPadding = ResponsiveContent.horizontalPagePadding(context);
    final compactToolbar = MediaQuery.sizeOf(context).width < 430;
    final headerStatusPills = _resolveHeaderStatusPills(
      persona: persona,
      dashboardState: dashboardState,
      operationsState: operationsState,
    );

    return SwipeBackWrapper(
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          titleSpacing: compactToolbar ? 16 : NavigationToolbar.kMiddleSpacing,
          title: Text(
            'Ringkasan Operasional',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: compactToolbar
                ? Theme.of(context).textTheme.titleLarge
                : null,
          ),
          actions: [
            if (accessProfile.canViewNotifications)
              _NotificationActionButton(
                onTap: () => _openRoute('/notifications'),
                compact: compactToolbar,
              ),
            if (accessProfile.canOpenSettings)
              IconButton(
                tooltip: 'Pengaturan',
                onPressed: () => _openRoute('/settings'),
                icon: const Icon(HeroiconsOutline.cog6Tooth),
                constraints: compactToolbar
                    ? const BoxConstraints.tightFor(width: 40, height: 48)
                    : null,
                padding: compactToolbar ? EdgeInsets.zero : null,
              ),
            IconButton(
              tooltip: 'Keluar',
              onPressed: () async {
                await ref.read(sessionControllerProvider.notifier).logout();
                if (context.mounted) {
                  context.go('/login');
                }
              },
              icon: const Icon(HeroiconsOutline.arrowRightStartOnRectangle),
              constraints: compactToolbar
                  ? const BoxConstraints.tightFor(width: 40, height: 48)
                  : null,
              padding: compactToolbar ? EdgeInsets.zero : null,
            ),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: _refreshDashboardData,
          child: ListView(
            padding: EdgeInsets.fromLTRB(0, 8, 0, 24),
            children: [
              ResponsiveContent(
                horizontalPadding: horizontalPadding,
                child: _HeaderCard(
                  name: session?.user.name ?? 'Tim Operasional',
                  persona: persona,
                  roleLabel: _roleLabel(session?.user.roles),
                  heroMetric: _resolveHeroMetric(
                    persona: persona,
                    dashboardState: dashboardState,
                    operationsState: operationsState,
                  ),
                  statusPills: headerStatusPills,
                ),
              ),
              const SizedBox(height: 20),
              ResponsiveContent(
                horizontalPadding: horizontalPadding,
                child: dashboardState.when(
                  data: (summary) => _DashboardContent(
                    persona: persona,
                    summary: summary,
                    operationsStats: _OperationsDashboardStats.fromAsyncValue(
                      operationsState,
                    ),
                    accessProfile: accessProfile,
                  ),
                  loading: () => const Padding(
                    padding: EdgeInsets.only(top: 40),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (error, stackTrace) {
                    AppLogger.logError(
                      'DASHBOARD',
                      error,
                      stackTrace: stackTrace,
                      message: 'Dashboard summary gagal diproses',
                    );
                    return _DashboardError(
                      onRetry: () => ref.invalidate(dashboardSummaryProvider),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openRoute(String route) async {
    if (_navigatingRoute != null) {
      AppLogger.log(
        'DASHBOARD',
        'ignored push while navigating | current=${GoRouterState.of(context).uri.path} | target=$route | pending=$_navigatingRoute',
      );
      return;
    }

    if (GoRouterState.of(context).uri.path == route) {
      AppLogger.log(
        'DASHBOARD',
        'ignored push to current route | route=$route',
      );
      return;
    }

    AppLogger.log(
      'DASHBOARD',
      'push requested | from=${GoRouterState.of(context).uri.path} | to=$route',
    );
    setState(() => _navigatingRoute = route);

    try {
      await context.push(route);
      if (mounted) {
        await _refreshDashboardData();
      }
      AppLogger.log('DASHBOARD', 'push completed | target=$route');
    } catch (error, stackTrace) {
      AppLogger.logError(
        'DASHBOARD',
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

  Future<void> _refreshDashboardData() async {
    final session = ref.read(sessionControllerProvider).session;
    final accessProfile = AppAccessProfile.fromSession(session);
    final futures = <Future<dynamic>>[
      ref.refresh(dashboardSummaryProvider.future),
    ];

    if (_shouldRefreshQueue(accessProfile)) {
      futures.add(ref.refresh(roleQueueProvider.future));
    }

    if (_shouldRefreshNotifications(accessProfile)) {
      futures.add(ref.refresh(notificationsProvider.future));
    }

    await Future.wait(futures);
  }

  void _startDashboardPolling() {
    final session = ref.read(sessionControllerProvider).session;
    final accessProfile = AppAccessProfile.fromSession(session);
    final interval = _dashboardPollingInterval(accessProfile);

    _pollingTimer?.cancel();
    if (interval == null) {
      return;
    }

    _pollingTimer = Timer.periodic(interval, (_) async {
      if (!mounted || _pollingRefreshInProgress) {
        return;
      }

      _pollingRefreshInProgress = true;
      try {
        await _refreshDashboardData();
      } finally {
        _pollingRefreshInProgress = false;
      }
    });
  }

  Duration? _dashboardPollingInterval(AppAccessProfile accessProfile) {
    if (!accessProfile.canViewDashboard) {
      return null;
    }

    if (accessProfile.isCashier) {
      return const Duration(seconds: 25);
    }

    if (accessProfile.isWaiter) {
      return const Duration(seconds: 30);
    }

    if (accessProfile.isKitchen || accessProfile.isBar) {
      return const Duration(seconds: 40);
    }

    if (accessProfile.isOwnerAdmin) {
      return const Duration(seconds: 45);
    }

    return const Duration(seconds: 60);
  }

  bool _shouldRefreshQueue(AppAccessProfile accessProfile) {
    return accessProfile.isKitchen ||
        accessProfile.isBar ||
        accessProfile.isWaiter;
  }

  bool _shouldRefreshNotifications(AppAccessProfile accessProfile) {
    return accessProfile.canViewNotifications;
  }

  static String _roleLabel(List<String>? roles) {
    if (roles == null || roles.isEmpty) {
      return 'Akun Operasional';
    }

    return formatRoleName(roles.first);
  }

  static _DashboardHeroMetric? _resolveHeroMetric({
    required _DashboardPersona persona,
    required AsyncValue<DashboardSummary> dashboardState,
    required AsyncValue<List<RoleQueueItem>> operationsState,
  }) {
    if (persona.label == 'Dapur' ||
        persona.label == 'Bar' ||
        persona.label == 'Kasir' ||
        persona.label == 'Pramusaji' ||
        persona.label == 'Akun Operasional') {
      return null;
    }

    return dashboardState.maybeWhen(
      data: (summary) => _DashboardHeroMetric(
        title: 'Penjualan Hari Ini',
        value: DashboardScreen._currency(summary.todaySales),
        icon: HeroiconsOutline.banknotes,
      ),
      orElse: () => null,
    );
  }

  static List<_DashboardStatusPill> _resolveHeaderStatusPills({
    required _DashboardPersona persona,
    required AsyncValue<DashboardSummary> dashboardState,
    required AsyncValue<List<RoleQueueItem>> operationsState,
  }) {
    return const [];
  }
}

class _NotificationActionButton extends ConsumerWidget {
  const _NotificationActionButton({required this.onTap, required this.compact});

  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notificationState = ref.watch(notificationsProvider);
    final badgeCount = notificationState.maybeWhen(
      data: (data) => data.badgeCount,
      orElse: () => 0,
    );

    return IconButton(
      tooltip: 'Notifikasi',
      onPressed: onTap,
      constraints: compact
          ? const BoxConstraints.tightFor(width: 40, height: 48)
          : null,
      padding: compact ? EdgeInsets.zero : null,
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
          const Icon(HeroiconsOutline.bell),
          if (badgeCount > 0)
            Positioned(
              right: -6,
              top: -6,
              child: _NotificationBadge(count: badgeCount),
            ),
        ],
      ),
    );
  }
}

class _NotificationBadge extends StatelessWidget {
  const _NotificationBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final label = count > 99 ? '99+' : '$count';

    return Container(
      constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0xFFD94A38),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white, width: 1.6),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFD94A38).withValues(alpha: 0.28),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Center(
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            height: 1,
          ),
        ),
      ),
    );
  }
}

class _DashboardContent extends ConsumerWidget {
  const _DashboardContent({
    required this.persona,
    required this.summary,
    required this.operationsStats,
    required this.accessProfile,
  });

  final _DashboardPersona persona;
  final DashboardSummary summary;
  final _OperationsDashboardStats? operationsStats;
  final AppAccessProfile accessProfile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shouldWatchNotificationSummary =
        accessProfile.canViewNotifications &&
        (persona.label == 'Pemilik / Admin' ||
            persona.label == 'Kasir' ||
            accessProfile.canApproveQrOrders);
    final notificationSummary = shouldWatchNotificationSummary
        ? ref
              .watch(notificationsProvider)
              .maybeWhen(data: (data) => data.summary, orElse: () => null)
        : null;
    final summaryCards = persona.buildSummaryCards(
      summary,
      accessProfile: accessProfile,
      operationsStats: operationsStats,
    );
    final showReminderSection =
        (persona.label == 'Pemilik / Admin' || persona.label == 'Kasir') &&
        (accessProfile.canManageReminderSettings ||
            accessProfile.canViewReservations ||
            accessProfile.canViewBills);
    final quickActions = persona.buildQuickActions(
      context: context,
      accessProfile: accessProfile,
      pendingQrOrdersCount: notificationSummary?.pendingQrOrdersCount ?? 0,
    );
    final sections = <Widget>[];

    void addSection(Widget section) {
      if (sections.isNotEmpty) {
        sections.add(const SizedBox(height: 22));
      }
      sections.add(section);
    }

    final canShowInsights = persona.canShowInsights(accessProfile);

    if (persona.label == 'Pemilik / Admin') {
      if (canShowInsights) {
        addSection(
          _RoleInsightsSection(
            persona: persona,
            summary: summary,
            operationsStats: operationsStats,
            accessProfile: accessProfile,
          ),
        );
      }
      if (summaryCards.isNotEmpty) {
        addSection(
          _SummarySection(
            title: 'Titik Pantau Operasional',
            subtitle:
                'Lihat kondisi meja, laba estimasi, dan stok yang perlu segera diperiksa.',
            cards: summaryCards,
          ),
        );
      }
      if (showReminderSection) {
        addSection(
          _ReminderSection(
            reminders: summary.reminders,
            canManageSettings: accessProfile.canManageReminderSettings,
          ),
        );
      }
      if (quickActions.isNotEmpty) {
        addSection(
          _QuickActionsSection(
            title: persona.actionsTitle,
            subtitle: persona.actionsSubtitle,
            actions: quickActions,
          ),
        );
      }
      if (persona.showOperationalNotes) {
        addSection(
          _OperationalNoteSection(
            title: persona.noteTitle,
            subtitle: persona.noteSubtitle,
            summary: summary,
            headline: persona.noteHeadline,
            primaryMessage: persona.buildPrimaryNote(
              summary,
              operationsStats: operationsStats,
            ),
            secondaryMessage: persona.buildSecondaryNote(
              summary,
              operationsStats: operationsStats,
            ),
          ),
        );
      }
    } else {
      if (summaryCards.isNotEmpty) {
        addSection(
          _SummarySection(
            title: persona.metricsTitle,
            subtitle: persona.metricsSubtitle,
            cards: summaryCards,
          ),
        );
      }
      if (showReminderSection) {
        addSection(
          _ReminderSection(
            reminders: summary.reminders,
            canManageSettings: accessProfile.canManageReminderSettings,
          ),
        );
      }
      if (quickActions.isNotEmpty) {
        addSection(
          _QuickActionsSection(
            title: persona.actionsTitle,
            subtitle: persona.actionsSubtitle,
            actions: quickActions,
          ),
        );
      }
      if (canShowInsights) {
        addSection(
          _RoleInsightsSection(
            persona: persona,
            summary: summary,
            operationsStats: operationsStats,
            accessProfile: accessProfile,
          ),
        );
      }
      if (persona.showOperationalNotes) {
        addSection(
          _OperationalNoteSection(
            title: persona.noteTitle,
            subtitle: persona.noteSubtitle,
            summary: summary,
            headline: persona.noteHeadline,
            primaryMessage: persona.buildPrimaryNote(
              summary,
              operationsStats: operationsStats,
            ),
            secondaryMessage: persona.buildSecondaryNote(
              summary,
              operationsStats: operationsStats,
            ),
          ),
        );
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: sections,
    );
  }
}

class _SummarySection extends StatelessWidget {
  const _SummarySection({
    required this.title,
    required this.subtitle,
    required this.cards,
  });

  final String title;
  final String subtitle;
  final List<_DashboardCardData> cards;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(title: title, subtitle: subtitle),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final useCompactPrimaryCards =
                cards.length == 3 &&
                (width < 760 || (width >= 960 && width < 1680));

            if (useCompactPrimaryCards) {
              final spacing = width < 420
                  ? 8.0
                  : width >= 960
                  ? 14.0
                  : 10.0;
              final cardHeight = width < 420
                  ? 124.0
                  : width >= 960
                  ? 168.0
                  : 132.0;

              return SizedBox(
                height: cardHeight,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: cards
                      .map(
                        (card) => Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(
                              right: card == cards.last ? 0 : spacing,
                            ),
                            child: _CompactSummaryCard(card: card),
                          ),
                        ),
                      )
                      .toList(),
                ),
              );
            }

            final crossAxisCount = width >= 1180
                ? 4
                : width >= 820
                ? 3
                : width >= 560
                ? 2
                : 1;
            final ratio = width >= 1180
                ? 1.28
                : width >= 820
                ? 1.08
                : width >= 560
                ? 1.02
                : 1.26;

            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: cards.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: crossAxisCount,
                crossAxisSpacing: 14,
                mainAxisSpacing: 14,
                childAspectRatio: ratio,
              ),
              itemBuilder: (context, index) {
                return _SummaryCard(card: cards[index]);
              },
            );
          },
        ),
      ],
    );
  }
}

class _ReminderSection extends StatelessWidget {
  const _ReminderSection({
    required this.reminders,
    required this.canManageSettings,
  });

  final DashboardReminderPayload reminders;
  final bool canManageSettings;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeader(
          title: 'Pengingat Hari Ini',
          subtitle:
              'Pantau reservasi mendekat dan transaksi event aktif agar tidak terlewat.',
        ),
        const SizedBox(height: 14),
        _DashboardReminderCard(
          reminders: reminders,
          canManageSettings: canManageSettings,
        ),
      ],
    );
  }
}

class _QuickActionsSection extends StatelessWidget {
  const _QuickActionsSection({
    required this.title,
    required this.subtitle,
    required this.actions,
  });

  final String title;
  final String subtitle;
  final List<_QuickActionData> actions;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(title: title, subtitle: subtitle),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final crossAxisCount = width >= 720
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
                  itemCount: actions.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: crossAxisCount,
                    crossAxisSpacing: spacing,
                    mainAxisSpacing: spacing,
                    mainAxisExtent: width < 600 ? 112 : 120,
                  ),
                  itemBuilder: (context, index) {
                    return _QuickActionTile(action: actions[index]);
                  },
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _OperationalNoteSection extends StatelessWidget {
  const _OperationalNoteSection({
    required this.title,
    required this.subtitle,
    required this.summary,
    required this.headline,
    required this.primaryMessage,
    required this.secondaryMessage,
  });

  final String title;
  final String subtitle;
  final DashboardSummary summary;
  final String headline;
  final String primaryMessage;
  final String secondaryMessage;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(title: title, subtitle: subtitle),
        const SizedBox(height: 14),
        _OperationalNoteCard(
          summary: summary,
          headline: headline,
          primaryMessage: primaryMessage,
          secondaryMessage: secondaryMessage,
        ),
      ],
    );
  }
}

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({
    required this.name,
    required this.persona,
    required this.roleLabel,
    required this.heroMetric,
    required this.statusPills,
  });

  final String name;
  final _DashboardPersona persona;
  final String roleLabel;
  final _DashboardHeroMetric? heroMetric;
  final List<_DashboardStatusPill> statusPills;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDesktop = ResponsiveContent.isDesktop(context);
    final isTablet = ResponsiveContent.isTablet(context);

    return Container(
      padding: EdgeInsets.all(isDesktop ? 28 : 24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            DashboardScreen._brandGreen,
            DashboardScreen._brandDeepGreen,
          ],
        ),
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isDesktop)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 3,
                  child: _HeaderIntro(
                    name: name,
                    persona: persona,
                    roleLabel: roleLabel,
                    heroMetric: heroMetric,
                    theme: theme,
                  ),
                ),
                const SizedBox(width: 24),
                _HeaderIconCard(theme: theme),
              ],
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _HeaderIntro(
                        name: name,
                        persona: persona,
                        roleLabel: roleLabel,
                        heroMetric: null,
                        theme: theme,
                      ),
                    ),
                    const SizedBox(width: 16),
                    _HeaderIconCard(theme: theme),
                  ],
                ),
                if (heroMetric != null) ...[
                  SizedBox(height: isTablet ? 16 : 18),
                  _HeaderSales(theme: theme, metric: heroMetric!),
                ],
                if (statusPills.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  _HeaderStatusStrip(pills: statusPills),
                ],
              ],
            ),
          if (isDesktop && statusPills.isNotEmpty) ...[
            const SizedBox(height: 16),
            _HeaderStatusStrip(pills: statusPills),
          ],
        ],
      ),
    );
  }
}

class _HeaderIntro extends StatelessWidget {
  const _HeaderIntro({
    required this.name,
    required this.persona,
    required this.roleLabel,
    required this.heroMetric,
    required this.theme,
  });

  final String name;
  final _DashboardPersona persona;
  final String roleLabel;
  final _DashboardHeroMetric? heroMetric;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveContent.isDesktop(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            roleLabel,
            style: theme.textTheme.labelLarge?.copyWith(
              color: DashboardScreen._brandYellow,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Selamat bekerja, $name',
          style: theme.textTheme.headlineSmall?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            height: 1.15,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          persona.headerDescription,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: DashboardScreen._brandCream.withValues(alpha: 0.95),
            height: 1.5,
          ),
        ),
        if (isDesktop && heroMetric != null) ...[
          const SizedBox(height: 18),
          _HeaderSales(theme: theme, metric: heroMetric!),
        ],
      ],
    );
  }
}

class _HeaderIconCard extends StatelessWidget {
  const _HeaderIconCard({required this.theme});

  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveContent.isDesktop(context);

    return Container(
      width: isDesktop ? 82 : 58,
      height: isDesktop ? 82 : 58,
      decoration: BoxDecoration(
        color: DashboardScreen._brandYellow,
        borderRadius: BorderRadius.circular(isDesktop ? 24 : 18),
      ),
      child: Icon(
        HeroiconsOutline.chartBarSquare,
        color: DashboardScreen._brandDeepGreen,
        size: isDesktop ? 34 : 28,
      ),
    );
  }
}

class _HeaderSales extends StatelessWidget {
  const _HeaderSales({required this.theme, required this.metric});

  final ThemeData theme;
  final _DashboardHeroMetric metric;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: DashboardScreen._brandYellow,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(metric.icon, color: DashboardScreen._brandDeepGreen),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  metric.title,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: DashboardScreen._brandCream,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  metric.value,
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderStatusStrip extends StatelessWidget {
  const _HeaderStatusStrip({required this.pills});

  final List<_DashboardStatusPill> pills;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: pills
          .map(
            (pill) => Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: pill.tone,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    pill.label,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: DashboardScreen._brandCream,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    pill.value,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          )
          .toList(),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.card});

  final _DashboardCardData card;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: DashboardScreen._outline),
        boxShadow: [
          BoxShadow(
            color: DashboardScreen._brandDeepGreen.withValues(alpha: 0.06),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  card.color.withValues(alpha: 0.16),
                  card.accent.withValues(alpha: 0.24),
                ],
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(card.icon, color: card.color),
          ),
          const SizedBox(height: 18),
          Text(
            card.title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            card.value,
            style: theme.textTheme.titleLarge?.copyWith(
              color: DashboardScreen._brandDeepGreen,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (card.subtitle.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Expanded(
              child: Text(
                card.subtitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: const Color(0xFF6E776C),
                  height: 1.45,
                ),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CompactSummaryCard extends StatelessWidget {
  const _CompactSummaryCard({required this.card});

  final _DashboardCardData card;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      height: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: DashboardScreen._outline),
        boxShadow: [
          BoxShadow(
            color: DashboardScreen._brandDeepGreen.withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  card.color.withValues(alpha: 0.16),
                  card.accent.withValues(alpha: 0.24),
                ],
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(card.icon, color: card.color, size: 18),
          ),
          const SizedBox(height: 10),
          Text(
            card.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelMedium?.copyWith(
              color: DashboardScreen._brandDeepGreen,
              fontWeight: FontWeight.w700,
              height: 1.15,
            ),
          ),
          const Spacer(),
          Text(
            card.value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleMedium?.copyWith(
              color: DashboardScreen._brandDeepGreen,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile({required this.action});

  final _QuickActionData action;

  @override
  Widget build(BuildContext context) {
    return AppFeatureActionTile(
      title: action.title,
      icon: action.icon,
      iconColor: action.iconColor,
      onTap: action.onTap,
    );
  }
}

class _OperationalNoteCard extends StatelessWidget {
  const _OperationalNoteCard({
    required this.summary,
    required this.headline,
    required this.primaryMessage,
    required this.secondaryMessage,
  });

  final DashboardSummary summary;
  final String headline;
  final String primaryMessage;
  final String secondaryMessage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final statusColor = summary.openBills > 0
        ? DashboardScreen._brandGold
        : DashboardScreen._brandGreen;

    final availabilityRatio = summary.totalTables == 0
        ? 0.0
        : summary.availableTables / summary.totalTables;

    final availabilityText = availabilityRatio >= 0.5
        ? secondaryMessage
        : '$secondaryMessage Kapasitas meja mulai padat, pantau rotasi tamu dan kecepatan pelayanan.';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: DashboardScreen._outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  HeroiconsOutline.clipboardDocumentCheck,
                  color: statusColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  headline,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _NoteLine(text: primaryMessage, emphasized: true),
          const SizedBox(height: 10),
          _NoteLine(text: availabilityText, emphasized: false),
        ],
      ),
    );
  }
}

class _NoteLine extends StatelessWidget {
  const _NoteLine({required this.text, required this.emphasized});

  final String text;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 7),
          child: Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: emphasized
                  ? DashboardScreen._brandGreen
                  : DashboardScreen._brandGold,
              shape: BoxShape.circle,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: emphasized
                  ? DashboardScreen._brandDeepGreen
                  : const Color(0xFF6E776C),
              height: 1.5,
              fontWeight: emphasized ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
      ],
    );
  }
}

class _RoleInsightsSection extends StatelessWidget {
  const _RoleInsightsSection({
    required this.persona,
    required this.summary,
    required this.operationsStats,
    required this.accessProfile,
  });

  final _DashboardPersona persona;
  final DashboardSummary summary;
  final _OperationsDashboardStats? operationsStats;
  final AppAccessProfile accessProfile;

  @override
  Widget build(BuildContext context) {
    switch (persona.label) {
      case 'Pemilik / Admin':
        if (!accessProfile.isOwnerAdmin) {
          return const SizedBox.shrink();
        }
        return _OwnerInsightsSection(summary: summary);
      case 'Kasir':
        if (!accessProfile.isCashier || !accessProfile.canViewBills) {
          return const SizedBox.shrink();
        }
        return _CashierInsightsSection(summary: summary);
      case 'Pramusaji':
        if (!accessProfile.isWaiter ||
            (!accessProfile.canViewTables &&
                !accessProfile.canUseOperationsQueue)) {
          return const SizedBox.shrink();
        }
        return _WaiterInsightsSection(summary: summary);
      case 'Dapur':
      case 'Bar':
        if (!accessProfile.canUseOperationsQueue) {
          return const SizedBox.shrink();
        }
        return _StationInsightsSection(
          persona: persona,
          summary: summary,
          operationsStats: operationsStats,
        );
      default:
        return const SizedBox.shrink();
    }
  }
}

class _OwnerInsightsSection extends StatelessWidget {
  const _OwnerInsightsSection({required this.summary});

  final DashboardSummary summary;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeader(
          title: 'Analisis Bisnis',
          subtitle:
              'Pantau tren penjualan, menu terlaris, dan pola transaksi hari ini.',
        ),
        const SizedBox(height: 14),
        _InsightCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: _InsightTitle(
                      title: 'Tren Penjualan 7 Hari',
                      subtitle:
                          'Perbandingan ritme penjualan beberapa hari terakhir.',
                    ),
                  ),
                  _MetricBadge(
                    label:
                        '${summary.salesGrowthPercent >= 0 ? '+' : ''}${summary.salesGrowthPercent.toStringAsFixed(1)}%',
                    positive: summary.salesGrowthPercent >= 0,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _SalesTrendChart(points: summary.salesTrend),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _MiniStat(
                      title: 'Tagihan Hari Ini',
                      value: '${summary.todayBills}',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _MiniStat(
                      title: 'Belanja Hari Ini',
                      value: DashboardScreen._currency(
                        summary.inventory.todayPurchaseTotal,
                      ),
                    ),
                  ),
                ],
              ),
              if (summary.branchComparison.branches.length > 1) ...[
                const SizedBox(height: 16),
                _DashboardBranchComparison(
                  branches: summary.branchComparison.branches,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 920;
            final children = [
              _InsightCard(
                child: _TopItemsList(items: summary.topItems.take(5).toList()),
              ),
              _InsightCard(
                child: _PaymentMixList(
                  paymentMethods: summary.paymentMethods.take(4).toList(),
                  billTypes: summary.billTypes.take(3).toList(),
                ),
              ),
              _InsightCard(child: _InventoryInsightsCard(summary: summary)),
            ];

            if (!isWide) {
              return Column(
                children: [
                  children[0],
                  const SizedBox(height: 14),
                  children[1],
                  const SizedBox(height: 14),
                  children[2],
                ],
              );
            }

            return Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: children[0]),
                    const SizedBox(width: 14),
                    Expanded(child: children[1]),
                  ],
                ),
                const SizedBox(height: 14),
                children[2],
              ],
            );
          },
        ),
      ],
    );
  }
}

class _DashboardBranchComparison extends StatelessWidget {
  const _DashboardBranchComparison({required this.branches});

  final List<DashboardBranchMetric> branches;

  @override
  Widget build(BuildContext context) {
    final maxSales = branches.fold<double>(
      0,
      (current, branch) =>
          branch.netSales > current ? branch.netSales : current,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _InsightTitle(
          title: 'Perbandingan Cabang Hari Ini',
          subtitle: 'Pantau omzet dan jumlah tagihan setiap cabang.',
        ),
        const SizedBox(height: 12),
        for (var index = 0; index < branches.length; index++) ...[
          _DashboardBranchRow(
            branch: branches[index],
            ratio: maxSales <= 0 ? 0 : branches[index].netSales / maxSales,
          ),
          if (index < branches.length - 1) const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _DashboardBranchRow extends StatelessWidget {
  const _DashboardBranchRow({required this.branch, required this.ratio});

  final DashboardBranchMetric branch;
  final double ratio;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          flex: 3,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                branch.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: ratio.clamp(0.0, 1.0).toDouble(),
                  minHeight: 7,
                  color: const Color(0xFF0D6B3A),
                  backgroundColor: const Color(0xFFDCEAE2),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          flex: 2,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                DashboardScreen._currency(branch.netSales),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              Text(
                '${branch.paidBillsCount} tagihan',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CashierInsightsSection extends StatelessWidget {
  const _CashierInsightsSection({required this.summary});

  final DashboardSummary summary;

  @override
  Widget build(BuildContext context) {
    final topMethods = summary.paymentMethods.take(3).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeader(
          title: 'Insight Kasir',
          subtitle:
              'Sorot pembayaran, bill yang perlu ditutup, dan metode pembayaran dominan.',
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 760;

            if (!isWide) {
              return Column(
                children: [
                  _InsightCard(child: _CashierSnapshot(summary: summary)),
                  const SizedBox(height: 14),
                  _InsightCard(child: _MethodHighlights(methods: topMethods)),
                ],
              );
            }

            return Row(
              children: [
                Expanded(
                  child: _InsightCard(
                    child: _CashierSnapshot(summary: summary),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: _InsightCard(
                    child: _MethodHighlights(methods: topMethods),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _WaiterInsightsSection extends StatelessWidget {
  const _WaiterInsightsSection({required this.summary});

  final DashboardSummary summary;

  @override
  Widget build(BuildContext context) {
    final waiterLoad = summary.stationLoad.waiter;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeader(
          title: 'Insight Layanan',
          subtitle:
              'Pantau okupansi meja, item siap antar, dan ritme layanan di floor.',
        ),
        const SizedBox(height: 14),
        _InsightCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _InsightTitle(
                title: 'Status Lantai',
                subtitle: 'Prioritas layanan yang perlu ditangani waiter.',
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _MiniStat(
                      title: 'Meja Terisi',
                      value: '${summary.occupiedTables}',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _MiniStat(
                      title: 'Siap Diantar',
                      value: '${waiterLoad.readyToServeCount}',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _MiniStat(
                      title: 'Sudah Diantar',
                      value: '${waiterLoad.servedTodayCount}',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StationInsightsSection extends StatelessWidget {
  const _StationInsightsSection({
    required this.persona,
    required this.summary,
    required this.operationsStats,
  });

  final _DashboardPersona persona;
  final DashboardSummary summary;
  final _OperationsDashboardStats? operationsStats;

  @override
  Widget build(BuildContext context) {
    final station = persona.label == 'Bar'
        ? summary.stationLoad.bar
        : summary.stationLoad.kitchen;
    final stationKey = persona.label == 'Bar' ? 'BAR' : 'KITCHEN';
    final topItems = summary.topItems
        .where((item) => item.stationType == stationKey)
        .take(4)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(
          title: 'Insight ${persona.label}',
          subtitle:
              'Pantau menu yang paling sering diproses dan item yang sudah siap diteruskan.',
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 760;
            final priorityCard = _InsightCard(
              child: _StationPriorityCard(
                readyCount: station.readyCount,
                topItemsCount: topItems.length,
                personaLabel: persona.label,
              ),
            );
            final itemsCard = _InsightCard(
              child: _TopItemsList(items: topItems, title: 'Item Teraktif'),
            );

            if (!isWide) {
              return Column(
                children: [priorityCard, const SizedBox(height: 14), itemsCard],
              );
            }

            return Row(
              children: [
                Expanded(child: priorityCard),
                const SizedBox(width: 14),
                Expanded(child: itemsCard),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _InsightCard extends StatelessWidget {
  const _InsightCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: DashboardScreen._outline),
        boxShadow: [
          BoxShadow(
            color: DashboardScreen._brandDeepGreen.withValues(alpha: 0.05),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _InsightTitle extends StatelessWidget {
  const _InsightTitle({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
            color: DashboardScreen._brandDeepGreen,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: const Color(0xFF6E776C),
            height: 1.4,
          ),
        ),
      ],
    );
  }
}

class _MetricBadge extends StatelessWidget {
  const _MetricBadge({required this.label, required this.positive});

  final String label;
  final bool positive;

  @override
  Widget build(BuildContext context) {
    final color = positive
        ? DashboardScreen._brandGreen
        : const Color(0xFFA94438);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: color,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.title, required this.value});

  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFCF1),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: const Color(0xFF6E776C)),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: DashboardScreen._brandDeepGreen,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _SalesTrendChart extends StatefulWidget {
  const _SalesTrendChart({required this.points});

  final List<DashboardTrendPoint> points;

  @override
  State<_SalesTrendChart> createState() => _SalesTrendChartState();
}

class _SalesTrendChartState extends State<_SalesTrendChart> {
  late int _selectedIndex;

  @override
  void initState() {
    super.initState();
    _selectedIndex = _resolveInitialIndex(widget.points);
  }

  @override
  void didUpdateWidget(covariant _SalesTrendChart oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.points != widget.points) {
      _selectedIndex = _resolveInitialIndex(widget.points);
    }
  }

  int _resolveInitialIndex(List<DashboardTrendPoint> points) {
    if (points.isEmpty) {
      return 0;
    }

    for (var index = points.length - 1; index >= 0; index--) {
      if (points[index].netSales > 0 || points[index].paidBillsCount > 0) {
        return index;
      }
    }

    return points.length - 1;
  }

  @override
  Widget build(BuildContext context) {
    final points = widget.points;

    if (points.isEmpty) {
      return const SizedBox(
        height: 160,
        child: Center(child: Text('Belum ada data tren penjualan.')),
      );
    }

    final maxValue = points
        .map((point) => point.netSales)
        .fold<double>(0, (max, value) => value > max ? value : max);

    final selectedPoint = points[_selectedIndex.clamp(0, points.length - 1)];
    final selectedSales = DashboardScreen._currency(selectedPoint.netSales);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFCF1),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: DashboardScreen._outline.withValues(alpha: 0.8),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final salesBlock = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    selectedPoint.label,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: DashboardScreen._brandDeepGreen,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    selectedSales,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: DashboardScreen._brandDeepGreen,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              );
              final billBlock = Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: DashboardScreen._brandGreen.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${selectedPoint.paidBillsCount} bill',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: DashboardScreen._brandDeepGreen,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Sentuh bar untuk detail',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: const Color(0xFF6E776C),
                      ),
                    ),
                  ],
                ),
              );

              if (constraints.maxWidth < 340) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    salesBlock,
                    const SizedBox(height: 10),
                    Align(alignment: Alignment.centerLeft, child: billBlock),
                  ],
                );
              }

              return Row(
                children: [
                  Expanded(child: salesBlock),
                  const SizedBox(width: 12),
                  Flexible(child: billBlock),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 138,
            child: Column(
              children: [
                Expanded(
                  child: Stack(
                    children: [
                      Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: List.generate(
                          3,
                          (_) => Container(
                            height: 1,
                            color: DashboardScreen._outline.withValues(
                              alpha: 0.55,
                            ),
                          ),
                        ),
                      ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: points.asMap().entries.map((entry) {
                          final index = entry.key;
                          final point = entry.value;
                          final isSelected = index == _selectedIndex;
                          final heightFactor = maxValue <= 0
                              ? 0.12
                              : (point.netSales / maxValue).clamp(0.0, 1.0);
                          final minHeight = point.netSales <= 0 ? 6.0 : 18.0;
                          final barHeight = minHeight + (72 * heightFactor);

                          return Expanded(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () =>
                                  setState(() => _selectedIndex = index),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    AnimatedDefaultTextStyle(
                                      duration: const Duration(
                                        milliseconds: 180,
                                      ),
                                      style:
                                          Theme.of(
                                            context,
                                          ).textTheme.labelSmall?.copyWith(
                                            color: isSelected
                                                ? DashboardScreen
                                                      ._brandDeepGreen
                                                : const Color(0xFF6E776C),
                                            fontWeight: isSelected
                                                ? FontWeight.w800
                                                : FontWeight.w600,
                                          ) ??
                                          const TextStyle(),
                                      child: Text('${point.paidBillsCount}'),
                                    ),
                                    const SizedBox(height: 8),
                                    AnimatedContainer(
                                      duration: const Duration(
                                        milliseconds: 220,
                                      ),
                                      curve: Curves.easeOutCubic,
                                      width: isSelected ? 14 : 10,
                                      height: barHeight,
                                      decoration: BoxDecoration(
                                        color: isSelected
                                            ? DashboardScreen._brandGreen
                                            : DashboardScreen._brandGreen
                                                  .withValues(alpha: 0.24),
                                        borderRadius: BorderRadius.circular(7),
                                        boxShadow: isSelected
                                            ? [
                                                BoxShadow(
                                                  color: DashboardScreen
                                                      ._brandGreen
                                                      .withValues(alpha: 0.18),
                                                  blurRadius: 10,
                                                  offset: const Offset(0, 5),
                                                ),
                                              ]
                                            : null,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    AnimatedDefaultTextStyle(
                                      duration: const Duration(
                                        milliseconds: 180,
                                      ),
                                      style:
                                          Theme.of(
                                            context,
                                          ).textTheme.bodySmall?.copyWith(
                                            color: isSelected
                                                ? DashboardScreen
                                                      ._brandDeepGreen
                                                : const Color(0xFF6E776C),
                                            fontWeight: isSelected
                                                ? FontWeight.w800
                                                : FontWeight.w700,
                                          ) ??
                                          const TextStyle(),
                                      child: Text(point.label),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TopItemsList extends StatelessWidget {
  const _TopItemsList({required this.items, this.title = 'Menu Terlaris'});

  final List<DashboardTopItem> items;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _InsightTitle(
          title: title,
          subtitle: 'Item dengan jumlah penjualan tertinggi hari ini.',
        ),
        const SizedBox(height: 14),
        if (items.isEmpty)
          const Text('Belum ada item penjualan pada periode ini.')
        else
          ...items.asMap().entries.map((entry) {
            final item = entry.value;
            return Padding(
              padding: EdgeInsets.only(
                bottom: entry.key == items.length - 1 ? 0 : 10,
              ),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: DashboardScreen._brandGreen.withValues(
                        alpha: 0.10,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: Text(
                        '${entry.key + 1}',
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: DashboardScreen._brandDeepGreen,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.menuName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: DashboardScreen._brandDeepGreen,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${item.qtySold} item • ${formatStationType(item.stationType)}',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: const Color(0xFF6E776C)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    DashboardScreen._currency(item.grossTotal),
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: DashboardScreen._brandGreen,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }
}

class _PaymentMixList extends StatelessWidget {
  const _PaymentMixList({
    required this.paymentMethods,
    required this.billTypes,
  });

  final List<DashboardPaymentMethod> paymentMethods;
  final List<DashboardBillType> billTypes;

  @override
  Widget build(BuildContext context) {
    final topMethod = paymentMethods.isNotEmpty ? paymentMethods.first : null;
    final secondaryMethod = paymentMethods.length > 1
        ? paymentMethods[1]
        : null;
    final topBillType = billTypes.isNotEmpty ? billTypes.first : null;
    final secondaryBillType = billTypes.length > 1 ? billTypes[1] : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _InsightTitle(
          title: 'Pola Transaksi',
          subtitle:
              'Lihat kanal pembayaran dan layanan yang paling dominan hari ini.',
        ),
        const SizedBox(height: 14),
        if (topMethod == null && topBillType == null)
          const Text('Belum ada pola transaksi yang bisa dibaca hari ini.')
        else ...[
          Row(
            children: [
              Expanded(
                child: _MiniStat(
                  title: 'Metode Dominan',
                  value: topMethod == null
                      ? 'Belum ada'
                      : formatPaymentMethod(topMethod.paymentMethod),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MiniStat(
                  title: 'Layanan Dominan',
                  value: topBillType == null
                      ? 'Belum ada'
                      : formatBillType(topBillType.billType),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (topMethod != null)
            _LabelValueRow(
              label: '${formatPaymentMethod(topMethod.paymentMethod)} utama',
              value: DashboardScreen._currency(topMethod.total),
            ),
          if (secondaryMethod != null) ...[
            const SizedBox(height: 10),
            _LabelValueRow(
              label: formatPaymentMethod(secondaryMethod.paymentMethod),
              value: DashboardScreen._currency(secondaryMethod.total),
            ),
          ],
          if (topBillType != null) ...[
            const SizedBox(height: 14),
            _LabelValueRow(
              label:
                  '${formatBillType(topBillType.billType)} (${topBillType.billsCount} bill)',
              value: DashboardScreen._currency(topBillType.grossTotal),
            ),
          ],
          if (secondaryBillType != null) ...[
            const SizedBox(height: 10),
            _LabelValueRow(
              label:
                  '${formatBillType(secondaryBillType.billType)} (${secondaryBillType.billsCount} bill)',
              value: DashboardScreen._currency(secondaryBillType.grossTotal),
            ),
          ],
        ],
      ],
    );
  }
}

class _InventoryInsightsCard extends StatelessWidget {
  const _InventoryInsightsCard({required this.summary});

  final DashboardSummary summary;

  @override
  Widget build(BuildContext context) {
    final inventory = summary.inventory;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _InsightTitle(
          title: 'Stok dan Belanja',
          subtitle:
              'Pantau nilai stok, barang menipis, dan kebutuhan belanja yang masih terbuka.',
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 620;

            Widget statRow(_MiniStat left, _MiniStat right) {
              return Row(
                children: [
                  Expanded(child: left),
                  const SizedBox(width: 10),
                  Expanded(child: right),
                ],
              );
            }

            if (compact) {
              return Column(
                children: [
                  statRow(
                    _MiniStat(
                      title: 'Nilai Stok',
                      value: DashboardScreen._currency(
                        inventory.inventoryAssetValue,
                      ),
                    ),
                    _MiniStat(
                      title: 'Belanja Aktif',
                      value: '${inventory.openShoppingNotesCount}',
                    ),
                  ),
                  const SizedBox(height: 10),
                  statRow(
                    _MiniStat(
                      title: 'Stok Menipis',
                      value: '${inventory.lowStockItemsCount}',
                    ),
                    _MiniStat(
                      title: 'Stok Habis',
                      value: '${inventory.outOfStockItemsCount}',
                    ),
                  ),
                ],
              );
            }

            return Row(
              children: [
                Expanded(
                  child: _MiniStat(
                    title: 'Nilai Stok',
                    value: DashboardScreen._currency(
                      inventory.inventoryAssetValue,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _MiniStat(
                    title: 'Belanja Aktif',
                    value: '${inventory.openShoppingNotesCount}',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _MiniStat(
                    title: 'Stok Menipis',
                    value: '${inventory.lowStockItemsCount}',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _MiniStat(
                    title: 'Stok Habis',
                    value: '${inventory.outOfStockItemsCount}',
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 14),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: DashboardScreen._brandGreen.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            children: [
              _LabelValueRow(
                label: 'Estimasi belanja terbuka',
                value: DashboardScreen._currency(
                  inventory.shoppingEstimateTotal,
                ),
              ),
              const SizedBox(height: 10),
              _LabelValueRow(
                label: 'HPP estimasi hari ini',
                value: DashboardScreen._currency(inventory.todayEstimatedCogs),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CashierSnapshot extends StatelessWidget {
  const _CashierSnapshot({required this.summary});

  final DashboardSummary summary;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _InsightTitle(
          title: 'Kondisi Tagihan',
          subtitle:
              'Prioritas utama untuk proses bayar dan penutupan transaksi.',
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _MiniStat(
                title: 'Siap Bayar',
                value: '${summary.readyToPayBills}',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _MiniStat(
                title: 'Penjualan Hari Ini',
                value: DashboardScreen._currency(summary.todaySales),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _MiniStat(
          title: 'Rata-rata Tagihan',
          value: DashboardScreen._currency(summary.averageBill),
        ),
      ],
    );
  }
}

class _MethodHighlights extends StatelessWidget {
  const _MethodHighlights({required this.methods});

  final List<DashboardPaymentMethod> methods;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _InsightTitle(
          title: 'Metode Pembayaran',
          subtitle: 'Metode yang paling sering dipakai pelanggan hari ini.',
        ),
        const SizedBox(height: 14),
        if (methods.isEmpty)
          const Text('Belum ada pembayaran tercatat hari ini.')
        else
          ...methods.map(
            (method) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _LabelValueRow(
                label: formatPaymentMethod(method.paymentMethod),
                value: DashboardScreen._currency(method.total),
              ),
            ),
          ),
      ],
    );
  }
}

class _StationPriorityCard extends StatelessWidget {
  const _StationPriorityCard({
    required this.readyCount,
    required this.topItemsCount,
    required this.personaLabel,
  });

  final int readyCount;
  final int topItemsCount;
  final String personaLabel;

  @override
  Widget build(BuildContext context) {
    final actionLabel = personaLabel == 'Bar'
        ? 'minuman siap diteruskan'
        : 'pesanan siap diteruskan';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _InsightTitle(
          title: 'Fokus $personaLabel',
          subtitle:
              'Ringkasan prioritas yang perlu dijaga pada shift berjalan.',
        ),
        const SizedBox(height: 14),
        _MiniStat(title: 'Siap diteruskan', value: '$readyCount item'),
        const SizedBox(height: 10),
        _MiniStat(
          title: 'Menu yang banyak dipesan',
          value: '$topItemsCount item teratas',
        ),
        const SizedBox(height: 12),
        Text(
          readyCount > 0
              ? 'Ada $readyCount $actionLabel. Pastikan serah terima ke pramusaji tidak tertahan.'
              : 'Belum ada item yang siap diteruskan. Jaga ritme produksi tetap stabil.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: const Color(0xFF6E776C),
            height: 1.45,
          ),
        ),
      ],
    );
  }
}

class _LabelValueRow extends StatelessWidget {
  const _LabelValueRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: const Color(0xFF6E776C)),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          value,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: DashboardScreen._brandDeepGreen,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: const Color(0xFF6E776C),
          ),
        ),
      ],
    );
  }
}

class _DashboardReminderCard extends StatelessWidget {
  const _DashboardReminderCard({
    required this.reminders,
    required this.canManageSettings,
  });

  final DashboardReminderPayload reminders;
  final bool canManageSettings;

  @override
  Widget build(BuildContext context) {
    final items = reminders.items;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(ResponsiveContent.isDesktop(context) ? 24 : 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: DashboardScreen._outline),
        boxShadow: [
          BoxShadow(
            color: DashboardScreen._brandDeepGreen.withValues(alpha: 0.05),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: _SectionHeader(
                  title: 'Reminder Operasional',
                  subtitle:
                      'Pantau reservasi dan event yang sudah mendekat agar tidak terlewat.',
                ),
              ),
              if (canManageSettings) ...[
                const SizedBox(width: 12),
                OutlinedButton.icon(
                  onPressed: () => context.push('/settings/reminders'),
                  icon: const Icon(HeroiconsOutline.cog6Tooth, size: 16),
                  label: const Text('Atur'),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          if (items.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFCF1),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                'Belum ada pengingat yang perlu dipantau saat ini.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: const Color(0xFF6E776C),
                ),
              ),
            )
          else
            Column(
              children: items
                  .map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _ReminderItemTile(item: item),
                    ),
                  )
                  .toList(),
            ),
        ],
      ),
    );
  }
}

class _ReminderItemTile extends StatelessWidget {
  const _ReminderItemTile({required this.item});

  final DashboardReminderItem item;

  @override
  Widget build(BuildContext context) {
    final accent = item.isOverdue
        ? const Color(0xFFD94A38)
        : item.isReservation
        ? DashboardScreen._brandGreen
        : DashboardScreen._brandGold;
    final icon = item.isReservation
        ? HeroiconsOutline.calendarDays
        : item.isEventPayment
        ? HeroiconsOutline.banknotes
        : HeroiconsOutline.megaphone;

    return Material(
      color: const Color(0xFFFFFCF1),
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => context.push(item.actionRoute),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(icon, color: DashboardScreen._brandDeepGreen),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: DashboardScreen._brandDeepGreen,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.subtitle,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: const Color(0xFF6E776C),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _ReminderMetaPill(
                          label: item.isOverdue
                              ? 'Terlambat'
                              : item.isReservation
                              ? 'Reservasi'
                              : item.isEventPayment
                              ? 'Pelunasan'
                              : 'Event',
                        ),
                        if (item.scheduledAt != null)
                          _ReminderMetaPill(
                            label: _formatReminderDate(item.scheduledAt!),
                          ),
                        if (item.minutesRemaining != null)
                          _ReminderMetaPill(
                            label: _remainingLabel(item.minutesRemaining!),
                          ),
                        if (item.guestCount > 0)
                          _ReminderMetaPill(label: '${item.guestCount} tamu'),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              const Icon(
                HeroiconsOutline.chevronRight,
                color: DashboardScreen._brandDeepGreen,
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _formatReminderDate(DateTime dateTime) {
    final day = dateTime.day.toString().padLeft(2, '0');
    final month = dateTime.month.toString().padLeft(2, '0');
    final hour = dateTime.hour.toString().padLeft(2, '0');
    final minute = dateTime.minute.toString().padLeft(2, '0');
    return '$day/$month $hour:$minute';
  }

  static String _remainingLabel(int minutes) {
    if (minutes < 0) {
      final overdueMinutes = minutes.abs();
      if (overdueMinutes >= 60) {
        final hours = overdueMinutes ~/ 60;
        final rest = overdueMinutes % 60;
        if (rest == 0) {
          return 'Lewat $hours jam';
        }
        return 'Lewat $hours jam $rest menit';
      }

      return 'Lewat $overdueMinutes menit';
    }

    if (minutes >= 60) {
      final hours = minutes ~/ 60;
      final rest = minutes % 60;
      if (rest == 0) {
        return '$hours jam lagi';
      }
      return '$hours jam $rest menit lagi';
    }

    return '$minutes menit lagi';
  }
}

class _ReminderMetaPill extends StatelessWidget {
  const _ReminderMetaPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: DashboardScreen._brandGreen.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: DashboardScreen._brandDeepGreen,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _DashboardError extends StatelessWidget {
  const _DashboardError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        children: [
          Text(
            'Dashboard belum dapat dimuat.',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            'Periksa koneksi lalu coba lagi.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          FilledButton(onPressed: onRetry, child: const Text('Coba lagi')),
        ],
      ),
    );
  }
}

class _DashboardCardData {
  const _DashboardCardData({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.accent,
  });

  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color color;
  final Color accent;
}

class _DashboardHeroMetric {
  const _DashboardHeroMetric({
    required this.title,
    required this.value,
    required this.icon,
  });

  final String title;
  final String value;
  final IconData icon;
}

class _DashboardStatusPill {
  const _DashboardStatusPill({
    required this.label,
    required this.value,
    required this.tone,
  });

  final String label;
  final String value;
  final Color tone;
}

class _OperationsDashboardStats {
  const _OperationsDashboardStats({
    required this.waitingCount,
    required this.processingCount,
    required this.completedCount,
    required this.activeCount,
  });

  final int waitingCount;
  final int processingCount;
  final int completedCount;
  final int activeCount;

  factory _OperationsDashboardStats.fromItems(List<RoleQueueItem> items) {
    var waitingCount = 0;
    var processingCount = 0;
    var completedCount = 0;

    for (final item in items) {
      final status = item.status.toUpperCase();
      final isCompleted =
          status == 'READY' || status == 'SERVED' || status == 'CANCELLED';

      if (isCompleted) {
        completedCount += 1;
        continue;
      }

      if (status == 'WAITING') {
        waitingCount += 1;
        continue;
      }

      processingCount += 1;
    }

    return _OperationsDashboardStats(
      waitingCount: waitingCount,
      processingCount: processingCount,
      completedCount: completedCount,
      activeCount: waitingCount + processingCount,
    );
  }

  static _OperationsDashboardStats? fromAsyncValue(
    AsyncValue<List<RoleQueueItem>> state,
  ) {
    return state.maybeWhen(
      data: _OperationsDashboardStats.fromItems,
      orElse: () => null,
    );
  }
}

class _QuickActionData {
  const _QuickActionData({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.iconColor,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color iconColor;
  final VoidCallback onTap;
}

class _DashboardPersona {
  const _DashboardPersona({
    required this.label,
    required this.headerDescription,
    required this.metricsTitle,
    required this.metricsSubtitle,
    required this.actionsTitle,
    required this.actionsSubtitle,
    required this.noteTitle,
    required this.noteSubtitle,
    required this.noteHeadline,
  });

  final String label;
  final String headerDescription;
  final String metricsTitle;
  final String metricsSubtitle;
  final String actionsTitle;
  final String actionsSubtitle;
  final String noteTitle;
  final String noteSubtitle;
  final String noteHeadline;

  factory _DashboardPersona.fromSession({
    required List<String> roleNames,
    required List<String> permissions,
  }) {
    final role = roleNames.isEmpty ? '' : roleNames.first.toLowerCase();

    if (role == 'owner' || role == 'admin') {
      return const _DashboardPersona(
        label: 'Pemilik / Admin',
        headerDescription:
            'Pantau penjualan, tagihan aktif, dan kesiapan meja dari satu layar utama yang ringkas.',
        metricsTitle: 'Ringkasan Bisnis Hari Ini',
        metricsSubtitle:
            'Pantau omzet, meja aktif, dan ritme penjualan hari ini.',
        actionsTitle: 'Akses Prioritas',
        actionsSubtitle:
            'Masuk ke area utama yang perlu dipantau pada shift ini.',
        noteTitle: 'Catatan Manajerial',
        noteSubtitle: 'Gambaran singkat kondisi usaha hari ini.',
        noteHeadline: 'Fokus pengawasan hari ini',
      );
    }

    if (role == 'kasir') {
      return const _DashboardPersona(
        label: 'Kasir',
        headerDescription:
            'Pantau tagihan aktif, kesiapan meja, dan ritme pembayaran dari satu layar utama yang ringkas.',
        metricsTitle: 'Fokus Kasir',
        metricsSubtitle:
            'Utamakan tagihan aktif, meja siap pakai, dan pembayaran berjalan.',
        actionsTitle: 'Aksi Kasir',
        actionsSubtitle:
            'Pilih alur kerja yang paling sering dipakai saat transaksi.',
        noteTitle: 'Catatan Kasir',
        noteSubtitle:
            'Status singkat untuk membantu proses billing dan pembayaran.',
        noteHeadline: 'Prioritas kasir saat ini',
      );
    }

    if (role == 'waiter') {
      return const _DashboardPersona(
        label: 'Pramusaji',
        headerDescription:
            'Pantau meja aktif, kesiapan area makan, dan item siap antar agar pelayanan tetap lancar.',
        metricsTitle: 'Fokus Layanan',
        metricsSubtitle:
            'Prioritaskan meja aktif, kesiapan area makan, dan alur pesanan.',
        actionsTitle: 'Aksi Pramusaji',
        actionsSubtitle:
            'Buka area layanan yang dibutuhkan untuk menangani tamu.',
        noteTitle: 'Catatan Layanan',
        noteSubtitle:
            'Petunjuk singkat untuk menjaga ritme pelayanan di lantai.',
        noteHeadline: 'Prioritas pramusaji saat ini',
      );
    }

    if (role == 'kitchen') {
      return const _DashboardPersona(
        label: 'Dapur',
        headerDescription:
            'Pantau item yang menunggu, sedang diproses, dan sudah selesai agar tempo produksi dapur tetap terjaga.',
        metricsTitle: 'Fokus Produksi Dapur',
        metricsSubtitle:
            'Lihat beban antrean dan hasil produksi dapur pada shift berjalan.',
        actionsTitle: 'Aksi Dapur',
        actionsSubtitle:
            'Pantau kondisi umum sebelum masuk ke antrean produksi.',
        noteTitle: 'Catatan Dapur',
        noteSubtitle:
            'Ringkasan singkat agar tim dapur menjaga tempo produksi.',
        noteHeadline: 'Prioritas dapur saat ini',
      );
    }

    if (role == 'bar') {
      return const _DashboardPersona(
        label: 'Bar',
        headerDescription:
            'Pantau item yang menunggu, sedang diracik, dan sudah selesai agar alur minuman tetap cepat.',
        metricsTitle: 'Fokus Produksi Bar',
        metricsSubtitle:
            'Lihat beban antrean dan hasil produksi bar pada shift berjalan.',
        actionsTitle: 'Aksi Bar',
        actionsSubtitle: 'Gunakan ringkasan ini sebagai titik awal kerja bar.',
        noteTitle: 'Catatan Bar',
        noteSubtitle:
            'Ringkasan singkat agar antrean minuman tetap terkendali.',
        noteHeadline: 'Prioritas bar saat ini',
      );
    }

    return const _DashboardPersona(
      label: 'Akun Operasional',
      headerDescription:
          'Pantau kondisi utama dari akun yang sedang aktif pada satu layar ringkas.',
      metricsTitle: 'Ringkasan Hari Ini',
      metricsSubtitle: 'Pantau kondisi utama dari akun yang sedang aktif.',
      actionsTitle: 'Akses Cepat',
      actionsSubtitle: 'Buka menu yang tersedia untuk akun ini.',
      noteTitle: 'Catatan Operasional',
      noteSubtitle:
          'Ringkasan singkat berdasarkan data yang tersedia saat ini.',
      noteHeadline: 'Fokus akun saat ini',
    );
  }

  List<_DashboardCardData> buildSummaryCards(
    DashboardSummary summary, {
    required AppAccessProfile accessProfile,
    _OperationsDashboardStats? operationsStats,
  }) {
    switch (label) {
      case 'Pemilik / Admin':
        return [
          if (accessProfile.canViewBills) _openBillsCard(summary),
          if (accessProfile.isOwnerAdmin) _estimatedProfitCard(summary),
          if (accessProfile.isOwnerAdmin || accessProfile.canManageMenus)
            _lowStockItemsCard(summary),
        ];
      case 'Kasir':
        return [
          if (accessProfile.canViewBills) _openBillsCard(summary),
          if (accessProfile.canViewBills) _readyToPayBillsCard(summary),
          if (accessProfile.canViewTables) _availableTablesCard(summary),
        ];
      case 'Pramusaji':
        return [
          if (accessProfile.canViewTables) _occupiedTablesCard(summary),
          if (accessProfile.canUseOperationsQueue) _readyToServeCard(summary),
          if (accessProfile.canUseOperationsQueue) _servedTodayCard(summary),
        ];
      case 'Dapur':
        if (!accessProfile.canUseOperationsQueue) {
          return const [];
        }
        return [
          _waitingItemsCard(operationsStats),
          _processingItemsCard(operationsStats),
          _stationReadyCard(summary.stationLoad.kitchen, 'Siap Kirim'),
        ];
      case 'Bar':
        if (!accessProfile.canUseOperationsQueue) {
          return const [];
        }
        return [
          _waitingItemsCard(operationsStats),
          _processingItemsCard(operationsStats),
          _stationReadyCard(summary.stationLoad.bar, 'Siap Kirim'),
        ];
      default:
        return [
          if (accessProfile.canViewBills) _openBillsCard(summary),
          if (accessProfile.canViewBills) _todayBillsCard(summary),
          if (accessProfile.canViewTables) _availableTablesCard(summary),
        ];
    }
  }

  List<_QuickActionData> buildQuickActions({
    required BuildContext context,
    required AppAccessProfile accessProfile,
    required int pendingQrOrdersCount,
  }) {
    return buildDashboardFeatureEntries(
          accessProfile,
          pendingQrOrdersCount: pendingQrOrdersCount,
        )
        .map(
          (feature) => _QuickActionData(
            title: feature.title,
            subtitle: feature.subtitle,
            icon: feature.icon,
            iconColor: feature.color,
            onTap: () => context.push(feature.route),
          ),
        )
        .toList(growable: false);
  }

  String buildPrimaryNote(
    DashboardSummary summary, {
    _OperationsDashboardStats? operationsStats,
  }) {
    switch (label) {
      case 'Pemilik / Admin':
        return summary.openBills == 0
            ? 'Operasional relatif tenang. Gunakan waktu ini untuk memantau kesiapan meja dan pola transaksi.'
            : 'Operasional sedang berjalan aktif. Pantau keseimbangan antara layanan meja, penjualan, dan ritme transaksi.';
      case 'Kasir':
        return summary.openBills == 0
            ? 'Kasir siap menerima transaksi baru. Pastikan alur buka tagihan dan pembayaran tetap ringkas.'
            : 'Fokuskan perhatian pada tagihan yang sedang berjalan agar input pesanan, pembayaran, dan penutupan tetap lancar.';
      case 'Pramusaji':
        return summary.openBills == 0
            ? 'Area makan siap menerima tamu. Pastikan meja tetap rapi dan mudah dipakai.'
            : 'Pastikan kebutuhan tamu tertangani tanpa jeda dan meja aktif terus terpantau sepanjang layanan.';
      case 'Dapur':
        final active = operationsStats?.activeCount ?? 0;
        if (active == 0) {
          return 'Dapur siap menerima pesanan berikutnya. Jaga kesiapan area produksi dan koordinasi antar tim.';
        }

        return 'Jaga ritme produksi dapur agar alur masak, plating, dan serah terima tetap stabil.';
      case 'Bar':
        final active = operationsStats?.activeCount ?? 0;
        if (active == 0) {
          return 'Bar siap menerima pesanan minuman berikutnya. Pastikan area racik dan penyajian tetap siap dipakai.';
        }

        return 'Jaga ritme racik dan serah terima agar minuman keluar konsisten tanpa menumpuk di akhir proses.';
      default:
        return summary.openBills == 0
            ? 'Belum ada transaksi aktif saat ini. Gunakan waktu ini untuk memastikan area tetap siap dipakai.'
            : 'Pantau transaksi yang sedang berjalan agar layanan tetap rapi dan responsif.';
    }
  }

  String buildSecondaryNote(
    DashboardSummary summary, {
    _OperationsDashboardStats? operationsStats,
  }) {
    switch (label) {
      case 'Pemilik / Admin':
        return 'Gunakan ringkasan ini untuk melihat keseimbangan antara okupansi meja dan hasil penjualan.';
      case 'Kasir':
        return 'Perhatikan meja tersedia agar pembukaan tagihan baru dan perpindahan meja tetap lancar.';
      case 'Pramusaji':
        return 'Periksa kesiapan meja agar rotasi tamu dan pelayanan di area makan tetap cepat.';
      case 'Dapur':
        return 'Gunakan antrean dapur untuk memutuskan prioritas kerja, lalu teruskan item siap tanpa menunggu penumpukan.';
      case 'Bar':
        return 'Gunakan antrean bar untuk menjaga urutan racik, lalu teruskan minuman siap agar layanan tetap cepat.';
      default:
        return 'Pantau kapasitas meja dan penjualan agar layanan tetap seimbang.';
    }
  }

  bool get showOperationalNotes => label == 'Pemilik / Admin';

  bool canShowInsights(AppAccessProfile accessProfile) {
    switch (label) {
      case 'Pemilik / Admin':
        return accessProfile.isOwnerAdmin;
      case 'Kasir':
        return accessProfile.isCashier && accessProfile.canViewBills;
      case 'Pramusaji':
        return accessProfile.isWaiter &&
            (accessProfile.canViewTables ||
                accessProfile.canUseOperationsQueue);
      case 'Dapur':
        return accessProfile.isKitchen && accessProfile.canUseOperationsQueue;
      case 'Bar':
        return accessProfile.isBar && accessProfile.canUseOperationsQueue;
      default:
        return false;
    }
  }

  static _DashboardCardData _openBillsCard(DashboardSummary summary) {
    return _DashboardCardData(
      title: 'Tagihan Aktif',
      value: '${summary.openBills}',
      subtitle: '',
      icon: HeroiconsOutline.receiptPercent,
      color: DashboardScreen._brandDeepGreen,
      accent: DashboardScreen._brandGreen,
    );
  }

  static _DashboardCardData _todayBillsCard(DashboardSummary summary) {
    return _DashboardCardData(
      title: 'Bill Hari Ini',
      value: '${summary.todayBills}',
      subtitle: '',
      icon: HeroiconsOutline.receiptPercent,
      color: DashboardScreen._brandDeepGreen,
      accent: DashboardScreen._brandGreen,
    );
  }

  static _DashboardCardData _estimatedProfitCard(DashboardSummary summary) {
    return _DashboardCardData(
      title: 'Laba Estimasi',
      value: DashboardScreen._currency(summary.inventory.todayEstimatedProfit),
      subtitle: '',
      icon: HeroiconsOutline.chartBarSquare,
      color: DashboardScreen._brandGold,
      accent: DashboardScreen._brandYellow,
    );
  }

  static _DashboardCardData _lowStockItemsCard(DashboardSummary summary) {
    final hasAlert = summary.inventory.lowStockItemsCount > 0;

    return _DashboardCardData(
      title: 'Stok Perlu Dicek',
      value: '${summary.inventory.lowStockItemsCount}',
      subtitle: '',
      icon: HeroiconsOutline.archiveBoxXMark,
      color: hasAlert ? const Color(0xFFA94438) : DashboardScreen._brandGreen,
      accent: hasAlert ? const Color(0xFFF1B0A8) : const Color(0xFF159A55),
    );
  }

  static _DashboardCardData _readyToPayBillsCard(DashboardSummary summary) {
    return _DashboardCardData(
      title: 'Siap Bayar',
      value: '${summary.readyToPayBills}',
      subtitle: '',
      icon: HeroiconsOutline.banknotes,
      color: DashboardScreen._brandGold,
      accent: DashboardScreen._brandYellow,
    );
  }

  static _DashboardCardData _availableTablesCard(DashboardSummary summary) {
    return _DashboardCardData(
      title: 'Meja Tersedia',
      value: '${summary.availableTables}',
      subtitle: '',
      icon: HeroiconsOutline.checkBadge,
      color: DashboardScreen._brandGreen,
      accent: const Color(0xFF159A55),
    );
  }

  static _DashboardCardData _occupiedTablesCard(DashboardSummary summary) {
    return _DashboardCardData(
      title: 'Meja Terisi',
      value: '${summary.occupiedTables}',
      subtitle: '',
      icon: HeroiconsOutline.homeModern,
      color: DashboardScreen._brandDeepGreen,
      accent: DashboardScreen._brandGreen,
    );
  }

  static _DashboardCardData _readyToServeCard(DashboardSummary summary) {
    return _DashboardCardData(
      title: 'Siap Antar',
      value: '${summary.stationLoad.waiter.readyToServeCount}',
      subtitle: '',
      icon: HeroiconsOutline.truck,
      color: DashboardScreen._brandGold,
      accent: DashboardScreen._brandYellow,
    );
  }

  static _DashboardCardData _servedTodayCard(DashboardSummary summary) {
    return _DashboardCardData(
      title: 'Sudah Diantar',
      value: '${summary.stationLoad.waiter.servedTodayCount}',
      subtitle: '',
      icon: HeroiconsOutline.checkBadge,
      color: DashboardScreen._brandGreen,
      accent: const Color(0xFF159A55),
    );
  }

  static _DashboardCardData _stationReadyCard(
    DashboardStationStatus station,
    String title,
  ) {
    return _DashboardCardData(
      title: title,
      value: '${station.readyCount}',
      subtitle: '',
      icon: HeroiconsOutline.paperAirplane,
      color: DashboardScreen._brandGreen,
      accent: const Color(0xFF159A55),
    );
  }

  static _DashboardCardData _processingItemsCard(
    _OperationsDashboardStats? operationsStats,
  ) {
    final value = operationsStats?.processingCount ?? 0;

    return _DashboardCardData(
      title: 'Sedang Diproses',
      value: '$value',
      subtitle: '',
      icon: HeroiconsOutline.fire,
      color: DashboardScreen._brandDeepGreen,
      accent: DashboardScreen._brandGreen,
    );
  }

  static _DashboardCardData _waitingItemsCard(
    _OperationsDashboardStats? operationsStats,
  ) {
    final value = operationsStats?.waitingCount ?? 0;

    return _DashboardCardData(
      title: 'Menunggu Proses',
      value: '$value',
      subtitle: '',
      icon: HeroiconsOutline.clock,
      color: DashboardScreen._brandGold,
      accent: DashboardScreen._brandYellow,
    );
  }
}
