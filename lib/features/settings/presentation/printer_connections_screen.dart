import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heroicons_flutter/heroicons_flutter.dart';
import 'package:restopos_mobile/app/session/access_profile.dart';
import 'package:restopos_mobile/app/session/session_controller.dart';
import 'package:restopos_mobile/app/widgets/app_back_button.dart';
import 'package:restopos_mobile/app/widgets/app_toast.dart';
import 'package:restopos_mobile/app/widgets/responsive_content.dart';
import 'package:restopos_mobile/app/widgets/swipe_back_wrapper.dart';
import 'package:restopos_mobile/features/printing/data/print_repository.dart';

class PrinterConnectionsScreen extends ConsumerStatefulWidget {
  const PrinterConnectionsScreen({super.key});

  static const brandGreen = Color(0xFF0D6B3A);
  static const brandDeepGreen = Color(0xFF004B36);
  static const brandCream = Color(0xFFFFF6D8);
  static const textMuted = Color(0xFF6E776C);
  static const outline = Color(0xFFFFE8A3);

  @override
  ConsumerState<PrinterConnectionsScreen> createState() =>
      _PrinterConnectionsScreenState();
}

class _PrinterConnectionsScreenState
    extends ConsumerState<PrinterConnectionsScreen> {
  late Future<_PrinterConnectionsData> _future;
  final Set<int> _testingPrinterIds = <int>{};
  final Set<int> _cancellingJobIds = <int>{};

  @override
  void initState() {
    super.initState();
    _future = _loadPrinters();
  }

  Future<_PrinterConnectionsData> _loadPrinters() async {
    final repository = ref.read(printRepositoryProvider);
    final results = await Future.wait([
      repository.fetchPrinters(),
      repository.fetchPrintJobs(perPage: 10),
    ]);

    return _PrinterConnectionsData(
      printers: results[0] as List<PrinterConnectionItem>,
      jobs: results[1] as List<PrintJobItem>,
    );
  }

  void _refresh() {
    setState(() {
      _future = _loadPrinters();
    });
  }

  Future<void> _testPrinter(PrinterConnectionItem printer) async {
    setState(() {
      _testingPrinterIds.add(printer.id);
    });

    try {
      await ref
          .read(printRepositoryProvider)
          .sendTestPrint(printerId: printer.id);

      if (!mounted) {
        return;
      }

      AppToast.success(
        context,
        'Tes printer ${printer.name} berhasil dikirim ke antrean cetak.',
      );
      _refresh();
    } on DioException catch (error) {
      if (!mounted) {
        return;
      }

      AppToast.error(context, _extractError(error));
    } catch (_) {
      if (!mounted) {
        return;
      }

      AppToast.error(context, 'Tes printer belum dapat dikirim saat ini.');
    } finally {
      if (mounted) {
        setState(() {
          _testingPrinterIds.remove(printer.id);
        });
      }
    }
  }

  Future<void> _cancelPrintJob(PrintJobItem job) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Batalkan antrean cetak?'),
        content: Text(
          '${_jobLabel(job.jobType)} belum diproses. Job ini tidak akan dikirim ke printer setelah dibatalkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Kembali'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Batalkan Cetak'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) {
      return;
    }

    setState(() => _cancellingJobIds.add(job.id));

    try {
      await ref
          .read(printRepositoryProvider)
          .cancelPrintJob(printJobId: job.id);
      if (!mounted) {
        return;
      }
      AppToast.success(context, 'Antrean cetak berhasil dibatalkan.');
      _refresh();
    } on DioException catch (error) {
      if (mounted) {
        AppToast.error(context, _extractError(error));
      }
    } catch (_) {
      if (mounted) {
        AppToast.error(context, 'Antrean cetak belum dapat dibatalkan.');
      }
    } finally {
      if (mounted) {
        setState(() => _cancellingJobIds.remove(job.id));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final horizontalPadding = ResponsiveContent.horizontalPagePadding(context);
    final profile = AppAccessProfile.fromSession(
      ref.watch(sessionControllerProvider).session,
    );

    return SwipeBackWrapper(
      fallbackRoute: '/settings',
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: const AppTopBackButton(fallbackRoute: '/settings'),
          title: const Text('Koneksi Printer'),
        ),
        body: RefreshIndicator(
          onRefresh: () async => _refresh(),
          child: ListView(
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
                      colors: [
                        PrinterConnectionsScreen.brandGreen,
                        PrinterConnectionsScreen.brandDeepGreen,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Printer Thermal',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Pantau printer struk dan tiket dapur. Printer thermal dapat memakai koneksi Bluetooth maupun jaringan lokal.',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: PrinterConnectionsScreen.brandCream.withValues(
                            alpha: 0.95,
                          ),
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: const [
                          _HeaderPill(label: 'Bluetooth thermal'),
                          _HeaderPill(label: 'LAN / jaringan lokal'),
                          _HeaderPill(label: 'Tes printer tersedia'),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              ResponsiveContent(
                horizontalPadding: horizontalPadding,
                child: FutureBuilder<_PrinterConnectionsData>(
                  future: _future,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 80),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }

                    if (snapshot.hasError) {
                      return _ScreenSectionCard(
                        title: 'Daftar Printer',
                        subtitle: 'Daftar printer belum dapat dimuat saat ini.',
                        child: Column(
                          children: [
                            Text(
                              _errorLabel(snapshot.error),
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: PrinterConnectionsScreen.textMuted,
                                    height: 1.45,
                                  ),
                            ),
                            const SizedBox(height: 14),
                            FilledButton(
                              onPressed: _refresh,
                              child: const Text('Muat ulang'),
                            ),
                          ],
                        ),
                      );
                    }

                    final data =
                        snapshot.data ??
                        const _PrinterConnectionsData(
                          printers: <PrinterConnectionItem>[],
                          jobs: <PrintJobItem>[],
                        );
                    final printers = data.printers;
                    final jobs = data.jobs;

                    if (printers.isEmpty) {
                      return _PrinterEmptyState(
                        jobs: jobs,
                        canCancel: profile.canCancelPrintJob,
                        cancellingJobIds: _cancellingJobIds,
                        onCancel: _cancelPrintJob,
                      );
                    }

                    final activeCount = printers
                        .where((item) => item.isActive)
                        .length;
                    final bluetoothCount = printers
                        .where(
                          (item) =>
                              _connectionLabel(item.connectionType) ==
                              'Bluetooth',
                        )
                        .length;
                    final lanCount = printers
                        .where(
                          (item) =>
                              _connectionLabel(item.connectionType) == 'LAN',
                        )
                        .length;

                    return Column(
                      children: [
                        _ScreenSectionCard(
                          title: 'Ringkasan Koneksi',
                          subtitle:
                              'Pastikan printer yang dipakai sesuai dengan jenis sambungannya.',
                          child: _PrinterSummaryGrid(
                            items: [
                              _PrinterSummaryItem(
                                label: 'Aktif',
                                value: '$activeCount printer',
                                icon: HeroiconsOutline.printer,
                              ),
                              _PrinterSummaryItem(
                                label: 'Bluetooth',
                                value: '$bluetoothCount koneksi',
                                icon: HeroiconsOutline.devicePhoneMobile,
                              ),
                              _PrinterSummaryItem(
                                label: 'LAN',
                                value: '$lanCount koneksi',
                                icon: HeroiconsOutline.signal,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        _ScreenSectionCard(
                          title: 'Daftar Printer',
                          subtitle: printers.isEmpty
                              ? 'Belum ada printer yang terdaftar.'
                              : 'Pilih printer aktif untuk tes cetak dan cek apakah struk benar-benar keluar dari perangkat tujuan.',
                          child: printers.isEmpty
                              ? Text(
                                  'Hubungkan printer lebih dulu agar struk dan tiket pesanan bisa dicetak dari aplikasi.',
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        color:
                                            PrinterConnectionsScreen.textMuted,
                                        height: 1.45,
                                      ),
                                )
                              : Column(
                                  children: [
                                    for (
                                      var i = 0;
                                      i < printers.length;
                                      i++
                                    ) ...[
                                      _PrinterTile(
                                        printer: printers[i],
                                        isTesting: _testingPrinterIds.contains(
                                          printers[i].id,
                                        ),
                                        canTest: profile.canTestPrinter,
                                        onTest: () => _testPrinter(printers[i]),
                                      ),
                                      if (i < printers.length - 1)
                                        const SizedBox(height: 12),
                                    ],
                                  ],
                                ),
                        ),
                        const SizedBox(height: 18),
                        _ScreenSectionCard(
                          title: 'Riwayat Antrean Cetak',
                          subtitle: jobs.isEmpty
                              ? 'Belum ada job cetak yang tercatat dari printer aktif.'
                              : 'Pantau job terbaru untuk struk final, pre-bill, tiket dapur, tiket bar, dan tes printer.',
                          child: jobs.isEmpty
                              ? Text(
                                  'Belum ada aktivitas cetak. Setelah struk atau tiket dikirim, riwayatnya akan tampil di sini.',
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        color:
                                            PrinterConnectionsScreen.textMuted,
                                        height: 1.45,
                                      ),
                                )
                              : Column(
                                  children: [
                                    for (var i = 0; i < jobs.length; i++) ...[
                                      _PrintJobTile(
                                        job: jobs[i],
                                        canCancel: profile.canCancelPrintJob,
                                        isCancelling: _cancellingJobIds
                                            .contains(jobs[i].id),
                                        onCancel: () =>
                                            _cancelPrintJob(jobs[i]),
                                      ),
                                      if (i < jobs.length - 1)
                                        const SizedBox(height: 12),
                                    ],
                                  ],
                                ),
                        ),
                      ],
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

  String _extractError(DioException error) {
    final data = error.response?.data;

    if (data is Map<String, dynamic>) {
      final message = data['message'];
      if (message is String && message.trim().isNotEmpty) {
        return message;
      }
    }

    return 'Permintaan belum dapat diproses.';
  }

  String _errorLabel(Object? error) {
    if (error is DioException) {
      return _extractError(error);
    }

    return error?.toString() ?? 'Terjadi kesalahan.';
  }
}

class _PrinterEmptyState extends StatelessWidget {
  const _PrinterEmptyState({
    required this.jobs,
    required this.canCancel,
    required this.cancellingJobIds,
    required this.onCancel,
  });

  final List<PrintJobItem> jobs;
  final bool canCancel;
  final Set<int> cancellingJobIds;
  final ValueChanged<PrintJobItem> onCancel;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 72),
          child: Column(
            children: [
              Icon(
                HeroiconsOutline.printer,
                size: 36,
                color: PrinterConnectionsScreen.brandDeepGreen.withValues(
                  alpha: 0.55,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Belum ada printer yang dikoneksikan.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: PrinterConnectionsScreen.brandDeepGreen,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Jika belum ada printer Bluetooth atau jaringan lokal yang tersambung, halaman ini memang akan kosong sampai printer siap digunakan.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: PrinterConnectionsScreen.textMuted,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
        if (jobs.isNotEmpty)
          _ScreenSectionCard(
            title: 'Riwayat Antrean Cetak',
            subtitle:
                'Masih ada job cetak tercatat dari konfigurasi sebelumnya.',
            child: Column(
              children: [
                for (var i = 0; i < jobs.length; i++) ...[
                  _PrintJobTile(
                    job: jobs[i],
                    canCancel: canCancel,
                    isCancelling: cancellingJobIds.contains(jobs[i].id),
                    onCancel: () => onCancel(jobs[i]),
                  ),
                  if (i < jobs.length - 1) const SizedBox(height: 12),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _PrinterConnectionsData {
  const _PrinterConnectionsData({required this.printers, required this.jobs});

  final List<PrinterConnectionItem> printers;
  final List<PrintJobItem> jobs;
}

class _ScreenSectionCard extends StatelessWidget {
  const _ScreenSectionCard({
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
      width: double.infinity,
      padding: EdgeInsets.all(ResponsiveContent.isDesktop(context) ? 24 : 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: PrinterConnectionsScreen.outline),
        boxShadow: [
          BoxShadow(
            color: PrinterConnectionsScreen.brandDeepGreen.withValues(
              alpha: 0.05,
            ),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: PrinterConnectionsScreen.brandDeepGreen,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: PrinterConnectionsScreen.textMuted,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class _PrinterSummaryGrid extends StatelessWidget {
  const _PrinterSummaryGrid({required this.items});

  final List<_PrinterSummaryItem> items;

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveContent.isDesktop(context);
    final crossAxisCount = isDesktop ? 3 : 1;

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: items.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: isDesktop ? 2.6 : 3.8,
      ),
      itemBuilder: (context, index) => _PrinterSummaryCard(item: items[index]),
    );
  }
}

class _PrinterSummaryItem {
  const _PrinterSummaryItem({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;
}

class _PrinterSummaryCard extends StatelessWidget {
  const _PrinterSummaryCard({required this.item});

  final _PrinterSummaryItem item;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFCF1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: PrinterConnectionsScreen.outline),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: PrinterConnectionsScreen.brandGreen.withValues(
                alpha: 0.10,
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              item.icon,
              color: PrinterConnectionsScreen.brandDeepGreen,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  item.label,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: PrinterConnectionsScreen.textMuted,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  item.value,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: PrinterConnectionsScreen.brandDeepGreen,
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

class _PrinterTile extends StatelessWidget {
  const _PrinterTile({
    required this.printer,
    required this.isTesting,
    required this.canTest,
    required this.onTest,
  });

  final PrinterConnectionItem printer;
  final bool isTesting;
  final bool canTest;
  final VoidCallback onTest;

  @override
  Widget build(BuildContext context) {
    final latestJob = printer.latestJob;
    final connectionLabel = _connectionLabel(printer.connectionType);
    final connectionHint = _connectionHint(
      connectionType: printer.connectionType,
      address: printer.address,
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFCF1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: PrinterConnectionsScreen.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: printer.isActive
                      ? PrinterConnectionsScreen.brandGreen.withValues(
                          alpha: 0.12,
                        )
                      : const Color(0xFFF6E7D8),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  HeroiconsOutline.printer,
                  color: printer.isActive
                      ? PrinterConnectionsScreen.brandDeepGreen
                      : const Color(0xFF9B6A2D),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      printer.name,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: PrinterConnectionsScreen.brandDeepGreen,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _MiniPill(
                          label: printer.statusLabel,
                          isActive: printer.isActive,
                        ),
                        if (printer.stationType != null &&
                            printer.stationType!.trim().isNotEmpty)
                          _MiniPill(label: _stationLabel(printer.stationType!)),
                        _MiniPill(label: connectionLabel),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _InfoTextRow(label: 'Tipe printer', value: printer.printerType),
          const SizedBox(height: 6),
          _InfoTextRow(
            label: 'Alamat koneksi',
            value: (printer.address == null || printer.address!.trim().isEmpty)
                ? '-'
                : printer.address!,
          ),
          const SizedBox(height: 6),
          _InfoTextRow(label: 'Panduan koneksi', value: connectionHint),
          if (latestJob != null) ...[
            const SizedBox(height: 6),
            _InfoTextRow(
              label: 'Job terakhir',
              value:
                  '${_jobLabel(latestJob.jobType)} | ${_jobStatusLabel(latestJob.status)}',
            ),
            if (latestJob.createdAt != null) ...[
              const SizedBox(height: 6),
              _InfoTextRow(
                label: 'Waktu job',
                value: _formatDateTime(latestJob.createdAt),
              ),
            ],
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: canTest && printer.isActive && !isTesting
                      ? onTest
                      : null,
                  icon: isTesting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(HeroiconsOutline.signal),
                  label: Text(isTesting ? 'Mengirim tes...' : 'Tes Printer'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PrintJobTile extends StatelessWidget {
  const _PrintJobTile({
    required this.job,
    required this.canCancel,
    required this.isCancelling,
    required this.onCancel,
  });

  final PrintJobItem job;
  final bool canCancel;
  final bool isCancelling;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final accent = switch (job.status.toUpperCase()) {
      'PRINTED' => PrinterConnectionsScreen.brandGreen,
      'FAILED' => const Color(0xFFB45309),
      'CANCELLED' => const Color(0xFFB42318),
      _ => PrinterConnectionsScreen.brandDeepGreen,
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFCF1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: PrinterConnectionsScreen.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(HeroiconsOutline.documentText, color: accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _jobLabel(job.jobType),
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: PrinterConnectionsScreen.brandDeepGreen,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Referensi ${job.referenceType} #${job.referenceId}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: PrinterConnectionsScreen.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              _MiniPill(label: _jobStatusLabel(job.status)),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (job.printer != null) _MiniPill(label: job.printer!.name),
              if (job.printer?.stationType != null &&
                  job.printer!.stationType!.trim().isNotEmpty)
                _MiniPill(label: _stationLabel(job.printer!.stationType!)),
              _MiniPill(label: 'Percobaan ${job.attemptCount}'),
            ],
          ),
          if (job.createdAt != null) ...[
            const SizedBox(height: 10),
            _InfoTextRow(
              label: 'Dibuat',
              value: _formatDateTime(job.createdAt),
            ),
          ],
          if (job.printedAt != null) ...[
            const SizedBox(height: 6),
            _InfoTextRow(
              label: 'Diproses',
              value: _formatDateTime(job.printedAt),
            ),
          ],
          if (job.cancelledAt != null) ...[
            const SizedBox(height: 6),
            _InfoTextRow(
              label: 'Dibatalkan',
              value: _formatDateTime(job.cancelledAt),
            ),
          ],
          if (canCancel && job.status.toUpperCase() == 'PENDING') ...[
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: isCancelling ? null : onCancel,
                icon: isCancelling
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(HeroiconsOutline.xMark),
                label: Text(isCancelling ? 'Membatalkan...' : 'Batalkan Cetak'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _HeaderPill extends StatelessWidget {
  const _HeaderPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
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

class _MiniPill extends StatelessWidget {
  const _MiniPill({required this.label, this.isActive});

  final String label;
  final bool? isActive;

  @override
  Widget build(BuildContext context) {
    final active = isActive == true;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: active
            ? PrinterConnectionsScreen.brandGreen.withValues(alpha: 0.12)
            : const Color(0xFFF4F7EF),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: active
              ? PrinterConnectionsScreen.brandDeepGreen
              : PrinterConnectionsScreen.textMuted,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _InfoTextRow extends StatelessWidget {
  const _InfoTextRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 110,
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: PrinterConnectionsScreen.textMuted,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            value,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: PrinterConnectionsScreen.brandDeepGreen,
              fontWeight: FontWeight.w600,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}

String _connectionLabel(String? raw) {
  final value = raw?.trim().toUpperCase() ?? '';

  return switch (value) {
    'BLUETOOTH' || 'BT' => 'Bluetooth',
    'LAN' || 'TCP' || 'NETWORK' => 'LAN',
    '' => 'Tanpa koneksi',
    _ => raw!,
  };
}

String _connectionHint({
  required String? connectionType,
  required String? address,
}) {
  final label = _connectionLabel(connectionType);
  final hasAddress = address != null && address.trim().isNotEmpty;

  return switch (label) {
    'Bluetooth' =>
      hasAddress
          ? 'Pastikan printer thermal Bluetooth aktif dan alamat MAC sesuai dengan perangkat ini.'
          : 'Hubungkan printer thermal Bluetooth lalu isi alamat MAC printer.',
    'LAN' =>
      hasAddress
          ? 'Pastikan printer berada di jaringan lokal yang sama dan alamat IP atau host masih aktif.'
          : 'Isi IP atau host printer LAN agar perangkat dapat menerima cetakan.',
    _ => 'Periksa kembali pengaturan koneksi printer sebelum tes cetak.',
  };
}

String _stationLabel(String value) {
  return switch (value.toUpperCase()) {
    'KITCHEN' => 'Dapur',
    'BAR' => 'Bar',
    _ => value,
  };
}

String _jobLabel(String value) {
  return switch (value.toUpperCase()) {
    'RECEIPT' => 'Struk Final',
    'TEST_RECEIPT' => 'Tes Printer',
    'KITCHEN_TICKET' => 'Tiket Dapur',
    'BAR_TICKET' => 'Tiket Bar',
    'PRE_BILL' => 'Pre-Bill',
    _ => value,
  };
}

String _jobStatusLabel(String value) {
  return switch (value.toUpperCase()) {
    'PENDING' => 'Menunggu',
    'PRINTED' => 'Selesai',
    'FAILED' => 'Gagal',
    'CANCELLED' => 'Dibatalkan',
    _ => value,
  };
}

String _formatDateTime(DateTime? value) {
  if (value == null) {
    return '-';
  }

  final local = value.isUtc ? value.toLocal() : value;
  final day = local.day.toString().padLeft(2, '0');
  final month = local.month.toString().padLeft(2, '0');
  final year = local.year.toString().padLeft(4, '0');
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');

  return '$day/$month/$year $hour:$minute';
}
