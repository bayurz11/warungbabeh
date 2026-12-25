import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heroicons_flutter/heroicons_flutter.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:restopos_mobile/app/storage/local_export_retention.dart';
import 'package:restopos_mobile/app/utils/table_display.dart';
import 'package:restopos_mobile/app/widgets/app_back_button.dart';
import 'package:restopos_mobile/app/widgets/app_toast.dart';
import 'package:restopos_mobile/app/widgets/responsive_content.dart';
import 'package:restopos_mobile/app/widgets/swipe_back_wrapper.dart';
import 'package:restopos_mobile/features/owner/data/owner_repository.dart';

class SalesSummaryScreen extends ConsumerStatefulWidget {
  const SalesSummaryScreen({super.key});

  @override
  ConsumerState<SalesSummaryScreen> createState() => _SalesSummaryScreenState();
}

class _SalesSummaryScreenState extends ConsumerState<SalesSummaryScreen> {
  static const _brandGreen = Color(0xFF0D6B3A);
  static const _brandDeepGreen = Color(0xFF004B36);
  static const _brandCream = Color(0xFFFFF6D8);
  static const _brandGold = Color(0xFFE3B51C);
  static const _brandSoft = Color(0xFFFFFCF1);
  static const _outline = Color(0xFFFFE8A3);
  static const _textMuted = Color(0xFF6E776C);

