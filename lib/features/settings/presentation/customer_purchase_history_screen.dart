import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:heroicons_flutter/heroicons_flutter.dart';
import 'package:restopos_mobile/app/widgets/app_back_button.dart';
import 'package:restopos_mobile/app/widgets/responsive_content.dart';
import 'package:restopos_mobile/app/widgets/swipe_back_wrapper.dart';
import 'package:restopos_mobile/features/settings/data/master_data_repository.dart';
import 'package:restopos_mobile/features/settings/presentation/master_data_shared.dart';

class CustomerPurchaseHistoryScreen extends ConsumerStatefulWidget {
  const CustomerPurchaseHistoryScreen({super.key, required this.customerId});

  final int customerId;

  @override
  ConsumerState<CustomerPurchaseHistoryScreen> createState() =>
      _CustomerPurchaseHistoryScreenState();
}

class _CustomerPurchaseHistoryScreenState
    extends ConsumerState<CustomerPurchaseHistoryScreen> {
  late Future<CustomerPurchaseHistory> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<CustomerPurchaseHistory> _load() => ref
      .read(masterDataRepositoryProvider)
      .fetchCustomerPurchaseHistory(widget.customerId);

  Future<void> _refresh() async {
    final future = _load();
    setState(() => _future = future);
    await future;
  }

  @override
  Widget build(BuildContext context) {
    final horizontalPadding = ResponsiveContent.horizontalPagePadding(context);

    return SwipeBackWrapper(
      fallbackRoute: '/settings/master-data/customers',
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: const AppTopBackButton(
            fallbackRoute: '/settings/master-data/customers',
          ),
          title: const Text('Riwayat Belanja'),
        ),
        body: FutureBuilder<CustomerPurchaseHistory>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            if (snapshot.hasError) {
              final error = snapshot.error;
              final message = error is DioException
                  ? masterDataDioMessage(error, 'Gagal memuat riwayat belanja.')
                  : 'Gagal memuat riwayat belanja.';
              return MasterDataErrorState(message: message, onRetry: _refresh);
            }

            final history = snapshot.data!;
            return RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(0, 8, 0, 32),
                children: [
                  ResponsiveContent(
                    horizontalPadding: horizontalPadding,
                    child: _CustomerHeader(history: history),
                  ),
                  const SizedBox(height: 18),
                  ResponsiveContent(
                    horizontalPadding: horizontalPadding,
                    child: _SummarySection(history: history),
                  ),
                  const SizedBox(height: 22),
                  ResponsiveContent(
                    horizontalPadding: horizontalPadding,
                    child: Text(
                      'Transaksi Pelanggan',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: const Color(0xFF004B36),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ResponsiveContent(
                    horizontalPadding: horizontalPadding,
                    child: history.purchases.isEmpty
                        ? const MasterDataEmptyState(
                            message:
                                'Belum ada transaksi berbayar untuk pelanggan ini.',
                          )
                        : Column(
                            children: history.purchases
                                .map(
                                  (purchase) => Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: _PurchaseCard(purchase: purchase),
                                  ),
                                )
                                .toList(growable: false),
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
}

class _CustomerHeader extends StatelessWidget {
  const _CustomerHeader({required this.history});

  final CustomerPurchaseHistory history;

  @override
  Widget build(BuildContext context) {
    final customer = history.customer;
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0D6B3A), Color(0xFF004B36)],
        ),
        borderRadius: BorderRadius.circular(28),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Icon(HeroiconsOutline.user, color: Colors.white),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  customer.name,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (customer.phone?.isNotEmpty == true) ...[
                  const SizedBox(height: 5),
                  Text(
                    customer.phone!,
                    style: const TextStyle(color: Color(0xFFFFF6D8)),
                  ),
                ],
                if (customer.email?.isNotEmpty == true) ...[
                  const SizedBox(height: 3),
                  Text(
                    customer.email!,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.78),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SummarySection extends StatelessWidget {
  const _SummarySection({required this.history});

  final CustomerPurchaseHistory history;

  @override
  Widget build(BuildContext context) {
    final entries = [
      (
        'Total transaksi',
        '${history.transactionCount} transaksi',
        HeroiconsOutline.receiptPercent,
        const Color(0xFF0D6B3A),
      ),
      (
        'Total belanja',
        _currency(history.totalSpent),
        HeroiconsOutline.banknotes,
        const Color(0xFFE3B51C),
      ),
      (
        'Rata-rata',
        _currency(history.averageTransaction),
        HeroiconsOutline.chartBar,
        const Color(0xFF004B36),
      ),
      (
        'Terakhir belanja',
        _dateTime(history.lastPurchaseAt),
        HeroiconsOutline.calendarDays,
        const Color(0xFFB86812),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 900 ? 4 : 2;
        final spacing = 12.0;
        final width =
            (constraints.maxWidth - (spacing * (columns - 1))) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: entries
              .map(
                (entry) => SizedBox(
                  width: width,
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: const Color(0xFFFFE8A3)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: entry.$4.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(entry.$3, color: entry.$4, size: 21),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                entry.$1,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: const Color(0xFF6E776C)),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                entry.$2,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleSmall
                                    ?.copyWith(
                                      color: const Color(0xFF004B36),
                                      fontWeight: FontWeight.w800,
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              )
              .toList(growable: false),
        );
      },
    );
  }
}

class _PurchaseCard extends StatelessWidget {
  const _PurchaseCard({required this.purchase});

  final CustomerPurchaseItem purchase;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFFFE8A3)),
      ),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        tilePadding: const EdgeInsets.fromLTRB(18, 10, 18, 10),
        childrenPadding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: const Color(0xFF0D6B3A).withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(
            HeroiconsOutline.shoppingCart,
            color: Color(0xFF0D6B3A),
          ),
        ),
        title: Text(
          purchase.billNo,
          style: const TextStyle(
            color: Color(0xFF004B36),
            fontWeight: FontWeight.w800,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Text(
            '${_dateTime(purchase.purchasedAt)}  •  ${_billType(purchase.billType)}',
          ),
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              _currency(purchase.paidTotal),
              style: const TextStyle(
                color: Color(0xFF004B36),
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              _status(purchase.status),
              style: const TextStyle(fontSize: 11, color: Color(0xFF6E776C)),
            ),
          ],
        ),
        children: [
          const Divider(height: 1),
          const SizedBox(height: 12),
          if (purchase.items.isEmpty)
            const Align(
              alignment: Alignment.centerLeft,
              child: Text('Rincian item tidak tersedia.'),
            )
          else
            ...purchase.items.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(child: Text('${item.quantity}x ${item.name}')),
                    Text(
                      _currency(item.lineTotal),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => context.push('/bills/${purchase.id}'),
              icon: const Icon(HeroiconsOutline.receiptPercent),
              label: const Text('Lihat Detail Tagihan'),
            ),
          ),
        ],
      ),
    );
  }
}

String _currency(double value) {
  final digits = value.round().toString();
  final formatted = digits.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => '.',
  );
  return 'Rp $formatted';
}

String _dateTime(DateTime? value) {
  if (value == null) return 'Belum ada';
  final local = value.toLocal();
  String two(int number) => number.toString().padLeft(2, '0');
  return '${two(local.day)}/${two(local.month)}/${local.year} ${two(local.hour)}:${two(local.minute)}';
}

String _billType(String value) => switch (value) {
  'DINE_IN' => 'Makan di Tempat',
  'TAKE_AWAY' => 'Take Away',
  'CATERING' => 'Katering / Event',
  'RESERVATION' => 'Reservasi',
  'DELIVERY' => 'Delivery',
  _ => 'Transaksi',
};

String _status(String value) => switch (value) {
  'PAID' || 'CLOSED' => 'Lunas',
  'PARTIALLY_PAID' => 'Dibayar sebagian',
  'READY_TO_PAY' => 'Siap bayar',
  'ORDERING' => 'Ordering',
  'REFUNDED' => 'Refund',
  _ => value.replaceAll('_', ' '),
};
