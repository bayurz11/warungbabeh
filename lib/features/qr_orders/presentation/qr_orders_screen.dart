import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:heroicons_flutter/heroicons_flutter.dart';
import 'package:restopos_mobile/app/utils/app_label.dart';
import 'package:restopos_mobile/app/utils/indonesian_number.dart';
import 'package:restopos_mobile/app/widgets/app_back_button.dart';
import 'package:restopos_mobile/app/widgets/app_toast.dart';
import 'package:restopos_mobile/app/widgets/responsive_content.dart';
import 'package:restopos_mobile/app/widgets/swipe_back_wrapper.dart';
import 'package:restopos_mobile/features/bills/data/bills_repository.dart';
import 'package:restopos_mobile/features/dashboard/data/dashboard_repository.dart';
import 'package:restopos_mobile/features/notifications/data/notifications_repository.dart';
import 'package:restopos_mobile/features/operations/data/operations_repository.dart';
import 'package:restopos_mobile/features/qr_orders/data/qr_orders_repository.dart';

class QrOrdersScreen extends ConsumerStatefulWidget {
  const QrOrdersScreen({super.key});

  @override
  ConsumerState<QrOrdersScreen> createState() => _QrOrdersScreenState();
}

class _QrOrdersScreenState extends ConsumerState<QrOrdersScreen> {
  late Future<List<QrOrderRecord>> _future;
  int? _expandedOrderId;
  int? _processingOrderId;
  Timer? _pollingTimer;

  static const _brandGreen = Color(0xFF0D6B3A);
  static const _brandDeepGreen = Color(0xFF004B36);
  static const _brandCream = Color(0xFFFFF6D8);
  static const _brandGold = Color(0xFFE3B51C);
  static const _outline = Color(0xFFFFE8A3);
  static const _mutedText = Color(0xFF6E776C);