  late DateTime _dateFrom;
  late DateTime _dateTo;
  late Future<SalesSummaryReport> _future;
  bool _isExportingCsv = false;
  bool _isExportingExcel = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _dateTo = DateTime(now.year, now.month, now.day);
    _dateFrom = _dateTo.subtract(const Duration(days: 6));
    _future = _load();
  }

  Future<SalesSummaryReport> _load() {
    return ref
        .read(ownerRepositoryProvider)
        .fetchSalesSummary(
          dateFrom: _dateKey(_dateFrom),
          dateTo: _dateKey(_dateTo),
        );
  }

  Future<void> _refresh() async {
    setState(() {
      _future = _load();
    });
    await _future;
  }

  Future<void> _exportReport({required bool excel}) async {
    setState(() {
      if (excel) {
        _isExportingExcel = true;
      } else {
        _isExportingCsv = true;
      }
    });

    try {
      final repository = ref.read(ownerRepositoryProvider);
      final bytes = excel
          ? await repository.downloadSalesSummaryExcel(
              dateFrom: _dateKey(_dateFrom),
              dateTo: _dateKey(_dateTo),
            )
          : await repository.downloadSalesSummaryCsv(
              dateFrom: _dateKey(_dateFrom),
              dateTo: _dateKey(_dateTo),
            );

      final targetDirectory = await getApplicationSupportDirectory();
      final reportsDirectory = Directory(
        '${targetDirectory.path}${Platform.pathSeparator}reports',
      );

      if (!await reportsDirectory.exists()) {
        await reportsDirectory.create(recursive: true);
      }
      await purgeExpiredExports(reportsDirectory);

      final extension = excel ? 'xlsx' : 'csv';
      final file = File(
        '${reportsDirectory.path}${Platform.pathSeparator}laporan-penjualan-${_dateKey(_dateFrom)}-sd-${_dateKey(_dateTo)}.$extension',
      );

      await file.writeAsBytes(bytes, flush: true);

      if (!mounted) {
        return;
      }

      AppToast.success(
        context,
        excel
            ? 'File Excel laporan berhasil disiapkan.'
            : 'File CSV laporan berhasil disiapkan.',
      );
      await OpenFilex.open(file.path);
    } on DioException catch (error) {
      if (!mounted) {
        return;
      }

      AppToast.error(context, _extractError(error));
    } catch (_) {
      if (!mounted) {
        return;
      }

      AppToast.error(
        context,
        excel
            ? 'File Excel laporan belum dapat disimpan.'
            : 'File CSV laporan belum dapat disimpan.',
      );
    } finally {
      if (mounted) {
        setState(() {
          if (excel) {
            _isExportingExcel = false;
          } else {
            _isExportingCsv = false;
          }
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final horizontalPadding = ResponsiveContent.horizontalPagePadding(context);

    return SwipeBackWrapper(
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: const AppTopBackButton(fallbackRoute: '/settings'),
          title: const Text('Laporan Penjualan'),
        ),
        body: RefreshIndicator(
          onRefresh: _refresh,
          child: FutureBuilder<SalesSummaryReport>(
            future: _future,
            builder: (context, snapshot) {
              return ListView(
                padding: const EdgeInsets.fromLTRB(0, 8, 0, 24),
                children: [
                  ResponsiveContent(
                    horizontalPadding: horizontalPadding,
                    child: _HeaderCard(
                      dateFrom: _dateFrom,
                      dateTo: _dateTo,
                      onPickRange: _pickDateRange,
                      onExportCsv: _isExportingCsv
                          ? null
                          : () => _exportReport(excel: false),
                      onExportExcel: _isExportingExcel
                          ? null
                          : () => _exportReport(excel: true),
                      isExportingCsv: _isExportingCsv,
                      isExportingExcel: _isExportingExcel,
                    ),
                  ),
                  const SizedBox(height: 18),
                  ResponsiveContent(
                    horizontalPadding: horizontalPadding,
                    child: snapshot.connectionState == ConnectionState.waiting
                        ? const _LoadingSection()
                        : snapshot.hasError
                        ? _ErrorSection(
                            title: 'Laporan belum dapat dimuat.',
                            detail: snapshot.error.toString(),
                            onRetry: _refresh,
                          )
                        : snapshot.hasData
                        ? _SalesSummaryContent(report: snapshot.data!)
                        : const _ErrorSection(
                            title: 'Data laporan tidak tersedia.',
                            detail:
                                'Server belum mengirim data yang dapat ditampilkan.',
                          ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  String _extractError(DioException error) {
    final data = error.response?.data;

    if (data is Map<String, dynamic>) {
      final message = data['message'];

      if (message is String && message.trim().isNotEmpty) {
        return message;
      }
    }

    return 'Laporan belum dapat diproses.';
  }

  Future<void> _pickDateRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024),
      lastDate: DateTime.now(),
      initialDateRange: DateTimeRange(start: _dateFrom, end: _dateTo),
    );

    if (picked == null) {
      return;
    }

    setState(() {
      _dateFrom = DateTime(
        picked.start.year,
        picked.start.month,
        picked.start.day,
      );
      _dateTo = DateTime(picked.end.year, picked.end.month, picked.end.day);
      _future = _load();
    });
  }

  static String _dateKey(DateTime value) {
    final year = value.year.toString().padLeft(4, '0');
    final month = value.month.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }
}

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({
    required this.dateFrom,
    required this.dateTo,
    required this.onPickRange,
    required this.onExportCsv,
    required this.onExportExcel,
    required this.isExportingCsv,
    required this.isExportingExcel,
  });

  final DateTime dateFrom;
  final DateTime dateTo;
  final Future<void> Function() onPickRange;
  final VoidCallback? onExportCsv;
  final VoidCallback? onExportExcel;
  final bool isExportingCsv;
  final bool isExportingExcel;

  @override
  Widget build(BuildContext context) {
    final totalDays = dateTo.difference(dateFrom).inDays + 1;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            _SalesSummaryScreenState._brandGreen,
            _SalesSummaryScreenState._brandDeepGreen,
          ],
        ),
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Analisis Penjualan',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Pantau omzet, pola transaksi, menu terlaris, dan performa meja dalam satu tampilan yang lebih ringkas.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: _SalesSummaryScreenState._brandCream.withValues(
                alpha: 0.95,
              ),
              height: 1.45,
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _HeaderPill(
                icon: HeroiconsOutline.calendarDays,
                label: '${_formatDate(dateFrom)} - ${_formatDate(dateTo)}',
              ),
              _HeaderPill(
                icon: HeroiconsOutline.clock,
                label: '$totalDays hari',
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: onPickRange,
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: BorderSide(color: Colors.white.withValues(alpha: 0.28)),
              ),
              icon: const Icon(
                HeroiconsOutline.adjustmentsHorizontal,
                size: 18,
              ),
              label: const Text('Ubah Periode Laporan'),
            ),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final csvButton = FilledButton.tonalIcon(
                onPressed: onExportCsv,
                icon: isExportingCsv
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(HeroiconsOutline.documentArrowDown, size: 18),
                label: const Text('Unduh CSV'),
              );
              final excelButton = FilledButton.icon(
                onPressed: onExportExcel,
                icon: isExportingExcel
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(HeroiconsOutline.tableCells, size: 18),
                label: const Text('Unduh Excel'),
              );

              if (constraints.maxWidth < 480) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    csvButton,
                    const SizedBox(height: 10),
                    excelButton,
                  ],
                );
              }

              return Row(
                children: [
                  Expanded(child: csvButton),
                  const SizedBox(width: 10),
                  Expanded(child: excelButton),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _SalesSummaryContent extends StatelessWidget {
  const _SalesSummaryContent({required this.report});

  final SalesSummaryReport report;

  @override
  Widget build(BuildContext context) {
    final summary = report.summary;
    final trendInsight = _buildTrendInsight(report.dailyTrend);
    final periodDays = _resolvePeriodDays();
    final averagePerDay = periodDays > 0
        ? summary.netSales / periodDays
        : summary.netSales;
    final grossMarginRatio = summary.netSales > 0
        ? (summary.estimatedProfit / summary.netSales) * 100
        : 0.0;
    final refundRatio = summary.grossSales > 0
        ? (summary.refundTotal / summary.grossSales) * 100
        : 0.0;
    final purchaseRatio = summary.netSales > 0
        ? (summary.purchaseTotal / summary.netSales) * 100
        : 0.0;
    final bestDay = _bestDay(report.dailyTrend);
    final weakestDay = _weakestDay(report.dailyTrend);
    final topItem = report.topItems.isNotEmpty ? report.topItems.first : null;
    final topCategory = report.categorySales.isNotEmpty
        ? report.categorySales.first
        : null;
    final topTable = report.topTables.isNotEmpty
        ? report.topTables.first
        : null;
    final topHour = report.hourlyTrend.isNotEmpty
        ? report.hourlyTrend.first
        : null;
    final topCustomer = report.topCustomers.isNotEmpty
        ? report.topCustomers.first
        : null;
    final topPaymentMethod = report.paymentMethods.isNotEmpty
        ? report.paymentMethods.first
        : null;
    final growthDirection = report.comparison.netSales.direction;
    final executiveHeadline = switch (growthDirection) {
      'up' =>
        'Pendapatan bersih naik dibanding periode sebelumnya dan momentum penjualan masih positif.',
      'down' =>
        'Pendapatan bersih turun dibanding periode sebelumnya dan perlu tindak lanjut pada kanal penjualan utama.',
      _ =>
        'Performa penjualan relatif stabil, sehingga fokus bisa diarahkan ke efisiensi dan margin.',
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionCard(
          title: 'Ringkasan Eksekutif',
          subtitle:
              'Baca kondisi bisnis periode ini dalam satu tampilan ringkas sebelum masuk ke detail angka.',
          child: _ExecutiveBrief(
            periodLabel:
                '${_formatReadableDate(report.dateFrom)} - ${_formatReadableDate(report.dateTo)}',
            headline: executiveHeadline,
            billCountLabel: '${summary.paidBillsCount} bill selesai',
            averageBillLabel: _currency(summary.averageBill),
            notes: [
              _ExecutiveNote(
                title: 'Momentum harian',
                detail: bestDay == null
                    ? 'Belum ada transaksi pada periode ini.'
                    : 'Puncak performa terjadi pada ${_formatReadableDate(bestDay.date)} dengan penjualan ${_currency(bestDay.netTotal)}.',
                icon: HeroiconsOutline.calendarDays,
              ),
              _ExecutiveNote(
                title: 'Penggerak omzet',
                detail: topItem == null
                    ? 'Belum ada menu terjual yang bisa dianalisis.'
                    : '${topItem.menuName} menjadi kontributor menu tertinggi, didukung kategori ${topCategory?.categoryName ?? 'utama'}.',
                icon: HeroiconsOutline.fire,
              ),
              _ExecutiveNote(
                title: 'Hotspot operasional',
                detail: topHour == null && topTable == null
                    ? 'Belum ada pola jam ramai atau meja unggulan.'
                    : '${topHour == null ? 'Belum ada jam ramai terdeteksi' : 'Jam ramai berada di ${topHour.hourLabel}'}${topTable == null ? '' : ' dan ${tableDisplayName(name: topTable.tableName, code: topTable.tableCode)} menjadi titik transaksi tertinggi'}'
                          .trim(),
                icon: HeroiconsOutline.bolt,
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        if (report.branchComparison.branches.length > 1) ...[
          _SectionCard(
            title: 'Perbandingan Cabang',
            subtitle:
                'Bandingkan omzet dan jumlah transaksi seluruh cabang pada periode yang sama.',
            child: _BranchComparisonGrid(comparison: report.branchComparison),
          ),
          const SizedBox(height: 18),
        ],
        _SectionCard(
          title: 'Sorotan Owner',
          subtitle:
              'Baca kondisi bisnis periode ini lebih cepat tanpa menelusuri semua angka satu per satu.',
          child: _InsightGrid(
            items: [
              _InsightItem(
                title: 'Rata-rata Harian',
                value: _currency(averagePerDay),
                helper: 'Rata-rata pendapatan bersih per hari.',
                tone: const Color(0xFF0D6B3A),
                icon: HeroiconsOutline.calendarDays,
              ),
              _InsightItem(
                title: 'Margin Kotor',
                value: '${grossMarginRatio.toStringAsFixed(1)}%',
                helper: 'Estimasi laba kotor dibanding pendapatan bersih.',
                tone: grossMarginRatio >= 40
                    ? const Color(0xFF0D6B3A)
                    : const Color(0xFFB45309),
                icon: HeroiconsOutline.chartPie,
              ),
              _InsightItem(
                title: 'Refund Ratio',
                value: '${refundRatio.toStringAsFixed(1)}%',
                helper: 'Porsi refund dibanding penjualan kotor.',
                tone: refundRatio <= 3
                    ? const Color(0xFF0D6B3A)
                    : const Color(0xFFA94438),
                icon: HeroiconsOutline.arrowUturnLeft,
              ),
              _InsightItem(
                title: 'Belanja vs Penjualan',
                value: '${purchaseRatio.toStringAsFixed(1)}%',
                helper: 'Proporsi stok masuk terhadap penjualan bersih.',
                tone: const Color(0xFF8B5E34),
                icon: HeroiconsOutline.archiveBox,
              ),
              _InsightItem(
                title: 'Menu Penggerak',
                value: topItem?.menuName ?? 'Belum ada data',
                helper: topItem == null
                    ? 'Belum ada menu terjual pada periode ini.'
                    : '${topItem.totalQty} item | ${_currency(topItem.grossTotal)}',
                tone: const Color(0xFF004B36),
                icon: HeroiconsOutline.fire,
              ),
              _InsightItem(
                title: 'Metode Dominan',
                value: topPaymentMethod == null
                    ? 'Belum ada data'
                    : _formatPaymentMethod(topPaymentMethod.paymentMethod),
                helper: topPaymentMethod == null
                    ? 'Belum ada transaksi pembayaran.'
                    : '${topPaymentMethod.paymentsCount} pembayaran | ${_currency(topPaymentMethod.netTotal)}',
                tone: const Color(0xFF004B36),
                icon: HeroiconsOutline.creditCard,
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _SectionCard(
          title: 'Driver Operasional',
          subtitle:
              'Fokus pada titik operasional yang paling banyak mendorong omzet selama periode ini.',
          child: _InsightGrid(
            items: [
              _InsightItem(
                title: 'Kategori Terkuat',
                value: topCategory?.categoryName ?? 'Belum ada data',
                helper: topCategory == null
                    ? 'Belum ada kategori penjualan yang bisa dianalisis.'
                    : '${topCategory.totalQty} item | ${topCategory.billsCount} bill | ${_currency(topCategory.grossTotal)}',
                tone: const Color(0xFF004B36),
                icon: HeroiconsOutline.squares2x2,
              ),
              _InsightItem(
                title: 'Meja Paling Aktif',
                value: topTable == null
                    ? 'Belum ada data'
                    : (topTable.tableCode == null ||
                          topTable.tableCode!.isEmpty)
                    ? (topTable.tableName ?? 'Transaksi tanpa meja')
                    : topTable.tableCode!,
                helper: topTable == null
                    ? 'Belum ada transaksi meja pada periode ini.'
                    : '${topTable.billsCount} bill | ${_currency(topTable.grossTotal)}',
                tone: const Color(0xFF0D6B3A),
                icon: HeroiconsOutline.buildingStorefront,
              ),
              _InsightItem(
                title: 'Jam Tersibuk',
                value: topHour?.hourLabel ?? 'Belum ada data',
                helper: topHour == null
                    ? 'Belum ada pola jam transaksi yang terbentuk.'
                    : '${topHour.paidBillsCount} bill | ${_currency(topHour.grossTotal)}',
                tone: const Color(0xFFE3B51C),
                icon: HeroiconsOutline.clock,
              ),
              _InsightItem(
                title: 'Pelanggan Utama',
                value: topCustomer?.customerName ?? 'Belum ada data',
                helper: topCustomer == null
                    ? 'Belum ada pelanggan bernama yang dominan.'
                    : '${topCustomer.billsCount} bill | rata-rata ${_currency(topCustomer.averageBill)}',
                tone: const Color(0xFF8B5E34),
                icon: HeroiconsOutline.userGroup,
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _SectionCard(
          title: 'Perbandingan Periode',
          subtitle:
              'Bandingkan hasil periode ini dengan periode sebelumnya yang memiliki panjang hari yang sama.',
          child: _ComparisonGrid(
            periodLabel:
                '${_formatReadableDate(report.comparison.previousPeriod.dateFrom)} - ${_formatReadableDate(report.comparison.previousPeriod.dateTo)}',
            items: [
              _ComparisonItem(
                title: 'Pendapatan Bersih',
                currentValue: _currency(report.comparison.netSales.current),
                previousValue: _currency(report.comparison.netSales.previous),
                deltaLabel: _formatDeltaCurrency(report.comparison.netSales),
                direction: report.comparison.netSales.direction,
              ),
              _ComparisonItem(
                title: 'Jumlah Bill',
                currentValue:
                    '${report.comparison.paidBillsCount.current.toInt()} bill',
                previousValue:
                    '${report.comparison.paidBillsCount.previous.toInt()} bill',
                deltaLabel: _formatDeltaCount(
                  report.comparison.paidBillsCount,
                  suffix: 'bill',
                ),
                direction: report.comparison.paidBillsCount.direction,
              ),
              _ComparisonItem(
                title: 'Rata-rata Bill',
                currentValue: _currency(report.comparison.averageBill.current),
                previousValue: _currency(
                  report.comparison.averageBill.previous,
                ),
                deltaLabel: _formatDeltaCurrency(report.comparison.averageBill),
                direction: report.comparison.averageBill.direction,
              ),
              _ComparisonItem(
                title: 'Estimasi Laba Kotor',
                currentValue: _currency(
                  report.comparison.estimatedProfit.current,
                ),
                previousValue: _currency(
                  report.comparison.estimatedProfit.previous,
                ),
                deltaLabel: _formatDeltaCurrency(
                  report.comparison.estimatedProfit,
                ),
                direction: report.comparison.estimatedProfit.direction,
              ),
              _ComparisonItem(
                title: 'Refund',
                currentValue: _currency(report.comparison.refundTotal.current),
                previousValue: _currency(
                  report.comparison.refundTotal.previous,
                ),
                deltaLabel: _formatDeltaCurrency(report.comparison.refundTotal),
                direction: report.comparison.refundTotal.direction,
                inverseTone: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _SectionCard(
          title: 'Ringkasan Keuangan',
          subtitle:
              'Fokus pada struktur omzet, belanja stok, modal jual, dan laba kotor tanpa mengulang insight yang sama.',
          child: Column(
            children: [
              _MetricsGrid(
                items: [
                  _MetricItem(
                    title: 'Penjualan Kotor',
                    value: _currency(summary.grossSales),
                    helper: 'Sebelum potongan dan refund',
                    icon: HeroiconsOutline.chartBar,
                    accent: const Color(0xFF004B36),
                  ),
                  _MetricItem(
                    title: 'Belanja Stok',
                    value: _currency(summary.purchaseTotal),
                    helper: 'Akumulasi stok masuk pada periode ini',
                    icon: HeroiconsOutline.archiveBox,
                    accent: const Color(0xFFE3B51C),
                  ),
                  _MetricItem(
                    title: 'HPP Estimasi',
                    value: _currency(summary.estimatedCogs),
                    helper: 'Modal barang yang terjual',
                    icon: HeroiconsOutline.scale,
                    accent: const Color(0xFF8B5E34),
                  ),
                  _MetricItem(
                    title: 'Estimasi Laba Kotor',
                    value: _currency(summary.estimatedProfit),
                    helper: 'Pendapatan bersih dikurangi modal jual',
                    icon: HeroiconsOutline.sparkles,
                    accent: const Color(0xFF0D6B3A),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _FinanceFootnotes(
                value: _currency(summary.grossSales),
                averageBill: _currency(summary.averageBill),
                refund: _currency(summary.refundTotal),
                paidBillsCount: summary.paidBillsCount,
                refundedBillsCount: summary.refundedBillsCount,
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _SectionCard(
          title: 'Tren Harian',
          subtitle: trendInsight,
          child: Column(
            children: [
              _TrendHighlights(
                averagePerDay: averagePerDay,
                bestDay: bestDay,
                weakestDay: weakestDay,
              ),
              const SizedBox(height: 14),
              _TrendSection(points: report.dailyTrend),
            ],
          ),
        ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 960;
            final topItems = _SectionCard(
              title: 'Menu Terlaris',
              subtitle:
                  'Pantau menu yang paling mendorong kuantitas dan omzet selama periode ini.',
              child: _RankedListSection<SalesTopItem>(
                items: report.topItems.take(6).toList(),
                titleBuilder: (item) => item.menuName,
                subtitleBuilder: (item) {
                  final share = summary.grossSales > 0
                      ? (item.grossTotal / summary.grossSales) * 100
                      : 0.0;
                  return '${item.totalQty} item terjual | ${share.toStringAsFixed(1)}% kontribusi omzet';
                },
                trailingBuilder: (item) => _currency(item.grossTotal),
                emptyMessage: 'Belum ada data menu terjual.',
              ),
            );
            final categorySales = _SectionCard(
              title: 'Kategori Penjualan',
              subtitle:
                  'Lihat kategori menu yang paling besar menyumbang omzet dan volume.',
              child: _RankedListSection<SalesCategorySale>(
                items: report.categorySales.take(6).toList(),
                titleBuilder: (item) => item.categoryName,
                subtitleBuilder: (item) {
                  final share = summary.grossSales > 0
                      ? (item.grossTotal / summary.grossSales) * 100
                      : 0.0;
                  return '${item.totalQty} item | ${item.billsCount} bill | ${share.toStringAsFixed(1)}% kontribusi';
                },
                trailingBuilder: (item) => _currency(item.grossTotal),
                emptyMessage: 'Belum ada data kategori penjualan.',
              ),
            );

            if (!isWide) {
              return Column(
                children: [topItems, const SizedBox(height: 18), categorySales],
              );
            }

            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: topItems),
                const SizedBox(width: 18),
                Expanded(child: categorySales),
              ],
            );
          },
        ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 960;
            final paymentMethods = _SectionCard(
              title: 'Metode Pembayaran',
              subtitle:
                  'Lihat kanal pembayaran yang paling dominan dipakai pelanggan.',
              child: _RankedListSection<SalesPaymentMethod>(
                items: report.paymentMethods,
                titleBuilder: (item) =>
                    _formatPaymentMethod(item.paymentMethod),
                subtitleBuilder: (item) {
                  final share = summary.netSales > 0
                      ? (item.netTotal / summary.netSales) * 100
                      : 0.0;
                  return '${item.paymentsCount} pembayaran | ${share.toStringAsFixed(1)}% kontribusi';
                },
                trailingBuilder: (item) => _currency(item.netTotal),
                emptyMessage: 'Belum ada data metode pembayaran.',
              ),
            );
            final billTypes = _SectionCard(
              title: 'Tipe Pesanan',
              subtitle:
                  'Bandingkan kanal layanan yang paling besar menyumbang transaksi.',
              child: _RankedListSection<SalesBillType>(
                items: report.billTypes,
                titleBuilder: (item) => _formatBillType(item.billType),
                subtitleBuilder: (item) {
                  final share = summary.grossSales > 0
                      ? (item.grossTotal / summary.grossSales) * 100
                      : 0.0;
                  return '${item.billsCount} bill | ${share.toStringAsFixed(1)}% kontribusi';
                },
                trailingBuilder: (item) => _currency(item.grossTotal),
                emptyMessage: 'Belum ada data tipe pesanan.',
              ),
            );
            final topTables = _SectionCard(
              title: 'Performa Meja',
              subtitle:
                  'Lihat meja yang paling sering berputar dan paling tinggi omzetnya.',
              child: _RankedListSection<SalesTopTable>(
                items: report.topTables,
                titleBuilder: (item) {
                  if ((item.tableCode == null || item.tableCode!.isEmpty) &&
                      (item.tableName == null || item.tableName!.isEmpty)) {
                    return 'Transaksi tanpa meja';
                  }

                  return tableDisplayName(
                    name: item.tableName,
                    code: item.tableCode,
                  );
                },
                subtitleBuilder: (item) => '${item.billsCount} bill',
                trailingBuilder: (item) => _currency(item.grossTotal),
                emptyMessage: 'Belum ada data performa meja.',
              ),
            );
            final hourlyTrend = _SectionCard(
              title: 'Jam Ramai',
              subtitle:
                  'Kenali jam operasional paling kuat agar penjadwalan tim dan stok lebih tepat.',
              child: _RankedListSection<SalesHourlyPoint>(
                items: report.hourlyTrend,
                titleBuilder: (item) => item.hourLabel,
                subtitleBuilder: (item) {
                  final share = summary.grossSales > 0
                      ? (item.grossTotal / summary.grossSales) * 100
                      : 0.0;
                  return '${item.paidBillsCount} bill | ${share.toStringAsFixed(1)}% kontribusi';
                },
                trailingBuilder: (item) => _currency(item.grossTotal),
                emptyMessage: 'Belum ada pola jam transaksi pada periode ini.',
              ),
            );
            final topCustomers = _SectionCard(
              title: 'Pelanggan Utama',
              subtitle:
                  'Lihat pelanggan atau transaksi bernama yang paling besar menyumbang omzet.',
              child: _RankedListSection<SalesTopCustomer>(
                items: report.topCustomers,
                titleBuilder: (item) => item.customerName,
                subtitleBuilder: (item) {
                  return '${item.billsCount} bill | rata-rata ${_currency(item.averageBill)}';
                },
                trailingBuilder: (item) => _currency(item.grossTotal),
                emptyMessage:
                    'Belum ada data pelanggan utama pada periode ini.',
              ),
            );

            if (!isWide) {
              return Column(
                children: [
                  paymentMethods,
                  const SizedBox(height: 18),
                  billTypes,
                  const SizedBox(height: 18),
                  topTables,
                  const SizedBox(height: 18),
                  hourlyTrend,
                  const SizedBox(height: 18),
                  topCustomers,
                ],
              );
            }

            return Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: paymentMethods),
                    const SizedBox(width: 18),
                    Expanded(child: billTypes),
                    const SizedBox(width: 18),
                    Expanded(child: topTables),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: hourlyTrend),
                    const SizedBox(width: 18),
                    Expanded(child: topCustomers),
                  ],
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  String _buildTrendInsight(List<SalesTrendPoint> points) {
    if (points.isEmpty) {
      return 'Belum ada transaksi pada periode yang dipilih.';
    }

    final bestDay = points.reduce(
      (current, next) => next.netTotal > current.netTotal ? next : current,
    );

    return 'Hari terbaik ${_formatReadableDate(bestDay.date)} dengan penjualan ${_currency(bestDay.netTotal)}.';
  }

  int _resolvePeriodDays() {
    final start = DateTime.tryParse(report.dateFrom);
    final end = DateTime.tryParse(report.dateTo);
    if (start == null || end == null) {
      return report.dailyTrend.isEmpty ? 1 : report.dailyTrend.length;
    }

    return end.difference(start).inDays + 1;
  }

  SalesTrendPoint? _bestDay(List<SalesTrendPoint> points) {
    if (points.isEmpty) {
      return null;
    }

    return points.reduce(
      (current, next) => next.netTotal > current.netTotal ? next : current,
    );
  }

  SalesTrendPoint? _weakestDay(List<SalesTrendPoint> points) {
    if (points.isEmpty) {
      return null;
    }

    return points.reduce(
      (current, next) => next.netTotal < current.netTotal ? next : current,
    );
  }

  String _formatDeltaCurrency(SalesComparisonMetric metric) {
    final prefix = metric.delta >= 0 ? '+' : '-';
    return '$prefix${_currency(metric.delta.abs())} | ${metric.deltaPercent.abs().toStringAsFixed(1)}%';
  }

  String _formatDeltaCount(
    SalesComparisonMetric metric, {
    required String suffix,
  }) {
    final prefix = metric.delta >= 0 ? '+' : '-';
    return '$prefix${metric.delta.abs().toStringAsFixed(0)} $suffix | ${metric.deltaPercent.abs().toStringAsFixed(1)}%';
  }
}

class _BranchComparisonGrid extends StatelessWidget {
  const _BranchComparisonGrid({required this.comparison});

  final OrganizationBranchComparison comparison;

  @override
  Widget build(BuildContext context) {
    final maxSales = comparison.branches.fold<double>(
      0,
      (current, branch) =>
          branch.netSales > current ? branch.netSales : current,
    );

    return Column(
      children: [
        for (var index = 0; index < comparison.branches.length; index++) ...[
          _BranchComparisonRow(
            branch: comparison.branches[index],
            ratio: maxSales <= 0
                ? 0
                : comparison.branches[index].netSales / maxSales,
            isLeader: index == 0 && maxSales > 0,
          ),
          if (index < comparison.branches.length - 1)
            const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _BranchComparisonRow extends StatelessWidget {
  const _BranchComparisonRow({
    required this.branch,
    required this.ratio,
    required this.isLeader,
  });

  final BranchSalesMetric branch;
  final double ratio;
  final bool isLeader;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF6FAF7),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  branch.name,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              if (isLeader)
                const Text(
                  'Tertinggi',
                  style: TextStyle(
                    color: Color(0xFF0D6B3A),
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: ratio.clamp(0, 1),
              minHeight: 7,
              color: const Color(0xFF0D6B3A),
              backgroundColor: const Color(0xFFDCEAE2),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${_currency(branch.netSales)} | ${branch.paidBillsCount} bill | Rata-rata ${_currency(branch.averageBill)}',
            style: const TextStyle(color: Color(0xFF6E776F)),
          ),
        ],
      ),
    );
  }
}

class _InsightGrid extends StatelessWidget {
  const _InsightGrid({required this.items});

  final List<_InsightItem> items;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final crossAxisCount = width >= 1120
            ? 3
            : width >= 720
            ? 2
            : 1;
        // The populated helper text needs more room than the empty-state cards.
        final mainAxisExtent = 164.0;

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: items.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            mainAxisExtent: mainAxisExtent,
          ),
          itemBuilder: (context, index) => _InsightCard(item: items[index]),
        );
      },
    );
  }
}

class _InsightItem {
  const _InsightItem({
    required this.title,
    required this.value,
    required this.helper,
    required this.tone,
    required this.icon,
  });

  final String title;
  final String value;
  final String helper;
  final Color tone;
  final IconData icon;
}

class _InsightCard extends StatelessWidget {
  const _InsightCard({required this.item});

  final _InsightItem item;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: item.tone.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: item.tone.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(item.icon, color: item.tone, size: 20),
          ),
          const Spacer(),
          Text(
            item.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: _SalesSummaryScreenState._brandDeepGreen,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            item.value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: _SalesSummaryScreenState._brandDeepGreen,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            item.helper,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: _SalesSummaryScreenState._textMuted,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

class _ExecutiveBrief extends StatelessWidget {
  const _ExecutiveBrief({
    required this.periodLabel,
    required this.headline,
    required this.billCountLabel,
    required this.averageBillLabel,
    required this.notes,
  });

  final String periodLabel;
  final String headline;
  final String billCountLabel;
  final String averageBillLabel;
  final List<_ExecutiveNote> notes;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _ExecutivePill(
              icon: HeroiconsOutline.calendarDays,
              label: periodLabel,
            ),
            _ExecutivePill(
              icon: HeroiconsOutline.receiptPercent,
              label: billCountLabel,
            ),
            _ExecutivePill(
              icon: HeroiconsOutline.banknotes,
              label: 'Rata-rata $averageBillLabel',
            ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _SalesSummaryScreenState._brandSoft,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            headline,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: _SalesSummaryScreenState._brandDeepGreen,
              fontWeight: FontWeight.w700,
              height: 1.45,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Column(
          children: [
            for (var index = 0; index < notes.length; index++) ...[
              _ExecutiveNoteTile(note: notes[index]),
              if (index != notes.length - 1) const SizedBox(height: 10),
            ],
          ],
        ),
      ],
    );
  }
}

class _ExecutiveNote {
  const _ExecutiveNote({
    required this.title,
    required this.detail,
    required this.icon,
  });

  final String title;
  final String detail;
  final IconData icon;
}

class _ExecutivePill extends StatelessWidget {
  const _ExecutivePill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: _SalesSummaryScreenState._brandSoft,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: _SalesSummaryScreenState._outline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: _SalesSummaryScreenState._brandGreen),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: _SalesSummaryScreenState._brandDeepGreen,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ExecutiveNoteTile extends StatelessWidget {
  const _ExecutiveNoteTile({required this.note});

  final _ExecutiveNote note;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _SalesSummaryScreenState._outline),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: _SalesSummaryScreenState._brandGreen.withValues(
                alpha: 0.08,
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              note.icon,
              color: _SalesSummaryScreenState._brandGreen,
              size: 18,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  note.title,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: _SalesSummaryScreenState._brandDeepGreen,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  note.detail,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: _SalesSummaryScreenState._textMuted,
                    height: 1.45,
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

class _TrendHighlights extends StatelessWidget {
  const _TrendHighlights({
    required this.averagePerDay,
    required this.bestDay,
    required this.weakestDay,
  });

  final double averagePerDay;
  final SalesTrendPoint? bestDay;
  final SalesTrendPoint? weakestDay;

  @override
  Widget build(BuildContext context) {
    final cards = [
      _MiniTrendCard(
        title: 'Rata-rata per Hari',
        value: _currency(averagePerDay),
        helper: 'Patokan performa harian',
        tone: const Color(0xFF0D6B3A),
      ),
      _MiniTrendCard(
        title: 'Hari Tertinggi',
        value: bestDay == null ? '-' : _formatReadableDate(bestDay!.date),
        helper: bestDay == null
            ? 'Belum ada data'
            : _currency(bestDay!.netTotal),
        tone: const Color(0xFF004B36),
      ),
      _MiniTrendCard(
        title: 'Hari Terendah',
        value: weakestDay == null ? '-' : _formatReadableDate(weakestDay!.date),
        helper: weakestDay == null
            ? 'Belum ada data'
            : _currency(weakestDay!.netTotal),
        tone: const Color(0xFFB45309),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final crossAxisCount = width >= 860 ? 3 : 1;

        if (crossAxisCount == 1) {
          return Column(
            children: [
              for (var index = 0; index < cards.length; index++) ...[
                cards[index],
                if (index != cards.length - 1) const SizedBox(height: 10),
              ],
            ],
          );
        }

        return Row(
          children: [
            for (var index = 0; index < cards.length; index++) ...[
              Expanded(child: cards[index]),
              if (index != cards.length - 1) const SizedBox(width: 10),
            ],
          ],
        );
      },
    );
  }
}

class _FinanceFootnotes extends StatelessWidget {
  const _FinanceFootnotes({
    required this.value,
    required this.averageBill,
    required this.refund,
    required this.paidBillsCount,
    required this.refundedBillsCount,
  });

  final String value;
  final String averageBill;
  final String refund;
  final int paidBillsCount;
  final int refundedBillsCount;

  @override
  Widget build(BuildContext context) {
    final items = [
      ('Transaksi Selesai', '$paidBillsCount bill'),
      ('Rata-rata Bill', averageBill),
      ('Refund', '$refund | $refundedBillsCount bill'),
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _SalesSummaryScreenState._brandSoft,
        borderRadius: BorderRadius.circular(20),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 720;
          if (!isWide) {
            return Column(
              children: [
                for (var index = 0; index < items.length; index++) ...[
                  _FinanceFootnoteRow(
                    label: items[index].$1,
                    value: items[index].$2,
                  ),
                  if (index != items.length - 1) const Divider(height: 18),
                ],
              ],
            );
          }

          return Row(
            children: [
              for (var index = 0; index < items.length; index++) ...[
                Expanded(
                  child: _FinanceFootnoteRow(
                    label: items[index].$1,
                    value: items[index].$2,
                    centered: true,
                  ),
                ),
                if (index != items.length - 1)
                  Container(
                    width: 1,
                    height: 42,
                    color: _SalesSummaryScreenState._outline,
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _FinanceFootnoteRow extends StatelessWidget {
  const _FinanceFootnoteRow({
    required this.label,
    required this.value,
    this.centered = false,
  });

  final String label;
  final String value;
  final bool centered;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: centered
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: _SalesSummaryScreenState._textMuted,
          ),
          textAlign: centered ? TextAlign.center : TextAlign.start,
        ),
        const SizedBox(height: 6),
        Text(
          value,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            color: _SalesSummaryScreenState._brandDeepGreen,
            fontWeight: FontWeight.w800,
          ),
          textAlign: centered ? TextAlign.center : TextAlign.start,
        ),
      ],
    );
  }
}

class _ComparisonGrid extends StatelessWidget {
  const _ComparisonGrid({required this.periodLabel, required this.items});

  final String periodLabel;
  final List<_ComparisonItem> items;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Pembanding: $periodLabel',
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            color: _SalesSummaryScreenState._textMuted,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final crossAxisCount = width >= 1120
                ? 3
                : width >= 760
                ? 2
                : 1;
            final mainAxisExtent = 164.0;

            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: items.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: crossAxisCount,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                mainAxisExtent: mainAxisExtent,
              ),
              itemBuilder: (context, index) =>
                  _ComparisonCard(item: items[index]),
            );
          },
        ),
      ],
    );
  }
}

class _ComparisonItem {
  const _ComparisonItem({
    required this.title,
    required this.currentValue,
    required this.previousValue,
    required this.deltaLabel,
    required this.direction,
    this.inverseTone = false,
  });

  final String title;
  final String currentValue;
  final String previousValue;
  final String deltaLabel;
  final String direction;
  final bool inverseTone;
}

class _ComparisonCard extends StatelessWidget {
  const _ComparisonCard({required this.item});

  final _ComparisonItem item;

  @override
  Widget build(BuildContext context) {
    final tone = _resolveTone();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            item.title,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: _SalesSummaryScreenState._brandDeepGreen,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            item.currentValue,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: _SalesSummaryScreenState._brandDeepGreen,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Sebelumnya ${item.previousValue}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: _SalesSummaryScreenState._textMuted,
            ),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: tone.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              item.deltaLabel,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: tone,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _resolveTone() {
    return switch (item.direction) {
      'up' =>
        item.inverseTone ? const Color(0xFFA94438) : const Color(0xFF0D6B3A),
      'down' =>
        item.inverseTone ? const Color(0xFF0D6B3A) : const Color(0xFFA94438),
      _ => const Color(0xFF6E776C),
    };
  }
}

class _MiniTrendCard extends StatelessWidget {
  const _MiniTrendCard({
    required this.title,
    required this.value,
    required this.helper,
    required this.tone,
  });

  final String title;
  final String value;
  final String helper;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: _SalesSummaryScreenState._textMuted,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: _SalesSummaryScreenState._brandDeepGreen,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            helper,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: _SalesSummaryScreenState._textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricsGrid extends StatelessWidget {
  const _MetricsGrid({required this.items});

  final List<_MetricItem> items;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final crossAxisCount = width >= 980
            ? 4
            : width >= 680
            ? 2
            : width >= 480
            ? 2
            : 1;
        final mainAxisExtent = width >= 480 ? 168.0 : 164.0;

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: items.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            mainAxisExtent: mainAxisExtent,
          ),
          itemBuilder: (context, index) => _MetricCard(item: items[index]),
        );
      },
    );
  }
}

class _MetricItem {
  const _MetricItem({
    required this.title,
    required this.value,
    required this.helper,
    required this.icon,
    required this.accent,
  });

  final String title;
  final String value;
  final String helper;
  final IconData icon;
  final Color accent;
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.item});

  final _MetricItem item;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _SalesSummaryScreenState._outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: item.accent.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(item.icon, color: item.accent, size: 20),
          ),
          const Spacer(),
          Text(
            item.title,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: _SalesSummaryScreenState._textMuted,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            item.value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: _SalesSummaryScreenState._brandDeepGreen,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            item.helper,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: _SalesSummaryScreenState._textMuted,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

class _TrendSection extends StatelessWidget {
  const _TrendSection({required this.points});

  final List<SalesTrendPoint> points;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) {
      return const _EmptyState(
        message: 'Belum ada transaksi pada periode ini.',
      );
    }

    final maxValue = points
        .map((point) => point.netTotal)
        .fold<double>(0, (max, value) => value > max ? value : max);

    return Column(
      children: points.map((point) {
        final factor = maxValue <= 0 ? 0.0 : (point.netTotal / maxValue);

        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _SalesSummaryScreenState._brandSoft,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _formatReadableDate(point.date),
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: _SalesSummaryScreenState._brandDeepGreen,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      _currency(point.netTotal),
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: _SalesSummaryScreenState._brandGreen,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: factor.clamp(0.0, 1.0),
                    minHeight: 10,
                    backgroundColor: const Color(0xFFE8F2ED),
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      _SalesSummaryScreenState._brandGreen,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _InfoBadge(
                      icon: HeroiconsOutline.receiptPercent,
                      label: '${point.paidBillsCount} bill',
                    ),
                    if (point.grossTotal > 0)
                      _InfoBadge(
                        icon: HeroiconsOutline.chartBar,
                        label: 'Kotor ${_currency(point.grossTotal)}',
                      ),
                    if (point.refundTotal > 0)
                      _InfoBadge(
                        icon: HeroiconsOutline.arrowUturnLeft,
                        label: 'Refund ${_currency(point.refundTotal)}',
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _InfoBadge extends StatelessWidget {
  const _InfoBadge({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: _SalesSummaryScreenState._outline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: _SalesSummaryScreenState._brandDeepGreen),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: _SalesSummaryScreenState._brandDeepGreen,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _RankedListSection<T> extends StatelessWidget {
  const _RankedListSection({
    required this.items,
    required this.titleBuilder,
    required this.subtitleBuilder,
    required this.trailingBuilder,
    required this.emptyMessage,
  });

  final List<T> items;
  final String Function(T item) titleBuilder;
  final String Function(T item) subtitleBuilder;
  final String Function(T item) trailingBuilder;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return _EmptyState(message: emptyMessage);
    }

    return Column(
      children: List.generate(items.length, (index) {
        final item = items[index];

        return Padding(
          padding: EdgeInsets.only(bottom: index == items.length - 1 ? 0 : 12),
          child: _RankedListTile(
            index: index + 1,
            title: titleBuilder(item),
            subtitle: subtitleBuilder(item),
            trailing: trailingBuilder(item),
          ),
        );
      }),
    );
  }
}

class _RankedListTile extends StatelessWidget {
  const _RankedListTile({
    required this.index,
    required this.title,
    required this.subtitle,
    required this.trailing,
  });

  final int index;
  final String title;
  final String subtitle;
  final String trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _SalesSummaryScreenState._brandSoft,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: index <= 3
                  ? _SalesSummaryScreenState._brandGold.withValues(alpha: 0.18)
                  : _SalesSummaryScreenState._brandGreen.withValues(
                      alpha: 0.10,
                    ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: Text(
                '$index',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: _SalesSummaryScreenState._brandDeepGreen,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: _SalesSummaryScreenState._brandDeepGreen,
                    fontWeight: FontWeight.w800,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: _SalesSummaryScreenState._textMuted,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            trailing,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: _SalesSummaryScreenState._brandGreen,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _SalesSummaryScreenState._outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: _SalesSummaryScreenState._brandDeepGreen,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: _SalesSummaryScreenState._textMuted,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _HeaderPill extends StatelessWidget {
  const _HeaderPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 16),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LoadingSection extends StatelessWidget {
  const _LoadingSection();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: CircularProgressIndicator(),
      ),
    );
  }
}

class _ErrorSection extends StatelessWidget {
  const _ErrorSection({
    required this.title,
    required this.detail,
    this.onRetry,
  });

  final String title;
  final String detail;
  final Future<void> Function()? onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _SalesSummaryScreenState._outline),
      ),
      child: Column(
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(
            detail,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 12),
            FilledButton(onPressed: onRetry, child: const Text('Coba lagi')),
          ],
        ],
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
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _SalesSummaryScreenState._brandSoft,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          color: _SalesSummaryScreenState._textMuted,
        ),
      ),
    );
  }
}

String _currency(double value) {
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

String _formatDate(DateTime value) {
  const months = [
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

  return '${value.day.toString().padLeft(2, '0')} ${months[value.month - 1]} ${value.year}';
}

String _formatReadableDate(String raw) {
  final parsed = DateTime.tryParse(raw);
  if (parsed == null) {
    return raw;
  }

  return _formatDate(parsed);
}

String _formatPaymentMethod(String raw) {
  final normalized = raw.trim().toUpperCase();

  switch (normalized) {
    case 'CASH':
      return 'Tunai';
    case 'DEBIT':
      return 'Kartu Debit';
    case 'CREDIT_CARD':
      return 'Kartu Kredit';
    case 'QRIS':
      return 'QRIS';
    case 'TRANSFER':
      return 'Transfer';
    case 'E_WALLET':
      return 'E-Wallet';
    default:
      return raw;
  }
}

String _formatBillType(String raw) {
  final normalized = raw.trim().toUpperCase();

  switch (normalized) {
    case 'DINE_IN':
      return 'Makan di Tempat';
    case 'TAKE_AWAY':
      return 'Take Away';
    case 'CATERING':
      return 'Katering/Event';
    case 'DELIVERY':
      return 'Delivery';
    case 'RESERVATION':
      return 'Reservasi';
    default:
      return raw;
  }
}
