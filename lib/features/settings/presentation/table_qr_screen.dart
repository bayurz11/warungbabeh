import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heroicons_flutter/heroicons_flutter.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:qr_flutter/qr_flutter.dart';
import 'package:restopos_mobile/app/config/api_config.dart';
import 'package:restopos_mobile/app/session/session_controller.dart';
import 'package:restopos_mobile/app/utils/table_display.dart';
import 'package:restopos_mobile/app/widgets/app_back_button.dart';
import 'package:restopos_mobile/app/widgets/app_toast.dart';
import 'package:restopos_mobile/app/widgets/responsive_content.dart';
import 'package:restopos_mobile/app/widgets/swipe_back_wrapper.dart';
import 'package:restopos_mobile/features/settings/data/master_data_repository.dart';
import 'package:restopos_mobile/features/settings/presentation/master_data_shared.dart';

class TableQrScreen extends ConsumerStatefulWidget {
  const TableQrScreen({super.key});

  @override
  ConsumerState<TableQrScreen> createState() => _TableQrScreenState();
}

class _TableQrScreenState extends ConsumerState<TableQrScreen> {
  late Future<List<ManageTableItem>> _future;
  bool _isExportingAll = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<ManageTableItem>> _load() {
    return ref.read(masterDataRepositoryProvider).fetchTables();
  }

