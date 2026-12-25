import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:heroicons_flutter/heroicons_flutter.dart';
import 'package:restopos_mobile/app/session/access_profile.dart';
import 'package:restopos_mobile/app/session/session_controller.dart';
import 'package:restopos_mobile/app/utils/table_display.dart';
import 'package:restopos_mobile/app/widgets/app_back_button.dart';
import 'package:restopos_mobile/app/widgets/responsive_content.dart';
import 'package:restopos_mobile/app/widgets/app_toast.dart';
import 'package:restopos_mobile/app/widgets/swipe_back_wrapper.dart';
import 'package:restopos_mobile/features/bills/data/bills_repository.dart';
import 'package:restopos_mobile/features/tables/data/tables_repository.dart';

class TablesScreen extends ConsumerStatefulWidget {
  const TablesScreen({super.key});

  @override
  ConsumerState<TablesScreen> createState() => _TablesScreenState();
}

class _TablesScreenState extends ConsumerState<TablesScreen> {
  bool _isProcessing = false;
  Timer? _cleaningRefreshTimer;
  final _searchController = TextEditingController();
  String _selectedStatus = 'SEMUA';

  static const _brandGreen = Color(0xFF0D6B3A);
  static const _brandDeepGreen = Color(0xFF004B36);
  static const _brandCream = Color(0xFFFFF6D8);
  static const _outline = Color(0xFFFFE8A3);
  static const _textMuted = Color(0xFF6E776C);