  @override
  void initState() {
    super.initState();
    _future = _load();
    _pollingTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (!mounted) {
        return;
      }
      _refresh();
    });
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    super.dispose();
  }

  Future<List<QrOrderRecord>> _load() {
    return ref.read(qrOrdersRepositoryProvider).fetchPendingOrders();
  }

  void _refresh() {
    setState(() {
      _future = _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final horizontalPadding = ResponsiveContent.horizontalPagePadding(context);

    return SwipeBackWrapper(
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: const AppTopBackButton(),
          title: const Text('Persetujuan Pesanan QR'),
        ),
        body: FutureBuilder<List<QrOrderRecord>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            if (snapshot.hasError) {
              return _ErrorState(
                message: _resolveErrorMessage(snapshot.error),
                onRetry: _refresh,
              );
            }

            final orders = snapshot.data ?? const <QrOrderRecord>[];
            final totalGrand = orders.fold<double>(
              0,
              (sum, order) => sum + order.grandTotal,
            );

            return RefreshIndicator(
              onRefresh: () async => _refresh(),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(0, 8, 0, 24),
                children: [
                  ResponsiveContent(
                    horizontalPadding: horizontalPadding,
                    child: _HeaderCard(
                      totalOrders: orders.length,
                      totalGrand: totalGrand,
                    ),
                  ),
                  const SizedBox(height: 18),
                  ResponsiveContent(
                    horizontalPadding: horizontalPadding,
                    child: orders.isEmpty
                        ? const _EmptyState()
                        : LayoutBuilder(
                            builder: (context, constraints) {
                              final width = constraints.maxWidth;
                              final cardWidth = width >= 1180
                                  ? (width - 14) / 2
                                  : width;

                              return Wrap(
                                spacing: 14,
                                runSpacing: 14,
                                children: [
                                  for (final order in orders)
                                    SizedBox(
                                      width: cardWidth,
                                      child: _QrOrderCard(
                                        order: order,
                                        expanded: _expandedOrderId == order.id,
                                        processing:
                                            _processingOrderId == order.id,
                                        onToggleExpanded: () {
                                          setState(() {
                                            _expandedOrderId =
                                                _expandedOrderId == order.id
                                                ? null
                                                : order.id;
                                          });
                                        },
                                        onApprove: () => _approveOrder(order),
                                        onReject: () => _promptReject(order),
                                      ),
                                    ),
                                ],
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _approveOrder(QrOrderRecord order) async {
    setState(() {
      _processingOrderId = order.id;
    });

    try {
      final result = await ref
          .read(qrOrdersRepositoryProvider)
          .approveOrder(order.id);

      ref.invalidate(notificationsProvider);
      ref.invalidate(activeBillsProvider);
      ref.invalidate(dashboardSummaryProvider);
      ref.invalidate(roleQueueProvider);

      if (!mounted) {
        return;
      }

      AppToast.success(
        context,
        result.billNo == null
            ? 'Pesanan QR berhasil disetujui.'
            : 'Pesanan QR disetujui dan masuk ke ${result.billNo}.',
      );

      _refresh();

      if (result.billId != null) {
        final openBill = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Pesanan berhasil disetujui'),
            content: Text(
              result.billNo == null
                  ? 'Pesanan sudah masuk ke tagihan aktif. Buka detail tagihan sekarang?'
                  : 'Pesanan sudah masuk ke ${result.billNo}. Buka detail tagihan sekarang?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Nanti'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('Buka Tagihan'),
              ),
            ],
          ),
        );

        if (mounted && openBill == true) {
          context.push('/bills/${result.billId}');
        }
      }
    } on DioException catch (error) {
      if (!mounted) {
        return;
      }
      AppToast.error(context, _resolveErrorMessage(error));
    } finally {
      if (mounted) {
        setState(() {
          _processingOrderId = null;
        });
      }
    }
  }

  Future<void> _promptReject(QrOrderRecord order) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => _RejectReasonDialog(orderNo: order.orderNo),
    );

    if (!mounted || reason == null || reason.trim().isEmpty) {
      return;
    }

    setState(() {
      _processingOrderId = order.id;
    });

    try {
      await ref
          .read(qrOrdersRepositoryProvider)
          .rejectOrder(order.id, reason: reason.trim());

      ref.invalidate(notificationsProvider);
      ref.invalidate(dashboardSummaryProvider);

      if (!mounted) {
        return;
      }

      AppToast.info(context, 'Pesanan QR berhasil ditolak.');
      _refresh();
    } on DioException catch (error) {
      if (!mounted) {
        return;
      }
      AppToast.error(context, _resolveErrorMessage(error));
    } finally {
      if (mounted) {
        setState(() {
          _processingOrderId = null;
        });
      }
    }
  }

  String _resolveErrorMessage(Object? error) {
    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map<String, dynamic>) {
        final message = data['message']?.toString().trim();
        if (message != null && message.isNotEmpty) {
          return message;
        }
      }

      final statusCode = error.response?.statusCode;
      if (statusCode != null && statusCode >= 500) {
        return 'Server belum dapat memuat pesanan QR. Silakan coba lagi.';
      }

      return switch (statusCode) {
        401 => 'Sesi login sudah berakhir. Silakan login kembali.',
        403 => 'Akun ini tidak memiliki akses persetujuan pesanan QR.',
        404 => 'Endpoint persetujuan pesanan QR belum tersedia di server.',
        _
            when error.type == DioExceptionType.connectionError ||
                error.type == DioExceptionType.connectionTimeout ||
                error.type == DioExceptionType.receiveTimeout =>
          'Tidak dapat terhubung ke server. Periksa koneksi internet.',
        _ => 'Gagal memuat pesanan QR.',
      };
    }

    return 'Gagal memuat pesanan QR.';
  }
}

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({required this.totalOrders, required this.totalGrand});

  final int totalOrders;
  final double totalGrand;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(ResponsiveContent.isDesktop(context) ? 24 : 20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            _QrOrdersScreenState._brandGreen,
            _QrOrdersScreenState._brandDeepGreen,
          ],
        ),
        borderRadius: BorderRadius.circular(26),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Persetujuan Pesanan QR',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Tinjau pesanan pelanggan dari scan QR meja, lalu setujui agar masuk ke tagihan aktif atau tolak bila perlu.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: _QrOrdersScreenState._brandCream.withValues(alpha: 0.95),
              height: 1.45,
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _HeaderBadge(
                icon: HeroiconsOutline.qrCode,
                label: '$totalOrders menunggu',
              ),
              _HeaderBadge(
                icon: HeroiconsOutline.banknotes,
                label: formatRupiah(totalGrand),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeaderBadge extends StatelessWidget {
  const _HeaderBadge({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 18),
          const SizedBox(width: 8),
          Text(
            label,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _QrOrderCard extends StatelessWidget {
  const _QrOrderCard({
    required this.order,
    required this.expanded,
    required this.processing,
    required this.onToggleExpanded,
    required this.onApprove,
    required this.onReject,
  });

  final QrOrderRecord order;
  final bool expanded;
  final bool processing;
  final VoidCallback onToggleExpanded;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    final stationLabels = order.stations
        .map((station) => formatStationType(station))
        .toList();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: _QrOrdersScreenState._outline),
        boxShadow: [
          BoxShadow(
            color: _QrOrdersScreenState._brandDeepGreen.withValues(alpha: 0.06),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: const Color(0xFFDFF3E7),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Icon(
                  HeroiconsOutline.qrCode,
                  color: _QrOrdersScreenState._brandGreen,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      order.orderNo,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: _QrOrdersScreenState._brandDeepGreen,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${order.table?.code ?? '-'} • ${order.table?.name ?? 'Meja tidak ditemukan'}',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: _QrOrdersScreenState._mutedText,
                      ),
                    ),
                  ],
                ),
              ),
              _StatusPill(
                label: 'Menunggu',
                color: _QrOrdersScreenState._brandGold,
                background: const Color(0xFFFFF4C7),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _InfoChip(
                icon: HeroiconsOutline.user,
                label: order.customerName ?? 'Guest QR',
              ),
              _InfoChip(
                icon: HeroiconsOutline.users,
                label: '${order.guestCount} tamu',
              ),
              _InfoChip(
                icon: HeroiconsOutline.clock,
                label: _formatDateTime(order.submittedAt),
              ),
              for (final station in stationLabels)
                _InfoChip(
                  icon: station == 'Bar'
                      ? HeroiconsOutline.beaker
                      : HeroiconsOutline.fire,
                  label: station,
                ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _MetricCard(
                  label: 'Total item',
                  value: '${order.totalItems} item',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MetricCard(
                  label: 'Total pesanan',
                  value: formatRupiah(order.grandTotal),
                  highlight: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (expanded) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFCF2),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: _QrOrdersScreenState._outline),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Detail pesanan',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: _QrOrdersScreenState._brandDeepGreen,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...order.items.map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _OrderItemTile(item: item),
                    ),
                  ),
                  if (order.notes != null && order.notes!.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Catatan pelanggan',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: _QrOrdersScreenState._brandDeepGreen,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      order.notes!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: _QrOrdersScreenState._mutedText,
                        height: 1.4,
                      ),
                    ),
                  ],
                  if (order.customerPhone != null &&
                      order.customerPhone!.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      'Kontak: ${order.customerPhone!}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: _QrOrdersScreenState._mutedText,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: processing ? null : onToggleExpanded,
                  icon: Icon(
                    expanded
                        ? HeroiconsOutline.chevronUp
                        : HeroiconsOutline.chevronDown,
                  ),
                  label: Text(expanded ? 'Sembunyikan' : 'Lihat Detail'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: processing ? null : onApprove,
                  icon: processing
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(HeroiconsOutline.check),
                  label: const Text('Setujui'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: processing ? null : onReject,
              icon: const Icon(HeroiconsOutline.xMark),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFA94438),
                side: const BorderSide(color: Color(0xFFF1C1B9)),
              ),
              label: const Text('Tolak Pesanan'),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDateTime(DateTime? value) {
    if (value == null) {
      return 'Waktu belum tersedia';
    }

    final day = value.day.toString().padLeft(2, '0');
    final month = value.month.toString().padLeft(2, '0');
    final hour = value.hour.toString().padLeft(2, '0');
    final minute = value.minute.toString().padLeft(2, '0');
    return '$day/$month/${value.year} $hour:$minute';
  }
}

