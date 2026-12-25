import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:heroicons_flutter/heroicons_flutter.dart';
import 'package:restopos_mobile/app/utils/app_label.dart';
import 'package:restopos_mobile/app/utils/table_display.dart';
import 'package:restopos_mobile/app/widgets/app_back_button.dart';
import 'package:restopos_mobile/app/widgets/responsive_content.dart';
import 'package:restopos_mobile/app/widgets/swipe_back_wrapper.dart';
import 'package:restopos_mobile/features/bills/data/bills_repository.dart';

class BillsScreen extends ConsumerWidget {
  const BillsScreen({super.key});

  static const _brandGreen = Color(0xFF0D6B3A);
  static const _brandDeepGreen = Color(0xFF004B36);
  static const _brandCream = Color(0xFFFFF6D8);
  static const _brandGold = Color(0xFFE3B51C);
  static const _outline = Color(0xFFFFE8A3);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final billsState = ref.watch(activeBillsProvider);
    final horizontalPadding = ResponsiveContent.horizontalPagePadding(context);

    return SwipeBackWrapper(
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: const AppTopBackButton(),
          title: const Text('Tagihan Aktif'),
        ),
        body: RefreshIndicator(
          onRefresh: () => ref.refresh(activeBillsProvider.future),
          child: Column(
            children: [
              ResponsiveContent(
                horizontalPadding: horizontalPadding,
                child: Container(
                  width: double.infinity,
                  margin: const EdgeInsets.fromLTRB(0, 8, 0, 18),
                  padding: EdgeInsets.all(
                    ResponsiveContent.isDesktop(context) ? 24 : 20,
                  ),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [_brandGreen, _brandDeepGreen],
                    ),
                    borderRadius: BorderRadius.circular(26),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pantau transaksi aktif',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Pantau tagihan aktif untuk tambahan pesanan, pembayaran, dan penutupan transaksi.',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: _brandCream.withValues(alpha: 0.95),
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: billsState.when(
                  data: (bills) {
                    if (bills.isEmpty) {
                      return ListView(
                        padding: const EdgeInsets.fromLTRB(0, 0, 0, 24),
                        children: [
                          ResponsiveContent(
                            horizontalPadding: horizontalPadding,
                            child: const Column(
                              children: [
                                SizedBox(height: 80),
                                Center(
                                  child: Text(
                                    'Belum ada tagihan aktif saat ini.',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      );
                    }

                    return ListView(
                      padding: const EdgeInsets.fromLTRB(0, 0, 0, 24),
                      children: [
                        ResponsiveContent(
                          horizontalPadding: horizontalPadding,
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final width = constraints.maxWidth;

                              if (width < 760) {
                                return Column(
                                  children: bills
                                      .map(
                                        (bill) => Padding(
                                          padding: const EdgeInsets.only(
                                            bottom: 14,
                                          ),
                                          child: _BillCard(
                                            bill: bill,
                                            statusMeta: _statusMeta(
                                              bill.status,
                                            ),
                                            onTap: () async {
                                              await context.push(
                                                '/bills/${bill.id}',
                                              );
                                              ref.invalidate(
                                                activeBillsProvider,
                                              );
                                            },
                                          ),
                                        ),
                                      )
                                      .toList(),
                                );
                              }

                              final crossAxisCount = width >= 1180 ? 3 : 2;
                              final cardWidth =
                                  (width - (14 * (crossAxisCount - 1))) /
                                  crossAxisCount;

                              return Wrap(
                                spacing: 14,
                                runSpacing: 14,
                                children: bills.map((bill) {
                                  return SizedBox(
                                    width: cardWidth,
                                    child: _BillCard(
                                      bill: bill,
                                      statusMeta: _statusMeta(bill.status),
                                      onTap: () async {
                                        await context.push('/bills/${bill.id}');
                                        ref.invalidate(activeBillsProvider);
                                      },
                                    ),
                                  );
                                }).toList(),
                              );
                            },
                          ),
                        ),
                      ],
                    );
                  },
                  error: (error, _) => ListView(
                    padding: const EdgeInsets.fromLTRB(0, 0, 0, 24),
                    children: [
                      ResponsiveContent(
                        horizontalPadding: horizontalPadding,
                        child: Column(
                          children: [
                            const SizedBox(height: 60),
                            Text(
                              'Gagal memuat tagihan aktif.',
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 8),
                            Text(error.toString(), textAlign: TextAlign.center),
                            const SizedBox(height: 16),
                            FilledButton(
                              onPressed: () =>
                                  ref.invalidate(activeBillsProvider),
                              child: const Text('Coba lagi'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String billIdentity(BillSummary bill) {
    final parts = <String>[
      formatBillType(bill.billType),
      if (bill.tableCode != null || bill.tableName != null)
        tableDisplayName(name: bill.tableName, code: bill.tableCode),
      if (bill.customerName != null && bill.customerName!.isNotEmpty)
        bill.customerName!,
    ];

    return parts.join(' | ');
  }

  static String secondaryInfo(BillSummary bill) {
    final guestLabel = bill.guestCount > 0
        ? '${bill.guestCount} tamu'
        : 'Data tamu tidak tersedia';
    final tableLabel = bill.tableName == null || bill.tableName!.isEmpty
        ? 'Transaksi tanpa meja'
        : bill.tableName!;

    return '$guestLabel | $tableLabel';
  }

  static String currency(double value) {
    final whole = value.round().toString();
    final buffer = StringBuffer();

    for (var i = 0; i < whole.length; i++) {
      final reverseIndex = whole.length - i;
      buffer.write(whole[i]);
      if (reverseIndex > 1 && reverseIndex % 3 == 1) {
        buffer.write('.');
      }
    }

    return 'Rp $buffer';
  }

  static _BillStatusMeta _statusMeta(String status) {
    switch (status) {
      case 'OPEN':
        return const _BillStatusMeta(
          label: 'Buka',
          color: Color(0xFF0D6B3A),
          icon: HeroiconsOutline.folderOpen,
        );
      case 'ORDERING':
        return const _BillStatusMeta(
          label: 'Ordering',
          color: Color(0xFF004B36),
          icon: HeroiconsOutline.clipboardDocumentList,
        );
      case 'READY_TO_PAY':
        return const _BillStatusMeta(
          label: 'Siap Bayar',
          color: Color(0xFFE3B51C),
          icon: HeroiconsOutline.wallet,
        );
      case 'PARTIALLY_PAID':
        return const _BillStatusMeta(
          label: 'Bayar Sebagian',
          color: Color(0xFF8C6A43),
          icon: HeroiconsOutline.creditCard,
        );
      default:
        return const _BillStatusMeta(
          label: 'Sudah Diantar',
          color: Color(0xFF0D6B3A),
          icon: HeroiconsOutline.checkBadge,
        );
    }
  }
}

class _BillCard extends StatelessWidget {
  const _BillCard({
    required this.bill,
    required this.statusMeta,
    required this.onTap,
  });

  final BillSummary bill;
  final _BillStatusMeta statusMeta;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: BillsScreen._outline),
            boxShadow: [
              BoxShadow(
                color: BillsScreen._brandDeepGreen.withValues(alpha: 0.06),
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
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: statusMeta.color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(statusMeta.icon, color: statusMeta.color),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          bill.billNo,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: BillsScreen._brandDeepGreen,
                              ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          BillsScreen.billIdentity(bill),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: const Color(0xFF6E776C)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Align(
                      alignment: Alignment.topRight,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: statusMeta.color.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          statusMeta.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: statusMeta.color,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _MetricTile(
                      label: 'Total Tagihan',
                      value: BillsScreen.currency(bill.grandTotal),
                      icon: HeroiconsOutline.banknotes,
                      color: BillsScreen._brandGold,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _MetricTile(
                      label: 'Sisa Bayar',
                      value: BillsScreen.currency(bill.balanceDue),
                      icon: HeroiconsOutline.receiptPercent,
                      color: BillsScreen._brandGreen,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      BillsScreen.secondaryInfo(bill),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: const Color(0xFF6E776C),
                        height: 1.45,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Icon(
                    HeroiconsOutline.chevronRight,
                    color: Color(0xFF8A958B),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 10),
          Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: const Color(0xFF6E776C)),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: const Color(0xFF004B36),
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _BillStatusMeta {
  const _BillStatusMeta({
    required this.label,
    required this.color,
    required this.icon,
  });

  final String label;
  final Color color;
  final IconData icon;
}