  @override
  void dispose() {
    _cleaningRefreshTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _scheduleCleaningRefresh(List<TableSummary> tables) {
    _cleaningRefreshTimer?.cancel();

    final now = DateTime.now();
    final refreshTimes = tables
        .where((table) => table.status == 'CLEANING')
        .map((table) => table.cleaningStartedAt ?? table.updatedAt)
        .whereType<DateTime>()
        .map((startedAt) => startedAt.add(const Duration(minutes: 10)))
        .where((readyAt) => readyAt.isAfter(now))
        .toList();

    if (refreshTimes.isEmpty) {
      return;
    }

    refreshTimes.sort();
    final delay =
        refreshTimes.first.difference(now) + const Duration(seconds: 1);

    _cleaningRefreshTimer = Timer(delay, () {
      if (mounted) {
        _refreshOperationalData();
      }
    });
  }

  Future<void> _refreshOperationalData() async {
    ref.invalidate(tablesListProvider);
    ref.invalidate(activeBillsProvider);
    ref.invalidate(recentBillsProvider);

    await Future.wait([
      ref.refresh(tablesListProvider.future),
      ref.refresh(activeBillsProvider.future),
      ref.refresh(recentBillsProvider.future),
    ]);
  }

  Future<void> _openBillDetail(int billId) async {
    await context.push<bool>('/bills/$billId');

    if (!mounted) {
      return;
    }

    await _refreshOperationalData();
  }

  Future<void> _openAddOrder(int billId) async {
    final result = await context.push<bool>('/bills/$billId/add-order');

    if (!mounted) {
      return;
    }

    if (result == true) {
      await _refreshOperationalData();
    }
  }

  Future<void> _openPayment(int billId) async {
    final result = await context.push<bool>('/bills/$billId/payments');

    if (!mounted) {
      return;
    }

    if (result == true) {
      await _refreshOperationalData();
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionControllerProvider).session;
    final accessProfile = AppAccessProfile.fromSession(session);
    final tablesState = ref.watch(tablesListProvider);
    final theme = Theme.of(context);
    final horizontalPadding = ResponsiveContent.horizontalPagePadding(context);

    return SwipeBackWrapper(
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: const AppTopBackButton(),
          title: const Text('Status Meja'),
        ),
        body: RefreshIndicator(
          onRefresh: _refreshOperationalData,
          child: tablesState.when(
            data: (tables) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) {
                  _scheduleCleaningRefresh(tables);
                }
              });

              final summary = _TableSummaryStats.fromTables(tables);
              final statuses = <String>[
                'SEMUA',
                ...{...tables.map((table) => table.status)},
              ];
              final filteredTables = tables.where((table) {
                final term = _searchController.text.trim().toLowerCase();
                final matchesStatus =
                    _selectedStatus == 'SEMUA' ||
                    table.status == _selectedStatus;

                if (!matchesStatus) {
                  return false;
                }

                if (term.isEmpty) {
                  return true;
                }

                return table.name.toLowerCase().contains(term) ||
                    table.code.toLowerCase().contains(term) ||
                    (table.area?.toLowerCase().contains(term) ?? false);
              }).toList();

              return ListView(
                padding: const EdgeInsets.fromLTRB(0, 8, 0, 24),
                children: [
                  ResponsiveContent(
                    horizontalPadding: horizontalPadding,
                    child: Container(
                      width: double.infinity,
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
                        boxShadow: [
                          BoxShadow(
                            color: _brandDeepGreen.withValues(alpha: 0.14),
                            blurRadius: 24,
                            offset: const Offset(0, 12),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Pantau status meja secara langsung',
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Buka tagihan baru untuk meja tersedia, akses tagihan aktif, dan cek kapasitas area makan dari satu layar.',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: _brandCream.withValues(alpha: 0.95),
                              height: 1.45,
                            ),
                          ),
                          const SizedBox(height: 18),
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final isWide = constraints.maxWidth >= 760;
                              final statChildren = [
                                _HeaderStat(
                                  label: 'Tersedia',
                                  value: '${summary.available}',
                                  icon: HeroiconsOutline.checkCircle,
                                  color: const Color(0xFFB9F3CC),
                                ),
                                _HeaderStat(
                                  label: 'Tagihan Aktif',
                                  value: '${summary.openBill}',
                                  icon: HeroiconsOutline.receiptPercent,
                                  color: const Color(0xFFFFD23C),
                                ),
                                _HeaderStat(
                                  label: 'Reservasi',
                                  value: '${summary.reserved}',
                                  icon: HeroiconsOutline.bookmark,
                                  color: const Color(0xFF8EC5FF),
                                ),
                                _HeaderStat(
                                  label: 'Pembersihan',
                                  value: '${summary.cleaning}',
                                  icon: HeroiconsOutline.sparkles,
                                  color: const Color(0xFFFFC27A),
                                ),
                              ];

                              if (!isWide) {
                                return Column(
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(child: statChildren[0]),
                                        const SizedBox(width: 12),
                                        Expanded(child: statChildren[1]),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    Row(
                                      children: [
                                        Expanded(child: statChildren[2]),
                                        const SizedBox(width: 12),
                                        Expanded(child: statChildren[3]),
                                      ],
                                    ),
                                  ],
                                );
                              }

                              return GridView.count(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                crossAxisCount: 4,
                                crossAxisSpacing: 12,
                                mainAxisSpacing: 12,
                                childAspectRatio: 1.9,
                                children: statChildren,
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  ResponsiveContent(
                    horizontalPadding: horizontalPadding,
                    child: TextField(
                      controller: _searchController,
                      onChanged: (_) => setState(() {}),
                      textInputAction: TextInputAction.search,
                      decoration: const InputDecoration(
                        hintText: 'Cari meja, kode, atau area',
                        prefixIcon: Icon(HeroiconsOutline.magnifyingGlass),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  ResponsiveContent(
                    horizontalPadding: horizontalPadding,
                    child: SizedBox(
                      height: 42,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: statuses.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 10),
                        itemBuilder: (context, index) {
                          final status = statuses[index];
                          final selected = status == _selectedStatus;
                          final meta = status == 'SEMUA'
                              ? null
                              : _statusMeta(status);

                          return InkWell(
                            borderRadius: BorderRadius.circular(999),
                            onTap: () {
                              setState(() {
                                _selectedStatus = status;
                              });
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              decoration: BoxDecoration(
                                color: selected ? _brandGreen : Colors.white,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: selected ? _brandGreen : _outline,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (meta != null) ...[
                                    Icon(
                                      meta.icon,
                                      size: 15,
                                      color: selected
                                          ? Colors.white
                                          : meta.color,
                                    ),
                                    const SizedBox(width: 6),
                                  ],
                                  Text(
                                    status == 'SEMUA'
                                        ? 'Semua'
                                        : _statusMeta(status).label,
                                    style: theme.textTheme.labelLarge?.copyWith(
                                      color: selected
                                          ? Colors.white
                                          : _brandDeepGreen,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  ResponsiveContent(
                    horizontalPadding: horizontalPadding,
                    child: Row(
                      children: [
                        Text(
                          '${filteredTables.length} meja ditampilkan',
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: _brandDeepGreen,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Spacer(),
                        if (_selectedStatus != 'SEMUA' ||
                            _searchController.text.isNotEmpty)
                          TextButton(
                            onPressed: () {
                              setState(() {
                                _selectedStatus = 'SEMUA';
                                _searchController.clear();
                              });
                            },
                            child: const Text('Reset'),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (tables.isEmpty)
                    ResponsiveContent(
                      horizontalPadding: horizontalPadding,
                      child: const _EmptyTablesState(
                        title: 'Belum ada data meja',
                        message: 'Data meja belum tersedia.',
                      ),
                    )
                  else if (filteredTables.isEmpty)
                    ResponsiveContent(
                      horizontalPadding: horizontalPadding,
                      child: const _EmptyTablesState(
                        title: 'Tidak ada meja yang cocok',
                        message:
                            'Ubah filter atau kata kunci untuk melihat meja lain.',
                      ),
                    )
                  else
                    ResponsiveContent(
                      horizontalPadding: horizontalPadding,
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final width = constraints.maxWidth;
                          final crossAxisCount = width >= 1680
                              ? 4
                              : width >= 1120
                              ? 3
                              : width >= 680
                              ? 2
                              : 1;
                          if (crossAxisCount == 1) {
                            return Column(
                              children: filteredTables.map((table) {
                                final statusMeta = _statusMeta(table.status);

                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 14),
                                  child: _TableCard(
                                    table: table,
                                    statusMeta: statusMeta,
                                    disabled: _isProcessing,
                                    onTap: () =>
                                        _handleTableTap(table, accessProfile),
                                    onMarkReady:
                                        table.status == 'CLEANING' &&
                                            accessProfile.canViewTables
                                        ? () => _markTableReady(table)
                                        : null,
                                    cleaningEtaLabel: table.status == 'CLEANING'
                                        ? _buildCleaningEtaLabel(table)
                                        : null,
                                  ),
                                );
                              }).toList(),
                            );
                          }

                          final hasCleaningTables = filteredTables.any(
                            (table) => table.status == 'CLEANING',
                          );

                          return GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: filteredTables.length,
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: crossAxisCount,
                                  crossAxisSpacing: 14,
                                  mainAxisSpacing: 14,
                                  mainAxisExtent: hasCleaningTables ? 340 : 300,
                                ),
                            itemBuilder: (context, index) {
                              final table = filteredTables[index];
                              final statusMeta = _statusMeta(table.status);

                              return _TableCard(
                                table: table,
                                statusMeta: statusMeta,
                                disabled: _isProcessing,
                                onTap: () =>
                                    _handleTableTap(table, accessProfile),
                                onMarkReady:
                                    table.status == 'CLEANING' &&
                                        accessProfile.canViewTables
                                    ? () => _markTableReady(table)
                                    : null,
                                cleaningEtaLabel: table.status == 'CLEANING'
                                    ? _buildCleaningEtaLabel(table)
                                    : null,
                              );
                            },
                          );
                        },
                      ),
                    ),
                ],
              );
            },
            error: (error, _) => ListView(
              padding: const EdgeInsets.fromLTRB(20, 40, 20, 24),
              children: [
                Text(
                  'Gagal memuat data meja.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(error.toString(), textAlign: TextAlign.center),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => ref.invalidate(tablesListProvider),
                  child: const Text('Coba lagi'),
                ),
              ],
            ),
            loading: () => ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: const [
                SizedBox(
                  height: 220,
                  child: Center(child: CircularProgressIndicator()),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  _TableStatusMeta _statusMeta(String status) {
    switch (status) {
      case 'AVAILABLE':
        return const _TableStatusMeta(
          label: 'Tersedia',
          description: 'Siap dipakai untuk pelanggan baru.',
          color: Color(0xFF0D6B3A),
          accent: Color(0xFFE2F7EA),
          icon: HeroiconsOutline.checkCircle,
          actionLabel: 'Buka Tagihan',
        );
      case 'OPEN_BILL':
        return const _TableStatusMeta(
          label: 'Bill Aktif',
          description: 'Sedang ada transaksi aktif di meja ini.',
          color: Color(0xFF005B47),
          accent: Color(0xFFFFF2BE),
          icon: HeroiconsOutline.receiptPercent,
          actionLabel: 'Lihat Tagihan',
        );
      case 'RESERVED':
        return const _TableStatusMeta(
          label: 'Reservasi',
          description: 'Meja ini sudah dicadangkan untuk tamu.',
          color: Color(0xFF1F6FD1),
          accent: Color(0xFFE3F0FF),
          icon: HeroiconsOutline.bookmark,
          actionLabel: 'Reservasi',
        );
      case 'CLEANING':
        return const _TableStatusMeta(
          label: 'Pembersihan',
          description: 'Meja sedang dibersihkan sebelum dipakai lagi.',
          color: Color(0xFFCC6A00),
          accent: Color(0xFFFFE8CC),
          icon: HeroiconsOutline.sparkles,
          actionLabel: 'Pembersihan',
        );
      default:
        return const _TableStatusMeta(
          label: 'Tidak Tersedia',
          description: 'Meja ini sedang tidak dapat digunakan.',
          color: Color(0xFF7B8794),
          accent: Color(0xFFE9EDF1),
          icon: HeroiconsOutline.noSymbol,
          actionLabel: 'Tidak Tersedia',
        );
    }
  }

  Future<void> _handleTableTap(
    TableSummary table,
    AppAccessProfile accessProfile,
  ) async {
    if (table.status == 'AVAILABLE' && accessProfile.canCreateOrder) {
      await _showAvailableTableActions(table, accessProfile);
      return;
    }

    if (table.status == 'OPEN_BILL' && accessProfile.canViewBills) {
      await _showOpenBillTableActions(table, accessProfile);
      return;
    }

    if (table.status == 'RESERVED') {
      await _showReservedTableActions(table, accessProfile);
      return;
    }

    if (table.status == 'CLEANING') {
      await _showCleaningTableActions(table, accessProfile);
      return;
    }

    AppToast.info(context, 'Belum ada tindakan yang tersedia untuk meja ini.');
  }

  Future<void> _showCleaningTableActions(
    TableSummary table,
    AppAccessProfile accessProfile,
  ) async {
    final remaining = _remainingCleaningDuration(table);
    final canMarkReady = accessProfile.canViewTables;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tableDisplayTitle(
                    name: table.name,
                    code: table.code,
                    area: table.area,
                  ),
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Text(
                  remaining == null
                      ? 'Meja ini sudah bisa ditandai siap digunakan.'
                      : 'Meja ini sedang dibersihkan dan akan tersedia otomatis dalam ${_formatDuration(remaining)}.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: _textMuted,
                    height: 1.45,
                  ),
                ),
                if (canMarkReady) ...[
                  const SizedBox(height: 18),
                  _TableActionTile(
                    title: 'Siap Digunakan',
                    subtitle:
                        'Tandai meja ini sudah bersih dan siap dipakai kembali.',
                    icon: HeroiconsOutline.checkCircle,
                    onTap: () {
                      Navigator.of(context).pop();
                      _markTableReady(table);
                    },
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showReservedTableActions(
    TableSummary table,
    AppAccessProfile accessProfile,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tableDisplayTitle(
                    name: table.name,
                    code: table.code,
                    area: table.area,
                  ),
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Text(
                  'Meja ini sedang dipakai untuk reservasi. Anda bisa membuka daftar reservasi untuk mengecek atau mengonversi reservasi yang sesuai.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: _textMuted,
                    height: 1.45,
                  ),
                ),
                if (accessProfile.canManageReservations ||
                    accessProfile.canViewReservations) ...[
                  const SizedBox(height: 18),
                  _TableActionTile(
                    title: 'Buka Daftar Reservasi',
                    subtitle:
                        'Lihat reservasi aktif dan lanjutkan proses konversi ke tagihan bila diperlukan.',
                    icon: HeroiconsOutline.bookmark,
                    onTap: () {
                      Navigator.of(context).pop();
                      context.push('/settings/master-data/reservations');
                    },
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showAvailableTableActions(
    TableSummary table,
    AppAccessProfile accessProfile,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tableDisplayTitle(
                    name: table.name,
                    code: table.code,
                    area: table.area,
                  ),
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Text(
                  'Pilih tindakan untuk meja yang tersedia ini.',
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: _textMuted),
                ),
                const SizedBox(height: 18),
                _TableActionTile(
                  title: 'Buka Tagihan Baru',
                  subtitle: 'Mulai transaksi makan di tempat untuk meja ini.',
                  icon: HeroiconsOutline.plusCircle,
                  onTap: () {
                    Navigator.of(context).pop();
                    _createBillFromTable(table);
                  },
                ),
                if (accessProfile.canManageReservations ||
                    accessProfile.canViewReservations) ...[
                  const SizedBox(height: 12),
                  _TableActionTile(
                    title: 'Kelola Reservasi',
                    subtitle:
                        'Buka modul reservasi untuk mencatat booking pada meja ini.',
                    icon: HeroiconsOutline.bookmark,
                    onTap: () {
                      Navigator.of(context).pop();
                      context.push('/settings/master-data/reservations');
                    },
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showOpenBillTableActions(
    TableSummary table,
    AppAccessProfile accessProfile,
  ) async {
    setState(() {
      _isProcessing = true;
    });

    try {
      final bill = await ref
          .read(billsRepositoryProvider)
          .fetchOperationalBillByTable(table.id);

      if (!mounted) {
        return;
      }

      if (bill == null) {
        AppToast.info(
          context,
          'Belum ada tagihan aktif yang ditemukan untuk meja ${table.code}.',
        );
        return;
      }

      await showModalBottomSheet<void>(
        context: context,
        backgroundColor: Colors.transparent,
        builder: (context) {
          return Container(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tableDisplayTitle(
                      name: table.name,
                      code: table.code,
                      area: table.area,
                    ),
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${bill.billNo} masih aktif pada meja ini. Pilih tindakan yang ingin dilakukan langsung dari status meja.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: _textMuted,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 18),
                  _TableActionTile(
                    title: 'Lihat Tagihan',
                    subtitle: 'Buka detail tagihan aktif pada meja ini.',
                    icon: HeroiconsOutline.receiptPercent,
                    onTap: () {
                      Navigator.of(context).pop();
                      _openBillDetail(bill.id);
                    },
                  ),
                  if (accessProfile.canAddOrderToBill) ...[
                    const SizedBox(height: 12),
                    _TableActionTile(
                      title: 'Tambah Pesanan',
                      subtitle:
                          'Tambahkan item baru ke tagihan aktif tanpa keluar dari konteks meja.',
                      icon: HeroiconsOutline.plusCircle,
                      onTap: () {
                        Navigator.of(context).pop();
                        _openAddOrder(bill.id);
                      },
                    ),
                  ],
                  if (accessProfile.canCreatePayment) ...[
                    const SizedBox(height: 12),
                    _TableActionTile(
                      title: 'Pembayaran',
                      subtitle:
                          'Buka halaman pembayaran untuk menyelesaikan tagihan ini.',
                      icon: HeroiconsOutline.banknotes,
                      onTap: () {
                        Navigator.of(context).pop();
                        _openPayment(bill.id);
                      },
                    ),
                  ],
                  if (accessProfile.hasPermission('bills.split')) ...[
                    const SizedBox(height: 12),
                    _TableActionTile(
                      title: 'Pisah Tagihan',
                      subtitle:
                          'Buka detail tagihan untuk memilih item yang dipisahkan.',
                      icon: HeroiconsOutline.scissors,
                      onTap: () {
                        Navigator.of(context).pop();
                        _openBillDetail(bill.id);
                      },
                    ),
                  ],
                  if (accessProfile.hasPermission('bills.merge')) ...[
                    const SizedBox(height: 12),
                    _TableActionTile(
                      title: 'Gabung Tagihan',
                      subtitle:
                          'Gabungkan tagihan ini dengan tagihan lain dari meja berbeda.',
                      icon: HeroiconsOutline.link,
                      onTap: () {
                        Navigator.of(context).pop();
                        _showMergeBillPicker(sourceBill: bill, table: table);
                      },
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      );
    } catch (_) {
      if (!mounted) {
        return;
      }

      AppToast.error(
        context,
        'Gagal memuat tagihan aktif untuk meja ${table.code}.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
      }
    }
  }

  Future<void> _showMergeBillPicker({
    required BillSummary sourceBill,
    required TableSummary table,
  }) async {
    setState(() {
      _isProcessing = true;
    });

    try {
      final candidates =
          (await ref.read(billsRepositoryProvider).fetchActiveBills())
              .where((candidate) => candidate.id != sourceBill.id)
              .where((candidate) => candidate.tableCode != table.code)
              .toList();

      if (!mounted) {
        return;
      }

      if (candidates.isEmpty) {
        AppToast.info(context, 'Belum ada tagihan lain yang bisa digabungkan.');
        return;
      }

      await showModalBottomSheet<void>(
        context: context,
        backgroundColor: Colors.transparent,
        builder: (context) {
          return Container(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Gabung ${sourceBill.billNo}',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Pilih tagihan tujuan yang masih aktif untuk digabungkan dengan meja ${table.code}.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: _textMuted,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: candidates.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final candidate = candidates[index];
                        final targetLabel = candidate.tableCode == null
                            ? candidate.billNo
                            : tableDisplayName(
                                name: candidate.tableName,
                                code: candidate.tableCode,
                              );

                        return _TableActionTile(
                          title: targetLabel,
                          subtitle:
                              '${candidate.billNo} • ${candidate.guestCount} tamu',
                          icon: HeroiconsOutline.link,
                          onTap: () {
                            Navigator.of(context).pop();
                            _mergeBillFromTable(
                              sourceBill: sourceBill,
                              targetBill: candidate,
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
        },
      );
    } catch (_) {
      if (!mounted) {
        return;
      }

      AppToast.error(
        context,
        'Daftar tagihan untuk proses gabung belum dapat dimuat.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
      }
    }
  }

  Future<void> _mergeBillFromTable({
    required BillSummary sourceBill,
    required BillSummary targetBill,
  }) async {
    setState(() {
      _isProcessing = true;
    });

    try {
      final mergedBill = await ref
          .read(billsRepositoryProvider)
          .mergeBill(billId: sourceBill.id, targetBillId: targetBill.id);

      await _refreshOperationalData();

      if (!mounted) {
        return;
      }

      AppToast.success(
        context,
        'Tagihan berhasil digabung ke ${mergedBill.billNo}.',
      );
      context.go('/bills/${mergedBill.id}');
    } on DioException catch (error) {
      if (!mounted) {
        return;
      }

      final data = error.response?.data;
      final message = data is Map<String, dynamic> && data['message'] is String
          ? data['message'] as String
          : 'Tagihan belum dapat digabungkan saat ini.';
      AppToast.error(context, message);
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
      }
    }
  }

  Future<void> _createBillFromTable(TableSummary table) async {
    setState(() {
      _isProcessing = true;
    });

    try {
      final router = GoRouter.of(context);
      final bill = await ref
          .read(billsRepositoryProvider)
          .createBill(billType: 'DINE_IN', tableId: table.id, guestCount: 1);

      await _refreshOperationalData();

      if (!mounted) {
        return;
      }

      AppToast.success(
        context,
        'Tagihan baru untuk ${table.code} berhasil dibuka.',
      );

      final result = await context.push<bool>('/bills/${bill.id}/add-order');

      if (!mounted) {
        return;
      }

      if (result == true) {
        await _refreshOperationalData();
      }

      if (!mounted) {
        return;
      }

      router.go('/bills/${bill.id}');
    } catch (error) {
      if (!mounted) {
        return;
      }

      AppToast.error(
        context,
        'Tagihan baru untuk ${table.code} belum berhasil dibuka.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
      }
    }
  }

  Future<void> _markTableReady(TableSummary table) async {
    setState(() {
      _isProcessing = true;
    });

    try {
      await ref.read(tablesRepositoryProvider).markTableReady(table.id);
      await _refreshOperationalData();

      if (!mounted) {
        return;
      }

      AppToast.success(context, 'Meja ${table.code} siap digunakan.');
    } on DioException catch (error) {
      if (!mounted) {
        return;
      }

      final data = error.response?.data;
      final message = data is Map<String, dynamic> && data['message'] is String
          ? data['message'] as String
          : 'Gagal memperbarui status meja ${table.code}.';

      AppToast.error(context, message);
    } catch (error) {
      if (!mounted) {
        return;
      }

      AppToast.error(
        context,
        error is TableActionException
            ? error.message
            : 'Gagal memperbarui status meja ${table.code}.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
      }
    }
  }

  Duration? _remainingCleaningDuration(TableSummary table) {
    final cleaningStartedAt = table.cleaningStartedAt ?? table.updatedAt;

    if (table.status != 'CLEANING' || cleaningStartedAt == null) {
      return null;
    }

    final readyAt = cleaningStartedAt.add(const Duration(minutes: 10));
    final remaining = readyAt.difference(DateTime.now());

    if (remaining.isNegative) {
      return Duration.zero;
    }

    return remaining;
  }

  String _formatDuration(Duration duration) {
    if (duration.inMinutes <= 0) {
      return 'kurang dari 1 menit';
    }

    return '${duration.inMinutes} menit';
  }

  String? _buildCleaningEtaLabel(TableSummary table) {
    final remaining = _remainingCleaningDuration(table);

    if (remaining == null) {
      return null;
    }

    if (remaining == Duration.zero) {
      return 'Waktu pembersihan sudah lewat. Meja bisa ditandai siap sekarang.';
    }

    return 'Otomatis tersedia dalam ${_formatDuration(remaining)}.';
  }
}

class _TableSummaryStats {
  const _TableSummaryStats({
    required this.available,
    required this.openBill,
    required this.reserved,
    required this.cleaning,
  });

  final int available;
  final int openBill;
  final int reserved;
  final int cleaning;

  factory _TableSummaryStats.fromTables(List<TableSummary> tables) {
    return _TableSummaryStats(
      available: tables.where((table) => table.status == 'AVAILABLE').length,
      openBill: tables.where((table) => table.status == 'OPEN_BILL').length,
      reserved: tables.where((table) => table.status == 'RESERVED').length,
      cleaning: tables.where((table) => table.status == 'CLEANING').length,
    );
  }
}

class _TableStatusMeta {
  const _TableStatusMeta({
    required this.label,
    required this.description,
    required this.color,
    required this.accent,
    required this.icon,
    required this.actionLabel,
  });

  final String label;
  final String description;
  final Color color;
  final Color accent;
  final IconData icon;
  final String actionLabel;
}

class _HeaderStat extends StatelessWidget {
  const _HeaderStat({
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
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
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
                const SizedBox(height: 4),
                Text(
                  value,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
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

class _TableCard extends StatelessWidget {
  const _TableCard({
    required this.table,
    required this.statusMeta,
    required this.disabled,
    required this.onTap,
    this.onMarkReady,
    this.cleaningEtaLabel,
  });

  final TableSummary table;
  final _TableStatusMeta statusMeta;
  final bool disabled;
  final VoidCallback onTap;
  final VoidCallback? onMarkReady;
  final String? cleaningEtaLabel;

  static const _brandDeepGreen = Color(0xFF004B36);
  static const _outline = Color(0xFFFFE8A3);
  static const _textMuted = Color(0xFF6E776C);

  @override
  Widget build(BuildContext context) {
    final isWide =
        ResponsiveContent.isDesktop(context) ||
        ResponsiveContent.isTablet(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: disabled ? null : onTap,
        child: Ink(
          padding: EdgeInsets.all(isWide ? 16 : 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: _outline),
            boxShadow: [
              BoxShadow(
                color: _brandDeepGreen.withValues(alpha: 0.06),
                blurRadius: 18,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    width: isWide ? 42 : 44,
                    height: isWide ? 42 : 44,
                    decoration: BoxDecoration(
                      color: statusMeta.accent,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(statusMeta.icon, color: statusMeta.color),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: statusMeta.accent,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      statusMeta.label,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: statusMeta.color,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: isWide ? 10 : 12),
              Text(
                tableDisplayTitle(
                  name: table.name,
                  code: table.code,
                  area: table.area,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: _brandDeepGreen,
                  fontWeight: FontWeight.w800,
                ),
              ),
              SizedBox(height: isWide ? 10 : 12),
              if (isWide)
                Row(
                  children: [
                    _MiniInfoRow(
                      icon: HeroiconsOutline.users,
                      label: 'Kapasitas',
                      value: tableCapacityLabel(table.capacity),
                    ),
                  ],
                )
              else ...[
                _MiniInfoRow(
                  icon: HeroiconsOutline.users,
                  label: 'Kapasitas',
                  value: tableCapacityLabel(table.capacity),
                ),
              ],
              SizedBox(height: isWide ? 8 : 10),
              Text(
                statusMeta.description,
                maxLines: isWide ? 2 : 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: _textMuted, height: 1.4),
              ),
              if (cleaningEtaLabel != null) ...[
                SizedBox(height: isWide ? 8 : 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFCF1),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        HeroiconsOutline.clock,
                        size: 16,
                        color: Color(0xFF8C6A43),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          cleaningEtaLabel!,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: const Color(0xFF8C6A43),
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              SizedBox(height: isWide ? 12 : 16),
              if (onMarkReady != null) ...[
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: disabled ? null : onMarkReady,
                        icon: const Icon(HeroiconsOutline.checkCircle),
                        label: const Text('Siap Digunakan'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          textStyle: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
              ],
              if (onMarkReady == null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: statusMeta.accent,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Text(
                        statusMeta.actionLabel,
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: statusMeta.color,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      Icon(
                        HeroiconsOutline.chevronRight,
                        size: 18,
                        color: statusMeta.color,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniInfoRow extends StatelessWidget {
  const _MiniInfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  static const _brandGreen = Color(0xFF0D6B3A);
  static const _textMuted = Color(0xFF6E776C);

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 15, color: _brandGreen),
        const SizedBox(width: 6),
        Text(
          '$label:',
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: _textMuted),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: _brandGreen,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _EmptyTablesState extends StatelessWidget {
  const _EmptyTablesState({required this.title, required this.message});

  final String title;
  final String message;

  static const _brandGreen = Color(0xFF0D6B3A);
  static const _outline = Color(0xFFFFE8A3);
  static const _textMuted = Color(0xFF6E776C);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _outline),
      ),
      child: Column(
        children: [
          Icon(
            HeroiconsOutline.homeModern,
            color: _brandGreen.withValues(alpha: 0.7),
            size: 32,
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: _brandGreen,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: _textMuted),
          ),
        ],
      ),
    );
  }
}

class _TableActionTile extends StatelessWidget {
  const _TableActionTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  static const _brandGreen = Color(0xFF0D6B3A);
  static const _textMuted = Color(0xFF6E776C);

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFFFFCF1),
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0x140D6B3A),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: _brandGreen),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: _textMuted,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(HeroiconsOutline.chevronRight, color: _brandGreen),
            ],
          ),
        ),
      ),
    );
  }
}