class _OrderItemTile extends StatelessWidget {
  const _OrderItemTile({required this.item});

  final QrOrderItemRecord item;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFFFE8A3)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  item.menuName,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: _QrOrdersScreenState._brandDeepGreen,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              _StatusPill(
                label: formatStationType(item.stationType),
                color: _QrOrdersScreenState._brandGreen,
                background: const Color(0xFFDFF3E7),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${item.qty} x ${formatRupiah(item.unitPrice)}',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: _QrOrdersScreenState._mutedText,
                  ),
                ),
              ),
              Text(
                formatRupiah(item.lineTotal),
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: _QrOrdersScreenState._brandDeepGreen,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          if (item.notes != null && item.notes!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Catatan: ${item.notes!}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: _QrOrdersScreenState._mutedText,
                height: 1.35,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: highlight ? const Color(0xFFFFF4C7) : const Color(0xFFF6FBF7),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: _QrOrdersScreenState._mutedText,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: highlight
                  ? _QrOrdersScreenState._brandGold
                  : _QrOrdersScreenState._brandDeepGreen,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF6FBF7),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: _QrOrdersScreenState._brandGreen),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: _QrOrdersScreenState._brandDeepGreen,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.label,
    required this.color,
    required this.background,
  });

  final String label;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: color,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _RejectReasonDialog extends StatefulWidget {
  const _RejectReasonDialog({required this.orderNo});

  final String orderNo;

  @override
  State<_RejectReasonDialog> createState() => _RejectReasonDialogState();
}

class _RejectReasonDialogState extends State<_RejectReasonDialog> {
  final _formKey = GlobalKey<FormState>();
  final _reasonController = TextEditingController();

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Tolak Pesanan QR'),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _reasonController,
          maxLines: 3,
          decoration: InputDecoration(
            labelText: 'Alasan penolakan',
            hintText: 'Contoh: item sedang habis',
            helperText: widget.orderNo,
          ),
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Alasan wajib diisi.';
            }
            return null;
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) {
              return;
            }
            Navigator.of(context).pop(_reasonController.text.trim());
          },
          child: const Text('Tolak'),
        ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _QrOrdersScreenState._outline),
      ),
      child: Column(
        children: [
          const Icon(
            HeroiconsOutline.checkBadge,
            size: 34,
            color: _QrOrdersScreenState._brandGreen,
          ),
          const SizedBox(height: 12),
          Text(
            'Tidak ada pesanan QR yang menunggu persetujuan.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: _QrOrdersScreenState._brandDeepGreen,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Pesanan baru dari scan QR meja akan muncul di halaman ini.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: _QrOrdersScreenState._mutedText,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Gagal memuat pesanan QR.',
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text('Coba lagi')),
          ],
        ),
      ),
    );
  }
}
