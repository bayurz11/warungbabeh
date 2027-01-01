import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:heroicons_flutter/heroicons_flutter.dart';
import 'package:restopos_mobile/app/session/access_profile.dart';
import 'package:restopos_mobile/app/notifications/operational_notification_route.dart';
import 'package:restopos_mobile/app/session/session_controller.dart';
import 'package:restopos_mobile/app/widgets/app_back_button.dart';
import 'package:restopos_mobile/app/widgets/swipe_back_wrapper.dart';
import 'package:restopos_mobile/features/notifications/data/notifications_repository.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  Timer? _pollingTimer;
  bool _pollingRefreshInProgress = false;
  bool _isMarkingAllRead = false;

  static const _brandGreen = Color(0xFF0D6B3A);
  static const _brandDeepGreen = Color(0xFF004B36);
  static const _brandCream = Color(0xFFFFF6D8);
  static const _outline = Color(0xFFFFE8A3);
  static const _textMuted = Color(0xFF6E776C);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startNotificationsPolling();
    });
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(notificationsProvider);

    return SwipeBackWrapper(
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: const AppTopBackButton(),
          title: const Text('Pusat Notifikasi'),
        ),
        body: RefreshIndicator(
          onRefresh: _refreshNotificationData,
          child: state.when(
            data: (data) => ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [_brandGreen, _brandDeepGreen],
                    ),
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: [
                      BoxShadow(
                        color: _brandDeepGreen.withValues(alpha: 0.14),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pusat Pemberitahuan',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Pantau antrean dapur, bar, pengantaran pramusaji, persetujuan QR, dan tagihan yang masih perlu tindakan.',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: _brandCream.withValues(alpha: 0.95),
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 12),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final cards = [
                            _SummaryCard(
                              icon: HeroiconsOutline.fire,
                              label: 'Antrean Dapur',
                              value: '${data.summary.kitchenQueueCount}',
                              unreadCount: data.summary.kitchenQueueUnreadCount,
                              accent: const Color(0xFFFFE7A8),
                            ),
                            _SummaryCard(
                              icon: HeroiconsOutline.beaker,
                              label: 'Antrean Bar',
                              value: '${data.summary.barQueueCount}',
                              unreadCount: data.summary.barQueueUnreadCount,
                              accent: const Color(0xFFFFE7A8),
                            ),
                            _SummaryCard(
                              icon: HeroiconsOutline.truck,
                              label: 'Siap Diantar',
                              value: '${data.summary.readyItemsCount}',
                              unreadCount: data.summary.readyItemsUnreadCount,
                              accent: const Color(0xFFB9F3CC),
                            ),
                            _SummaryCard(
                              icon: HeroiconsOutline.qrCode,
                              label: 'Pending QR',
                              value: '${data.summary.pendingQrOrdersCount}',
                              unreadCount:
                                  data.summary.pendingQrOrdersUnreadCount,
                              accent: const Color(0xFFD6F2FF),
                            ),
                            _SummaryCard(
                              icon: HeroiconsOutline.banknotes,
                              label: 'Aksi Tagihan',
                              value: '${data.summary.cashierActionBillsCount}',
                              unreadCount:
                                  data.summary.cashierActionUnreadCount,
                              accent: const Color(0xFFF4D9B0),
                            ),
                          ];

                          final columns = constraints.maxWidth >= 900
                              ? 5
                              : constraints.maxWidth >= 560
                              ? 3
                              : 2;
                          const spacing = 8.0;
                          final cardWidth =
                              (constraints.maxWidth -
                                  (spacing * (columns - 1))) /
                              columns;

                          return Wrap(
                            spacing: spacing,
                            runSpacing: spacing,
                            children: cards
                                .map(
                                  (card) =>
                                      SizedBox(width: cardWidth, child: card),
                                )
                                .toList(),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                _SectionHeader(
                  title: 'Notifikasi Terbaru',
                  subtitle: data.summary.totalUnreadCount > 0
                      ? '${data.summary.totalUnreadCount} belum dibaca dari ${data.items.length} notifikasi'
                      : '${data.items.length} notifikasi terbaru',
                  action: data.summary.totalUnreadCount <= 0
                      ? null
                      : OutlinedButton.icon(
                          onPressed: _isMarkingAllRead
                              ? null
                              : () => _handleMarkAllRead(context),
                          icon: _isMarkingAllRead
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(
                                  HeroiconsOutline.checkCircle,
                                  size: 18,
                                ),
                          label: Text(
                            _isMarkingAllRead ? 'Memproses...' : 'Baca Semua',
                          ),
                        ),
                ),
                const SizedBox(height: 12),
                if (data.items.isEmpty)
                  const _EmptyState(message: 'Belum ada notifikasi saat ini.')
                else
                  ...data.items.map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _NotificationCard(item: item),
                    ),
                  ),
              ],
            ),
            error: (error, _) => ListView(
              padding: const EdgeInsets.fromLTRB(20, 40, 20, 24),
              children: [
                Text(
                  'Gagal memuat notifikasi.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(error.toString(), textAlign: TextAlign.center),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => ref.invalidate(notificationsProvider),
                  child: const Text('Coba lagi'),
                ),
              ],
            ),
            loading: () => ListView(
              padding: const EdgeInsets.fromLTRB(20, 40, 20, 24),
              children: const [
                SizedBox(
                  height: 240,
                  child: Center(child: CircularProgressIndicator()),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _handleMarkAllRead(BuildContext context) async {
    setState(() {
      _isMarkingAllRead = true;
    });

    try {
      await ref
          .read(notificationsRepositoryProvider)
          .markAllNotificationsRead();
      await _refreshNotificationData();

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Semua notifikasi telah ditandai dibaca.'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isMarkingAllRead = false;
        });
      }
    }
  }

  Future<void> _refreshNotificationData() async {
    final _ = await ref.refresh(notificationsProvider.future);
  }

  void _startNotificationsPolling() {
    final session = ref.read(sessionControllerProvider).session;
    final interval = _notificationsPollingInterval(
      AppAccessProfile.fromSession(session),
    );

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
        final _ = await ref.refresh(notificationsProvider.future);
      } catch (_) {
        // Pertahankan data terakhir saat koneksi sementara terganggu.
      } finally {
        _pollingRefreshInProgress = false;
      }
    });
  }

  Duration? _notificationsPollingInterval(AppAccessProfile accessProfile) {
    if (!accessProfile.canViewNotifications) {
      return null;
    }

    if (accessProfile.isKitchen || accessProfile.isBar) {
      return const Duration(seconds: 20);
    }

    if (accessProfile.isCashier || accessProfile.isWaiter) {
      return const Duration(seconds: 30);
    }

    if (accessProfile.isOwnerAdmin) {
      return const Duration(seconds: 45);
    }

    return const Duration(seconds: 60);
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.unreadCount,
    required this.accent,
  });

  final IconData icon;
  final String label;
  final String value;
  final int unreadCount;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: accent, size: 18),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.86),
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Text(
                      value,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (unreadCount > 0) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '$unreadCount baru',
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.subtitle,
    this.action,
  });

  final String title;
  final String subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: _NotificationsScreenState._brandDeepGreen,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: _NotificationsScreenState._textMuted,
                ),
              ),
            ],
          ),
        ),
        if (action != null) ...[const SizedBox(width: 12), action!],
      ],
    );
  }
}

