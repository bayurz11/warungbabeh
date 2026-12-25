import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heroicons_flutter/heroicons_flutter.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:restopos_mobile/app/storage/local_export_retention.dart';
import 'package:restopos_mobile/app/widgets/app_back_button.dart';
import 'package:restopos_mobile/app/widgets/app_toast.dart';
import 'package:restopos_mobile/app/widgets/swipe_back_wrapper.dart';
import 'package:restopos_mobile/features/printing/data/print_repository.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';

enum ReceiptPreviewMode { finalReceipt, preBill }

class ReceiptPreviewScreen extends ConsumerStatefulWidget {
  const ReceiptPreviewScreen({
    super.key,
    required this.billId,
    this.mode = ReceiptPreviewMode.finalReceipt,
    this.autoPrint = false,
  });

  final int billId;
  final ReceiptPreviewMode mode;
  final bool autoPrint;

  @override
  ConsumerState<ReceiptPreviewScreen> createState() =>
      _ReceiptPreviewScreenState();
}

class _ReceiptPreviewScreenState extends ConsumerState<ReceiptPreviewScreen> {
  Uint8List? _pdfBytes;
  bool _isLoading = true;
  bool _isPrinting = false;
  bool _isDownloading = false;
  bool _hasTriggeredAutoPrint = false;
  bool _hasPrintedCurrentBatch = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadPreview();
  }

  Future<void> _loadPreview() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final repository = ref.read(printRepositoryProvider);
      final bytes = switch (widget.mode) {
        ReceiptPreviewMode.finalReceipt => await repository.downloadReceiptPdf(
          billId: widget.billId,
        ),
        ReceiptPreviewMode.preBill => await repository.downloadPreBillPdf(
          billId: widget.billId,
        ),
      };

      if (!mounted) {
        return;
      }

      setState(() {
        _pdfBytes = Uint8List.fromList(bytes);
        _isLoading = false;
      });

      if (widget.autoPrint && !_hasTriggeredAutoPrint) {
        _hasTriggeredAutoPrint = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _printReceipt();
          }
        });
      }
    } on DioException catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _errorMessage = _extractError(error);
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }

      setState(() {
        _errorMessage = 'Struk belum dapat dimuat.';
        _isLoading = false;
      });
    }
  }

  Future<void> _printReceipt() async {
    setState(() {
      _isPrinting = true;
    });

    try {
      final repository = ref.read(printRepositoryProvider);
      switch (widget.mode) {
        case ReceiptPreviewMode.finalReceipt:
          await repository.printReceipt(billId: widget.billId);
          break;
        case ReceiptPreviewMode.preBill:
          await repository.printPreBill(billId: widget.billId);
          break;
      }

      if (!mounted) {
        return;
      }

      AppToast.success(
        context,
        widget.mode == ReceiptPreviewMode.preBill
            ? 'Pre-bill berhasil masuk antrean cetak.'
            : 'Struk final berhasil masuk antrean cetak.',
      );
      setState(() {
        _hasPrintedCurrentBatch = true;
      });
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
        widget.mode == ReceiptPreviewMode.preBill
            ? 'Gagal mengirim pre-bill ke antrean cetak.'
            : 'Gagal mengirim struk ke antrean cetak.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isPrinting = false;
        });
      }
    }
  }

  Future<void> _downloadPdf() async {
    setState(() {
      _isDownloading = true;
    });

    try {
      final bytes =
          _pdfBytes ??
          Uint8List.fromList(await switch (widget.mode) {
            ReceiptPreviewMode.finalReceipt =>
              ref
                  .read(printRepositoryProvider)
                  .downloadReceiptPdf(billId: widget.billId),
            ReceiptPreviewMode.preBill =>
              ref
                  .read(printRepositoryProvider)
                  .downloadPreBillPdf(billId: widget.billId),
          });

      final targetDirectory = await getApplicationSupportDirectory();
      final receiptsDirectory = Directory(
        '${targetDirectory.path}${Platform.pathSeparator}receipts',
      );

      if (!await receiptsDirectory.exists()) {
        await receiptsDirectory.create(recursive: true);
      }
      await purgeExpiredExports(receiptsDirectory);

      final file = File(
        '${receiptsDirectory.path}${Platform.pathSeparator}${widget.mode == ReceiptPreviewMode.preBill ? 'pre-bill' : 'receipt'}-bill-${widget.billId}.pdf',
      );

      await file.writeAsBytes(bytes, flush: true);

      if (!mounted) {
        return;
      }

      AppToast.success(
        context,
        widget.mode == ReceiptPreviewMode.preBill
            ? 'PDF pre-bill berhasil disiapkan.'
            : 'PDF struk berhasil disiapkan.',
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
        widget.mode == ReceiptPreviewMode.preBill
            ? 'PDF pre-bill belum dapat disimpan.'
            : 'PDF struk belum dapat disimpan.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isDownloading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SwipeBackWrapper(
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: const AppTopBackButton(),
          title: Text(
            widget.mode == ReceiptPreviewMode.preBill
                ? 'Cetak Pre-Bill'
                : 'Cetak Struk',
          ),
        ),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        border: Border.all(color: const Color(0xFFFFE8A3)),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x1A0D6B3A),
                            blurRadius: 22,
                            offset: Offset(0, 10),
                          ),
                        ],
                      ),
                      child: _buildBody(context),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _isLoading || _isDownloading
                            ? null
                            : _downloadPdf,
                        icon: _isDownloading
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(HeroiconsOutline.arrowDownTray),
                        label: Text(
                          widget.mode == ReceiptPreviewMode.preBill
                              ? 'Unduh PDF Pre-Bill'
                              : 'Unduh PDF',
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed:
                            _isLoading ||
                                _errorMessage != null ||
                                _isPrinting ||
                                _hasPrintedCurrentBatch
                            ? null
                            : _printReceipt,
                        icon: _isPrinting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(HeroiconsOutline.printer),
                        label: Text(
                          _hasPrintedCurrentBatch
                              ? 'Sudah Dikirim'
                              : widget.mode == ReceiptPreviewMode.preBill
                              ? 'Cetak Pre-Bill'
                              : 'Cetak Struk',
                        ),
                      ),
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

  Widget _buildBody(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                HeroiconsOutline.exclamationTriangle,
                size: 32,
                color: Color(0xFF004B36),
              ),
              const SizedBox(height: 14),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: const Color(0xFF004B36),
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: _loadPreview,
                child: const Text('Muat Ulang'),
              ),
            ],
          ),
        ),
      );
    }

    if (_pdfBytes == null || _pdfBytes!.isEmpty) {
      return Center(
        child: Text(
          'File struk belum tersedia.',
          style: Theme.of(
            context,
          ).textTheme.bodyLarge?.copyWith(color: const Color(0xFF004B36)),
        ),
      );
    }

    return SfPdfViewer.memory(
      _pdfBytes!,
      pageLayoutMode: PdfPageLayoutMode.single,
      canShowScrollStatus: true,
      canShowPaginationDialog: true,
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
}