  void _refresh() {
    setState(() {
      _future = _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final horizontalPadding = ResponsiveContent.horizontalPagePadding(context);
    final activeBranchCode = ref
        .watch(sessionControllerProvider)
        .session
        ?.user
        .activeBranch
        ?.code;

    return SwipeBackWrapper(
      fallbackRoute: '/settings/master-data/tables',
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: const AppTopBackButton(
            fallbackRoute: '/settings/master-data/tables',
          ),
          title: const Text('QR Meja'),
          actions: [
            IconButton(
              tooltip: 'Muat ulang',
              onPressed: _refresh,
              icon: const Icon(HeroiconsOutline.arrowPath),
            ),
          ],
        ),
        body: FutureBuilder<List<ManageTableItem>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            if (snapshot.hasError) {
              return MasterDataErrorState(
                message: snapshot.error.toString(),
                onRetry: _refresh,
              );
            }

            final allTables = snapshot.data ?? const [];
            final tables = allTables.where((item) => item.isActive).toList()
              ..sort((a, b) => a.code.compareTo(b.code));

            return RefreshIndicator(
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
                          colors: [Color(0xFF0D6B3A), Color(0xFF004B36)],
                        ),
                        borderRadius: BorderRadius.circular(28),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'QR Menu per Meja',
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Gunakan QR ini agar pelanggan dapat membuka menu langsung dari meja masing-masing. QR dapat disalin link-nya atau disimpan ke PDF untuk dicetak.',
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  color: const Color(0xFFFFF6D8),
                                  height: 1.45,
                                ),
                          ),
                          const SizedBox(height: 16),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              _HeaderPill(label: '${tables.length} meja aktif'),
                              _HeaderPill(label: 'Menu pelanggan siap pakai'),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  ResponsiveContent(
                    horizontalPadding: horizontalPadding,
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            tables.isEmpty
                                ? 'Belum ada meja aktif.'
                                : 'Pilih meja yang ingin dicetak atau salin link menunya.',
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(color: const Color(0xFF6E776C)),
                          ),
                        ),
                        const SizedBox(width: 12),
                        FilledButton.icon(
                          onPressed: tables.isEmpty || _isExportingAll
                              ? null
                              : () => _exportAllTables(tables),
                          icon: _isExportingAll
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(HeroiconsOutline.arrowDownTray),
                          label: Text(
                            _isExportingAll
                                ? 'Menyiapkan PDF...'
                                : 'Simpan Semua',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  ResponsiveContent(
                    horizontalPadding: horizontalPadding,
                    child: tables.isEmpty
                        ? const MasterDataEmptyState(
                            message:
                                'Belum ada meja aktif yang dapat dibuatkan QR.',
                          )
                        : LayoutBuilder(
                            builder: (context, constraints) {
                              final width = constraints.maxWidth;
                              final crossAxisCount = width >= 1320
                                  ? 3
                                  : width >= 760
                                  ? 2
                                  : 1;
                              final itemWidth =
                                  (width - ((crossAxisCount - 1) * 14)) /
                                  crossAxisCount;

                              return Wrap(
                                spacing: 14,
                                runSpacing: 14,
                                children: tables
                                    .map(
                                      (table) => SizedBox(
                                        width: itemWidth,
                                        child: _TableQrCard(
                                          table: table,
                                          url: ApiConfig.publicMenuUrl(
                                            table.code,
                                            branchCode: activeBranchCode,
                                          ),
                                          onCopyLink: () =>
                                              _copyLinkForTable(table),
                                          onExportPdf: () =>
                                              _exportSingleTable(table),
                                        ),
                                      ),
                                    )
                                    .toList(),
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

  Future<void> _copyLinkForTable(ManageTableItem table) async {
    final url = _publicMenuUrl(table);
    await Clipboard.setData(ClipboardData(text: url));

    if (!mounted) {
      return;
    }

    AppToast.success(
      context,
      'Link menu untuk ${table.code} berhasil disalin.',
    );
  }

  Future<void> _exportSingleTable(ManageTableItem table) async {
    try {
      final bytes = await _buildTableQrPdf([table]);
      final path = await _savePdf(
        fileName: 'qr-meja-${table.code.toLowerCase()}.pdf',
        bytes: bytes,
      );

      if (!mounted) {
        return;
      }

      AppToast.success(
        context,
        'PDF QR untuk ${table.code} berhasil disiapkan.',
      );
      await OpenFilex.open(path);
    } catch (_) {
      if (!mounted) {
        return;
      }

      AppToast.error(context, 'PDF QR meja belum dapat disimpan.');
    }
  }

  Future<void> _exportAllTables(List<ManageTableItem> tables) async {
    setState(() {
      _isExportingAll = true;
    });

    try {
      final bytes = await _buildTableQrPdf(tables);
      final path = await _savePdf(
        fileName: 'qr-meja-semua-${DateTime.now().millisecondsSinceEpoch}.pdf',
        bytes: bytes,
      );

      if (!mounted) {
        return;
      }

      AppToast.success(context, 'PDF QR semua meja berhasil disiapkan.');
      await OpenFilex.open(path);
    } catch (_) {
      if (!mounted) {
        return;
      }

      AppToast.error(context, 'PDF QR semua meja belum dapat disimpan.');
    } finally {
      if (mounted) {
        setState(() {
          _isExportingAll = false;
        });
      }
    }
  }

  Future<Uint8List> _buildTableQrPdf(List<ManageTableItem> tables) async {
    final pdf = pw.Document();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(20),
        build: (context) => [
          pw.Wrap(
            spacing: 16,
            runSpacing: 16,
            children: tables.map((table) {
              final url = _publicMenuUrl(table);
              final tableLabel =
                  ((table.name).trim().isNotEmpty ? table.name : table.code)
                      .toUpperCase();
              return pw.Container(
                width: 250,
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 20,
                ),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.amber200, width: 1),
                  borderRadius: const pw.BorderRadius.all(
                    pw.Radius.circular(16),
                  ),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.Text(
                      tableLabel,
                      style: pw.TextStyle(
                        fontSize: 20,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColor.fromHex('#004B36'),
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.SizedBox(height: 14),
                    pw.BarcodeWidget(
                      barcode: pw.Barcode.qrCode(),
                      data: url,
                      width: 150,
                      height: 150,
                    ),
                    pw.SizedBox(height: 12),
                    pw.Text(
                      'Scan untuk melihat menu dan melakukan pemesanan',
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(
                        fontSize: 11,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColor.fromHex('#0D6B3A'),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );

    return Uint8List.fromList(await pdf.save());
  }

  String _publicMenuUrl(ManageTableItem table) {
    final branchCode = ref
        .read(sessionControllerProvider)
        .session
        ?.user
        .activeBranch
        ?.code;

    return ApiConfig.publicMenuUrl(table.code, branchCode: branchCode);
  }

  Future<String> _savePdf({
    required String fileName,
    required Uint8List bytes,
  }) async {
    final directory = await getApplicationSupportDirectory();
    final targetDirectory = Directory(
      '${directory.path}${Platform.pathSeparator}table-qrs',
    );

    if (!await targetDirectory.exists()) {
      await targetDirectory.create(recursive: true);
    }

    final file = File(
      '${targetDirectory.path}${Platform.pathSeparator}$fileName',
    );
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }
}

class _TableQrCard extends StatelessWidget {
  const _TableQrCard({
    required this.table,
    required this.url,
    required this.onCopyLink,
    required this.onExportPdf,
  });

  final ManageTableItem table;
  final String url;
  final VoidCallback onCopyLink;
  final VoidCallback onExportPdf;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFFFE8A3)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF004B36).withValues(alpha: 0.05),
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
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF7EF),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(
                  HeroiconsOutline.qrCode,
                  color: Color(0xFF0D6B3A),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tableDisplayTitle(
                        name: table.name,
                        code: table.code,
                        area: table.area,
                      ),
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: const Color(0xFF004B36),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      tableCapacityLabel(table.capacity),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: const Color(0xFF6E776C),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Center(
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFCF1),
                borderRadius: BorderRadius.circular(20),
              ),
              child: QrImageView(
                data: url,
                size: 180,
                backgroundColor: Colors.white,
                eyeStyle: const QrEyeStyle(
                  eyeShape: QrEyeShape.square,
                  color: Color(0xFF004B36),
                ),
                dataModuleStyle: const QrDataModuleStyle(
                  dataModuleShape: QrDataModuleShape.square,
                  color: Color(0xFF0D6B3A),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Pelanggan scan QR ini untuk membuka menu meja.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: const Color(0xFF6E776C),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFCF1),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              url,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: const Color(0xFF004B36)),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onCopyLink,
                  icon: const Icon(HeroiconsOutline.link, size: 18),
                  label: const Text('Salin Link'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: onExportPdf,
                  icon: const Icon(HeroiconsOutline.arrowDownTray, size: 18),
                  label: const Text('Simpan PDF'),
                ),
              ),
            ],
          ),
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