class _NotificationCard extends ConsumerWidget {
  const _NotificationCard({required this.item});

  final NotificationItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final meta = _NotificationMeta.fromItem(item);

    return Material(
      color: item.isRead ? Colors.white : const Color(0xFFFFFCF2),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => _handleTap(context, ref),
        child: Ink(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: item.isRead
                  ? _NotificationsScreenState._outline
                  : const Color(0xFFE3B51C),
              width: item.isRead ? 1 : 1.4,
            ),
            boxShadow: [
              BoxShadow(
                color: _NotificationsScreenState._brandDeepGreen.withValues(
                  alpha: 0.05,
                ),
                blurRadius: 12,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: meta.color.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(meta.icon, color: meta.color),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            if (!item.isRead) ...[
                              Container(
                                width: 8,
                                height: 8,
                                decoration: const BoxDecoration(
                                  color: Color(0xFFE3B51C),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 7),
                            ],
                            Expanded(
                              child: Text(
                                item.title,
                                style: Theme.of(context).textTheme.titleSmall
                                    ?.copyWith(
                                      fontWeight: FontWeight.w800,
                                      color: _NotificationsScreenState
                                          ._brandDeepGreen,
                                    ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          item.message,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: _NotificationsScreenState._textMuted,
                                height: 1.3,
                              ),
                        ),
                      ],
                    ),
                  ),
                  if (item.billId != null || item.entityType == 'qr_order') ...[
                    const SizedBox(width: 8),
                    const Icon(
                      HeroiconsOutline.chevronRight,
                      color: _NotificationsScreenState._brandDeepGreen,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _Badge(label: meta.channelLabel, color: meta.color),
                  if (item.occurredAt != null)
                    _Badge(
                      label: _formatDateTime(item.occurredAt!),
                      color: const Color(0xFF6B7A6F),
                    ),
                  if (!item.isRead)
                    const _Badge(label: 'Baru', color: Color(0xFFE3B51C)),
                  if (item.billId != null)
                    _Badge(
                      label: item.meta['bill_no']?.toString() ?? 'Bill',
                      color: const Color(0xFF004B36),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _handleTap(BuildContext context, WidgetRef ref) async {
    if (!item.isRead) {
      try {
        await _markRead(ref);
      } catch (_) {
        // Navigation remains available if marking the notification fails.
      }
    }

    if (!context.mounted) {
      return;
    }

    final access = AppAccessProfile.fromSession(
      ref.read(sessionControllerProvider).session,
    );
    final route = operationalNotificationRoute({
      'channel': item.channel,
      if (item.billId != null) 'bill_id': item.billId,
    }, access);
    if (route != null) {
      await context.push(route);
      if (context.mounted) {
        await _refreshLinkedData(ref);
      }
    }
  }

  Future<void> _markRead(WidgetRef ref) async {
    await ref
        .read(notificationsRepositoryProvider)
        .markNotificationRead(
          channel: item.channel,
          entityType: item.entityType,
          entityId: item.entityId,
        );
    await _refreshLinkedData(ref);
  }

  Future<void> _refreshLinkedData(WidgetRef ref) async {
    final _ = await ref.refresh(notificationsProvider.future);
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _NotificationsScreenState._outline),
      ),
      child: Column(
        children: [
          Icon(
            HeroiconsOutline.bellSlash,
            color: _NotificationsScreenState._brandGreen.withValues(alpha: 0.7),
            size: 30,
          ),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: _NotificationsScreenState._textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _NotificationMeta {
  const _NotificationMeta({
    required this.icon,
    required this.color,
    required this.channelLabel,
  });

  final IconData icon;
  final Color color;
  final String channelLabel;

  factory _NotificationMeta.fromItem(NotificationItem item) {
    switch (item.channel) {
      case 'kitchen_new':
        return const _NotificationMeta(
          icon: HeroiconsOutline.fire,
          color: Color(0xFFE3B51C),
          channelLabel: 'Dapur',
        );
      case 'bar_new':
        return const _NotificationMeta(
          icon: HeroiconsOutline.beaker,
          color: Color(0xFF0D6B3A),
          channelLabel: 'Bar',
        );
      case 'waiter_ready':
        return const _NotificationMeta(
          icon: HeroiconsOutline.truck,
          color: Color(0xFF004B36),
          channelLabel: 'Pramusaji',
        );
      case 'qr_pending':
        return const _NotificationMeta(
          icon: HeroiconsOutline.qrCode,
          color: Color(0xFF5B7CF0),
          channelLabel: 'Pesanan QR',
        );
      case 'cashier_bill':
        return const _NotificationMeta(
          icon: HeroiconsOutline.banknotes,
          color: Color(0xFF8C6A43),
          channelLabel: 'Kasir',
        );
      default:
        return const _NotificationMeta(
          icon: HeroiconsOutline.bellAlert,
          color: Color(0xFF004B36),
          channelLabel: 'Umum',
        );
    }
  }
}

String _formatDateTime(DateTime value) {
  final local = value.toLocal();
  final day = local.day.toString().padLeft(2, '0');
  final month = local.month.toString().padLeft(2, '0');
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');

  return '$day/$month ${local.year} $hour:$minute';
}
