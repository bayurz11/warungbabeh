import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:heroicons_flutter/heroicons_flutter.dart';
import 'package:restopos_mobile/app/utils/app_label.dart';
import 'package:restopos_mobile/app/utils/table_display.dart';
import 'package:restopos_mobile/app/widgets/app_back_button.dart';
import 'package:restopos_mobile/app/widgets/swipe_back_wrapper.dart';
import 'package:restopos_mobile/features/bills/data/bills_repository.dart';

class BillHistoryScreen extends ConsumerWidget {
  const BillHistoryScreen({super.key});

  static const _brandGreen = Color(0xFF0D6B3A);
  static const _brandDeepGreen = Color(0xFF004B36);
  static const _brandCream = Color(0xFFFFF6D8);
  static const _outline = Color(0xFFFFE8A3);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final billsState = ref.watch(recentBillsProvider);

    return SwipeBackWrapper(
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: const AppTopBackButton(),
          title: const Text('Riwayat Transaksi'),
        ),
        body: RefreshIndicator(
          onRefresh: () => ref.refresh(recentBillsProvider.future),
          child: Column(
            children: [
              Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(20, 8, 20, 18),
                padding: const EdgeInsets.all(20),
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
                      'Riwayat tagihan terakhir',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Lihat transaksi yang sudah selesai, dibatalkan, atau dikembalikan.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: _brandCream.withValues(alpha: 0.95),
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: billsState.when(
                  data: (bills) {
                    if (bills.isEmpty) {
                      return ListView(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                        children: const [
                          SizedBox(height: 80),
                          Center(
                            child: Text(
                              'Belum ada riwayat transaksi yang selesai.',
                            ),
                          ),
                        ],
                      );
                    }

                    final sections = _buildSections(bills);

                    return ListView.separated(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                      itemCount: sections.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 14),
                      itemBuilder: (context, index) {
                        final section = sections[index];

                        return _HistoryDateSection(
                          section: section,
                          onTapBill: (bill) async {
                            await context.push('/bills/${bill.id}');
                            ref.invalidate(recentBillsProvider);
                          },
                          statusMetaBuilder: _statusMeta,
                        );
                      },
                    );
                  },
                  error: (error, _) => ListView(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                    children: [
                      const SizedBox(height: 60),
                      Text(
                        'Gagal memuat riwayat transaksi.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      Text(error.toString(), textAlign: TextAlign.center),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: () => ref.invalidate(recentBillsProvider),
                        child: const Text('Coba lagi'),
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

  static String _identity(BillSummary bill) {
    final parts = <String>[
      formatBillType(bill.billType),
      if (bill.tableCode != null || bill.tableName != null)
        tableDisplayName(name: bill.tableName, code: bill.tableCode),
      if (bill.customerName != null && bill.customerName!.isNotEmpty)
        bill.customerName!,
    ];

    return parts.join(' | ');
  }

  static List<_HistorySection> _buildSections(List<BillSummary> bills) {
    final sortedBills = [...bills]
      ..sort((a, b) {
        final aTime =
            a.historyTimestamp ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bTime =
            b.historyTimestamp ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bTime.compareTo(aTime);
      });

    final sections = <_HistorySection>[];

    for (final bill in sortedBills) {
      final timestamp = bill.historyTimestamp;
      final sectionKey = _dateKey(timestamp);

      if (sections.isEmpty || sections.last.key != sectionKey) {
        sections.add(
          _HistorySection(
            key: sectionKey,
            title: _formatSectionDate(timestamp),
            subtitle: _buildSectionSubtitle(timestamp),
            bills: [bill],
          ),
        );
      } else {
        sections.last.bills.add(bill);
      }
    }

    return sections;
  }

  static String _dateKey(DateTime? value) {
    if (value == null) {
      return 'tanpa-tanggal';
    }

    final local = value.toLocal();
    return '${local.year.toString().padLeft(4, '0')}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')}';
  }

  static String _formatSectionDate(DateTime? value) {
    if (value == null) {
      return 'Tanggal belum tersedia';
    }

    final local = value.toLocal();
    const monthNames = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];

    return '${local.day.toString().padLeft(2, '0')} ${monthNames[local.month - 1]} ${local.year}';
  }

  static String _buildSectionSubtitle(DateTime? value) {
    if (value == null) {
      return 'Riwayat transaksi tanpa waktu transaksi.';
    }

    return 'Kelompok transaksi selesai pada tanggal ini.';
  }

  static String _formatTime(DateTime? value) {
    if (value == null) {
      return '--:--';
    }

    final local = value.toLocal();
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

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

    return 'Rp $buffer';
  }

  _HistoryStatusMeta _statusMeta(String status) {
    return switch (status) {
      'PAID' => const _HistoryStatusMeta(
        label: 'Lunas',
        color: Color(0xFF0D6B3A),
        icon: HeroiconsOutline.checkBadge,
      ),
      'REFUND' => const _HistoryStatusMeta(
        label: 'Pengembalian',
        color: Color(0xFFA94438),
        icon: HeroiconsOutline.arrowUturnLeft,
      ),
      'VOID' => const _HistoryStatusMeta(
        label: 'Dibatalkan',
        color: Color(0xFF8C6A43),
        icon: HeroiconsOutline.noSymbol,
      ),
      _ => const _HistoryStatusMeta(
        label: 'Selesai',
        color: Color(0xFF004B36),
        icon: HeroiconsOutline.archiveBox,
      ),
    };
  }
}

class _HistoryStatusMeta {
  const _HistoryStatusMeta({
    required this.label,
    required this.color,
    required this.icon,
  });

  final String label;
  final Color color;
  final IconData icon;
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

class _HistorySection {
  _HistorySection({
    required this.key,
    required this.title,
    required this.subtitle,
    required this.bills,
  });

  final String key;
  final String title;
  final String subtitle;
  final List<BillSummary> bills;

  double get totalAmount => bills.fold(0, (sum, bill) => sum + bill.grandTotal);
}

class _HistoryDateSection extends StatelessWidget {
  const _HistoryDateSection({
    required this.section,
    required this.onTapBill,
    required this.statusMetaBuilder,
  });

  final _HistorySection section;
  final ValueChanged<BillSummary> onTapBill;
  final _HistoryStatusMeta Function(String status) statusMetaBuilder;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: BillHistoryScreen._outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      section.title,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: BillHistoryScreen._brandDeepGreen,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      section.subtitle,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: const Color(0xFF6E776C),
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: BillHistoryScreen._brandGreen.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${section.bills.length} transaksi',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: BillHistoryScreen._brandDeepGreen,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      BillHistoryScreen._currency(section.totalAmount),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: const Color(0xFF6E776C),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ...section.bills.asMap().entries.map((entry) {
            final bill = entry.value;
            final meta = statusMetaBuilder(bill.status);

            return Padding(
              padding: EdgeInsets.only(
                bottom: entry.key == section.bills.length - 1 ? 0 : 12,
              ),
              child: Material(
                color: const Color(0xFFFFFCF1),
                borderRadius: BorderRadius.circular(22),
                child: InkWell(
                  borderRadius: BorderRadius.circular(22),
                  onTap: () => onTapBill(bill),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          height: 48,
                          width: 48,
                          decoration: BoxDecoration(
                            color: meta.color.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Icon(meta.icon, color: meta.color),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Text(
                                      bill.billNo,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall
                                          ?.copyWith(
                                            color: BillHistoryScreen
                                                ._brandDeepGreen,
                                            fontWeight: FontWeight.w800,
                                          ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    BillHistoryScreen._formatTime(
                                      bill.historyTimestamp,
                                    ),
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelMedium
                                        ?.copyWith(
                                          color: const Color(0xFF6E776C),
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                BillHistoryScreen._identity(bill),
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: const Color(0xFF6E776C),
                                      height: 1.4,
                                    ),
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  _Badge(label: meta.label, color: meta.color),
                                  _Badge(
                                    label: BillHistoryScreen._currency(
                                      bill.grandTotal,
                                    ),
                                    color: const Color(0xFF004B36),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}
