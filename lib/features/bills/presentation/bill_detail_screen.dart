import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:heroicons_flutter/heroicons_flutter.dart';
import 'package:restopos_mobile/app/session/access_profile.dart';
import 'package:restopos_mobile/app/utils/app_label.dart';
import 'package:restopos_mobile/app/utils/table_display.dart';
import 'package:restopos_mobile/app/session/session_controller.dart';
import 'package:restopos_mobile/app/widgets/app_back_button.dart';
import 'package:restopos_mobile/app/widgets/app_toast.dart';
import 'package:restopos_mobile/app/widgets/swipe_back_wrapper.dart';
import 'package:restopos_mobile/features/bills/data/bills_repository.dart';
import 'package:restopos_mobile/features/payments/data/payments_repository.dart';
import 'package:restopos_mobile/features/settings/data/master_data_repository.dart';
import 'package:restopos_mobile/features/tables/data/tables_repository.dart';

class BillDetailScreen extends ConsumerStatefulWidget {
  const BillDetailScreen({super.key, required this.billId});

  final int billId;

  @override
  ConsumerState<BillDetailScreen> createState() => _BillDetailScreenState();
}

class _BillDetailScreenState extends ConsumerState<BillDetailScreen> {
  bool _isProcessingTransfer = false;
  bool _isProcessingBillAction = false;
  String? _activePrintAction;
  static const _textMuted = Color(0xFF6E776C);
  final ScrollController _scrollController = ScrollController();

  @override
  void didUpdateWidget(covariant BillDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.billId != widget.billId && _scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _refreshDetailSections() async {
    _invalidateBillData();
    await Future.wait([
      ref.refresh(billDetailProvider(widget.billId).future),
      ref.refresh(billChecklistProvider(widget.billId).future),
      ref.refresh(billOrdersProvider(widget.billId).future),
      ref.refresh(billPaymentsProvider(widget.billId).future),
    ]);
  }

  void _invalidateBillData() {
    ref.invalidate(billDetailProvider(widget.billId));
    ref.invalidate(billChecklistProvider(widget.billId));
    ref.invalidate(billOrdersProvider(widget.billId));
    ref.invalidate(billPaymentsProvider(widget.billId));
    ref.invalidate(activeBillsProvider);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.billId <= 0) {
      return SwipeBackWrapper(
        child: Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: false,
            leading: const AppTopBackButton(),
            title: const Text('Detail Tagihan'),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 40, 20, 24),
            children: [
              Text(
                'Detail tagihan tidak dapat dibuka.',
                textAlign: TextAlign.center,
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                'ID tagihan tidak valid.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      );
    }

    final session = ref.watch(sessionControllerProvider).session;
    final accessProfile = AppAccessProfile.fromSession(session);
    final detailState = ref.watch(billDetailProvider(widget.billId));
    final ordersState = ref.watch(billOrdersProvider(widget.billId));
    final paymentsState = ref.watch(billPaymentsProvider(widget.billId));
    final canCreateOrders = accessProfile.canAddOrderToBill;
    final canCreatePayments = accessProfile.canCreatePayment;
    final canTransferTables = accessProfile.hasPermission('bills.transfer');
    final canReopenBills = accessProfile.hasPermission('bills.reopen');
    final canVoidBills = accessProfile.hasPermission('bills.void');
    final canMergeBills = accessProfile.hasPermission('bills.merge');
    final canSplitBills = accessProfile.hasPermission('bills.split');

    return SwipeBackWrapper(
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: const AppTopBackButton(),
          title: const Text('Detail Tagihan'),
        ),
        body: RefreshIndicator(
          onRefresh: _refreshDetailSections,
          child: detailState.when(
            data: (bill) => ListView(
              key: ValueKey('bill-detail-${bill.id}'),
              controller: _scrollController,
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                _HeaderCard(
                  bill: bill,
                  identity: _identity(bill),
                  currency: _currency,
                  canCreateOrders: canCreateOrders,
                  canCreatePayments: canCreatePayments,
                  canTransferTables: canTransferTables,
                  isProcessingTransfer: _isProcessingTransfer,
                  isProcessingBillAction: _isProcessingBillAction,
                  activePrintAction: _activePrintAction,
                  canReopenBills: canReopenBills,
                  canVoidBills: canVoidBills,
                  canMergeBills: canMergeBills,
                  canSplitBills: canSplitBills,
                  onAddOrder: () async {
                    final result = await context.push<bool>(
                      '/bills/${bill.id}/add-order',
                    );
                    if (!mounted) {
                      return;
                    }
                    if (result == true) {
                      await _refreshDetailSections();
                    }
                  },
                  onPayment: () async {
                    final result = await context.push<bool>(
                      '/bills/${bill.id}/payments',
                    );

                    if (result == true) {
                      await _refreshDetailSections();
                    }
                  },
                  onTransfer: () => _showTransferTableSheet(bill),
                  onReopen: () => _reopenBill(bill),
                  onVoid: () => _showVoidBillSheet(bill),
                  onMerge: () => _showMergeBillSheet(bill),
                  onSplit: () => _showSplitBillSheet(bill),
                  onPrintPreBill: () => context.push(
                    '/bills/${bill.id}/receipt-preview?mode=pre-bill',
                  ),
                  onPrintReceipt: () =>
                      context.push('/bills/${bill.id}/receipt-preview'),
                ),
                const SizedBox(height: 18),
                _SectionCard(
                  title: 'Rincian Pembayaran',
                  subtitle:
                      'Lihat total belanja, potongan, dan sisa bayar pada tagihan ini.',
                  icon: HeroiconsOutline.banknotes,
                  child: Column(
                    children: [
                      _SummaryRow(
                        label: 'Subtotal',
                        value: _currency(bill.subtotal),
                      ),
                      _SummaryRow(
                        label: 'Diskon',
                        value: _currency(bill.discountTotal),
                      ),
                      _SummaryRow(
                        label:
                            'Pajak (${_formatTaxRate(bill.taxRatePercent)} %)',
                        value: _currency(bill.taxTotal),
                      ),
                      _SummaryRow(
                        label: 'Layanan',
                        value: _currency(bill.serviceTotal),
                      ),
                      _SummaryRow(
                        label: 'Sudah Dibayar',
                        value: _currency(bill.paidTotal),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 4),
                        child: Divider(height: 1),
                      ),
                      _SummaryRow(
                        label: 'Total Akhir',
                        value: _currency(bill.grandTotal),
                        emphasized: true,
                      ),
                      _SummaryRow(
                        label: 'Sisa Bayar',
                        value: _currency(bill.balanceDue),
                        emphasized: true,
                        highlight: bill.balanceDue > 0,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                _SectionCard(
                  title: 'Item Tagihan',
                  subtitle:
                      '${bill.items.length} item tercatat pada tagihan ini.',
                  icon: HeroiconsOutline.queueList,
                  child: bill.items.isEmpty
                      ? const _EmptySectionState(
                          message: 'Belum ada item pada tagihan ini.',
                        )
                      : _BillItemsByCategory(
                          items: bill.items,
                          currency: _currency,
                        ),
                ),
                const SizedBox(height: 18),
                _SectionCard(
                  title: 'Riwayat Order',
                  icon: HeroiconsOutline.clipboardDocumentList,
                  subtitle:
                      'Daftar pesanan yang sudah dikirim ke dapur atau bar.',
                  child: ordersState.when(
                    data: (orders) => orders.isEmpty
                        ? const _EmptySectionState(
                            message: 'Belum ada pesanan pada tagihan ini.',
                          )
                        : Column(
                            children: orders
                                .map(
                                  (order) => Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: _OrderTile(order: order),
                                  ),
                                )
                                .toList(),
                          ),
                    loading: () => const _InlineSectionLoading(),
                    error: (error, _) => _SectionRetryState(
                      message: 'Data order belum dapat dimuat.',
                      detail: error.toString(),
                      onRetry: () =>
                          ref.invalidate(billOrdersProvider(widget.billId)),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                _SectionCard(
                  title: 'Riwayat Pembayaran',
                  subtitle:
                      'Daftar pembayaran yang sudah tercatat pada tagihan ini.',
                  icon: HeroiconsOutline.clipboardDocumentList,
                  child: paymentsState.when(
                    data: (paymentData) => paymentData.payments.isEmpty
                        ? const _EmptySectionState(
                            message: 'Belum ada pembayaran pada tagihan ini.',
                          )
                        : Column(
                            children: paymentData.payments
                                .map(
                                  (payment) => Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: _PaymentRecordTile(
                                      payment: payment,
                                      currency: _currency,
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                    loading: () => const _InlineSectionLoading(),
                    error: (error, _) => _SectionRetryState(
                      message: 'Data pembayaran belum dapat dimuat.',
                      detail: error.toString(),
                      onRetry: () =>
                          ref.invalidate(billPaymentsProvider(widget.billId)),
                    ),
                  ),
                ),
              ],
            ),
            loading: () => ListView(
              key: ValueKey('bill-detail-loading-${widget.billId}'),
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 40, 20, 24),
              children: const [
                SizedBox(
                  height: 320,
                  child: Center(child: CircularProgressIndicator()),
                ),
              ],
            ),
            error: (error, _) => ListView(
              key: ValueKey('bill-detail-error-${widget.billId}'),
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 40, 20, 24),
              children: [
                Text(
                  'Gagal memuat detail tagihan.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(error.toString(), textAlign: TextAlign.center),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _refreshDetailSections,
                  child: const Text('Coba lagi'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showTransferTableSheet(BillDetail bill) async {
    final tables = await ref.read(tablesListProvider.future);

    if (!mounted) {
      return;
    }

    final availableTables = tables
        .where(
          (table) =>
              table.status == 'AVAILABLE' &&
              !bill.tables.any((linkedTable) => linkedTable.id == table.id) &&
              table.code != bill.tableCode,
        )
        .toList();

    if (availableTables.isEmpty) {
      AppToast.info(context, 'Belum ada meja kosong untuk pindah meja.');
      return;
    }

    final selectedTable = await showModalBottomSheet<TableSummary>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return FractionallySizedBox(
          heightFactor: 0.82,
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Pindah Meja ${bill.billNo}',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Pilih meja tujuan yang masih kosong.',
                    style: Theme.of(
                      context,
                    ).textTheme.bodyMedium?.copyWith(color: _textMuted),
                  ),
                  const SizedBox(height: 18),
                  Expanded(
                    child: ListView.separated(
                      itemCount: availableTables.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final table = availableTables[index];

                        return _TransferTableTile(
                          table: table,
                          onTap: () {
                            Navigator.of(context).pop(table);
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    if (!mounted || selectedTable == null) {
      return;
    }

    await _transferTable(billId: bill.id, table: selectedTable);
  }

  Future<void> _transferTable({
    required int billId,
    required TableSummary table,
  }) async {
    setState(() {
      _isProcessingTransfer = true;
    });

    try {
      await ref
          .read(billsRepositoryProvider)
          .transferBillTable(billId: billId, tableId: table.id);

      _invalidateBillData();
      ref.invalidate(tablesListProvider);

      if (!mounted) {
        return;
      }

      AppToast.success(
        context,
        'Tagihan berhasil dipindahkan ke ${table.code}.',
      );
    } catch (error) {
      if (!mounted) {
        return;
      }

      AppToast.error(context, 'Gagal memindahkan tagihan ke ${table.code}.');
    } finally {
      if (mounted) {
        setState(() {
          _isProcessingTransfer = false;
        });
      }
    }
  }

  Future<void> _reopenBill(BillDetail bill) async {
    setState(() {
      _isProcessingBillAction = true;
    });

    try {
      await ref.read(billsRepositoryProvider).reopenBill(bill.id);
      _invalidateBillData();
      ref.invalidate(tablesListProvider);

      if (!mounted) {
        return;
      }

      AppToast.success(
        context,
        'Tagihan ${bill.billNo} berhasil dibuka kembali.',
      );
    } on DioException catch (error) {
      if (!mounted) {
        return;
      }

      AppToast.error(context, _extractError(error));
    } catch (_) {
      if (!mounted) {
        return;
      }

      AppToast.error(context, 'Gagal membuka kembali tagihan.');
    } finally {
      if (mounted) {
        setState(() {
          _isProcessingBillAction = false;
        });
      }
    }
  }

  Future<void> _showVoidBillSheet(BillDetail bill) async {
    final reason = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return _ModalTextControllerHost(
          initialValues: const [''],
          builder: (context, controllers) {
            final reasonController = controllers.first;
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
              ),
              child: Container(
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
                        'Batalkan Tagihan',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Masukkan alasan pembatalan untuk ${bill.billNo}.',
                        style: Theme.of(
                          context,
                        ).textTheme.bodyMedium?.copyWith(color: _textMuted),
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: reasonController,
                        minLines: 2,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Alasan Pembatalan',
                        ),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: _isProcessingBillAction
                              ? null
                              : () {
                                  final reason = reasonController.text.trim();

                                  if (reason.isEmpty) {
                                    AppToast.info(
                                      context,
                                      'Alasan pembatalan wajib diisi.',
                                    );
                                    return;
                                  }

                                  Navigator.of(sheetContext).pop(reason);
                                },
                          child: const Text('Batalkan Tagihan'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    if (!mounted || reason == null || reason.trim().isEmpty) {
      return;
    }

    await _voidBill(bill: bill, reason: reason.trim());
  }

  Future<void> _voidBill({
    required BillDetail bill,
    required String reason,
  }) async {
    setState(() {
      _isProcessingBillAction = true;
    });

    try {
      await ref
          .read(billsRepositoryProvider)
          .voidBill(billId: bill.id, reason: reason);
      _invalidateBillData();
      ref.invalidate(tablesListProvider);

      if (!mounted) {
        return;
      }

      AppToast.success(context, 'Tagihan ${bill.billNo} berhasil dibatalkan.');
    } on DioException catch (error) {
      if (!mounted) {
        return;
      }

      AppToast.error(context, _extractError(error));
    } catch (_) {
      if (!mounted) {
        return;
      }

      AppToast.error(context, 'Gagal membatalkan tagihan.');
    } finally {
      if (mounted) {
        setState(() {
          _isProcessingBillAction = false;
        });
      }
    }
  }

  Future<void> _showMergeBillSheet(BillDetail bill) async {
    final activeBills = await ref.read(activeBillsProvider.future);

    if (!mounted) {
      return;
    }

    final targetBills = activeBills
        .where(
          (candidate) =>
              candidate.id != bill.id &&
              candidate.status != 'VOID' &&
              candidate.status != 'REFUND' &&
              candidate.status != 'PAID',
        )
        .toList();

    if (targetBills.isEmpty) {
      AppToast.info(context, 'Belum ada tagihan lain untuk digabung.');
      return;
    }

    final targetBill = await showModalBottomSheet<BillSummary>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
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
                  'Gabungkan Tagihan',
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Text(
                  'Pilih tagihan tujuan. Semua item dan pembayaran dari ${bill.billNo} akan dipindahkan ke tagihan tujuan.',
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: _textMuted),
                ),
                const SizedBox(height: 18),
                ...targetBills.map(
                  (target) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _MergeTargetBillTile(
                      bill: target,
                      onTap: () {
                        Navigator.of(sheetContext).pop(target);
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (!mounted || targetBill == null) {
      return;
    }

    await _mergeBill(sourceBill: bill, targetBill: targetBill);
  }

  Future<void> _mergeBill({
    required BillDetail sourceBill,
    required BillSummary targetBill,
  }) async {
    setState(() {
      _isProcessingBillAction = true;
    });

    try {
      final mergedBill = await ref
          .read(billsRepositoryProvider)
          .mergeBill(billId: sourceBill.id, targetBillId: targetBill.id);

      _invalidateBillData();
      ref.invalidate(tablesListProvider);
      ref.invalidate(recentBillsProvider);

      if (!mounted) {
        return;
      }

      AppToast.success(
        context,
        'Tagihan ${sourceBill.billNo} berhasil digabung ke ${targetBill.billNo}.',
      );
      context.go('/bills/${mergedBill.id}');
    } on DioException catch (error) {
      if (!mounted) {
        return;
      }

      AppToast.error(context, _extractError(error));
    } catch (_) {
      if (!mounted) {
        return;
      }

      AppToast.error(context, 'Gagal menggabungkan tagihan.');
    } finally {
      if (mounted) {
        setState(() {
          _isProcessingBillAction = false;
        });
      }
    }
  }

  Future<void> _showSplitBillSheet(BillDetail bill) async {
    final customersFuture = ref
        .read(masterDataRepositoryProvider)
        .fetchCustomers();
    int? selectedCustomerId;

    final result = await showModalBottomSheet<_SplitBillSheetResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return _ModalTextControllerHost(
          initialValues: [
            bill.customerName ?? '',
            bill.guestCount > 0 ? bill.guestCount.toString() : '',
          ],
          builder: (context, controllers) {
            final customerNameController = controllers[0];
            final guestController = controllers[1];
            final selectedItems = <int, int>{};
            return StatefulBuilder(
              builder: (context, setSheetState) {
                return Padding(
                  padding: EdgeInsets.only(
                    bottom: MediaQuery.of(context).viewInsets.bottom,
                  ),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(28),
                      ),
                    ),
                    child: SafeArea(
                      top: false,
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Split Tagihan',
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Pilih item yang ingin dipindahkan ke tagihan baru. Minimal satu item dan tidak boleh semua item.',
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(color: _textMuted),
                            ),
                            const SizedBox(height: 16),
                            FutureBuilder<List<ManageCustomerItem>>(
                              future: customersFuture,
                              builder: (context, snapshot) {
                                final customers =
                                    snapshot.data ??
                                    const <ManageCustomerItem>[];

                                return DropdownButtonFormField<int?>(
                                  initialValue: selectedCustomerId,
                                  decoration: const InputDecoration(
                                    labelText: 'Pelanggan Tagihan Baru',
                                  ),
                                  items: [
                                    const DropdownMenuItem<int?>(
                                      value: null,
                                      child: Text('Ikuti pelanggan saat ini'),
                                    ),
                                    ...customers.map(
                                      (customer) => DropdownMenuItem<int?>(
                                        value: customer.id,
                                        child: Text(customer.name),
                                      ),
                                    ),
                                  ],
                                  onChanged: (value) {
                                    setSheetState(() {
                                      selectedCustomerId = value;
                                      if (value == null) {
                                        return;
                                      }
                                      final selectedCustomer = customers
                                          .where(
                                            (customer) => customer.id == value,
                                          )
                                          .firstOrNull;
                                      if (selectedCustomer != null) {
                                        customerNameController.text =
                                            selectedCustomer.name;
                                      }
                                    });
                                  },
                                );
                              },
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: customerNameController,
                              textInputAction: TextInputAction.next,
                              decoration: const InputDecoration(
                                labelText: 'Nama Pelanggan Tagihan Baru',
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: guestController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Jumlah Tamu Tagihan Baru',
                              ),
                            ),
                            const SizedBox(height: 16),
                            ...bill.items.map(
                              (item) => Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: _SplitBillItemTile(
                                  item: item,
                                  selectedQty: selectedItems[item.id] ?? 0,
                                  currency: _currency,
                                  onQtyChanged: (qty) {
                                    setSheetState(() {
                                      if (qty > 0) {
                                        selectedItems[item.id] = qty;
                                      } else {
                                        selectedItems.remove(item.id);
                                      }
                                    });
                                  },
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton(
                                onPressed: _isProcessingBillAction
                                    ? null
                                    : () async {
                                        if (selectedItems.isEmpty) {
                                          AppToast.info(
                                            context,
                                            'Pilih minimal satu item untuk split tagihan.',
                                          );
                                          return;
                                        }

                                        final moveAllItems = bill.items.every(
                                          (item) =>
                                              (selectedItems[item.id] ?? 0) >=
                                              item.qty,
                                        );

                                        if (moveAllItems) {
                                          AppToast.info(
                                            context,
                                            'Tidak bisa memindahkan semua item dalam split tagihan.',
                                          );
                                          return;
                                        }

                                        Navigator.of(sheetContext).pop(
                                          _SplitBillSheetResult(
                                            items: selectedItems.entries
                                                .map(
                                                  (entry) => SplitBillSelection(
                                                    billItemId: entry.key,
                                                    qty: entry.value,
                                                  ),
                                                )
                                                .toList(),
                                            customerId: selectedCustomerId,
                                            customerName: customerNameController
                                                .text
                                                .trim(),
                                            guestCount: int.tryParse(
                                              guestController.text.trim(),
                                            ),
                                          ),
                                        );
                                      },
                                child: Text(
                                  selectedItems.isEmpty
                                      ? 'Pilih Item Terlebih Dahulu'
                                      : 'Split ${selectedItems.length} Item',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );

    if (!mounted || result == null) {
      return;
    }

    await _splitBill(
      sourceBill: bill,
      items: result.items,
      customerId: result.customerId,
      customerName: result.customerName,
      guestCount: result.guestCount,
    );
  }

  Future<void> _splitBill({
    required BillDetail sourceBill,
    required List<SplitBillSelection> items,
    int? customerId,
    String? customerName,
    int? guestCount,
  }) async {
    setState(() {
      _isProcessingBillAction = true;
    });

    try {
      final newBill = await ref
          .read(billsRepositoryProvider)
          .splitBill(
            billId: sourceBill.id,
            items: items,
            customerId: customerId,
            customerName: customerName,
            guestCount: guestCount,
          );

      _invalidateBillData();
      ref.invalidate(tablesListProvider);
      ref.invalidate(recentBillsProvider);

      if (!mounted) {
        return;
      }

      AppToast.success(
        context,
        'Tagihan baru ${newBill.billNo} berhasil dibuat dari split item.',
      );
      context.go('/bills/${newBill.id}');
    } on DioException catch (error) {
      if (!mounted) {
        return;
      }

      AppToast.error(context, _extractError(error));
    } catch (_) {
      if (!mounted) {
        return;
      }

      AppToast.error(context, 'Gagal memisahkan tagihan.');
    } finally {
      if (mounted) {
        setState(() {
          _isProcessingBillAction = false;
        });
      }
    }
  }

  String _extractError(DioException error) {
    final payload = error.response?.data;

    if (payload is Map<String, dynamic>) {
      final message = payload['message'];
      if (message is String && message.isNotEmpty) {
        return message;
      }
    }

    return 'Gagal memproses permintaan.';
  }

  String _identity(BillDetail bill) {
    final tableLabels = bill.tables.isNotEmpty
        ? bill.tables
              .map(
                (table) => tableDisplayName(name: table.name, code: table.code),
              )
              .join(' + ')
        : tableDisplayName(name: bill.tableName, code: bill.tableCode);
    final parts = <String>[
      formatBillType(bill.billType),
      if (bill.tableCode != null || bill.tables.isNotEmpty) tableLabels,
      if (bill.customerName != null && bill.customerName!.isNotEmpty)
        bill.customerName!,
    ];

    return parts.join(' | ');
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

  String _formatTaxRate(double value) => value
      .toStringAsFixed(2)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '')
      .replaceAll('.', ',');
}

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({
    required this.bill,
    required this.identity,
    required this.currency,
    required this.canCreateOrders,
    required this.canCreatePayments,
    required this.canTransferTables,
    required this.isProcessingTransfer,
    required this.isProcessingBillAction,
    required this.activePrintAction,
    required this.canReopenBills,
    required this.canVoidBills,
    required this.canMergeBills,
    required this.canSplitBills,
    required this.onAddOrder,
    required this.onPayment,
    required this.onTransfer,
    required this.onReopen,
    required this.onVoid,
    required this.onMerge,
    required this.onSplit,
    required this.onPrintPreBill,
    required this.onPrintReceipt,
  });

  final BillDetail bill;
  final String identity;
  final String Function(double value) currency;
  final bool canCreateOrders;
  final bool canCreatePayments;
  final bool canTransferTables;
  final bool isProcessingTransfer;
  final bool isProcessingBillAction;
  final String? activePrintAction;
  final bool canReopenBills;
  final bool canVoidBills;
  final bool canMergeBills;
  final bool canSplitBills;
  final VoidCallback onAddOrder;
  final VoidCallback onPayment;
  final VoidCallback onTransfer;
  final VoidCallback onReopen;
  final VoidCallback onVoid;
  final VoidCallback onMerge;
  final VoidCallback onSplit;
  final VoidCallback onPrintPreBill;
  final VoidCallback onPrintReceipt;

  static const _brandGreen = Color(0xFF0D6B3A);
  static const _brandDeepGreen = Color(0xFF004B36);
  static const _brandCream = Color(0xFFFFF6D8);

  @override
  Widget build(BuildContext context) {
    final isTagihanClosed =
        bill.status == 'PAID' ||
        bill.status == 'VOID' ||
        bill.status == 'REFUND';
    final isPaymentLocked = bill.status == 'VOID' || bill.status == 'REFUND';
    final canShowAddOrder =
        canCreateOrders &&
        (bill.status == 'OPEN' ||
            bill.status == 'ORDERING' ||
            bill.status == 'READY_TO_PAY' ||
            bill.status == 'SERVED');
    final canShowPayment =
        canCreatePayments &&
        !isPaymentLocked &&
        bill.grandTotal > 0 &&
        bill.balanceDue > 0;
    final canShowTransfer =
        canTransferTables &&
        !isTagihanClosed &&
        bill.tableCode != null &&
        (bill.status == 'OPEN' ||
            bill.status == 'ORDERING' ||
            bill.status == 'READY_TO_PAY' ||
            bill.status == 'PARTIALLY_PAID');
    final isFullyPaid =
        bill.status == 'PAID' || (bill.grandTotal > 0 && bill.balanceDue <= 0);
    final canPrintReceipt = bill.paidTotal > 0;
    final canPrintPreBill = bill.items.isNotEmpty && !isFullyPaid;
    final canShowReopen = canReopenBills && isTagihanClosed;
    final canShowVoid =
        canVoidBills &&
        bill.status != 'VOID' &&
        bill.status != 'REFUND' &&
        bill.paidTotal <= 0;
    final canShowMerge =
        canMergeBills && !isTagihanClosed && bill.status != 'CANCELLED';
    final canShowSplit =
        canSplitBills &&
        !isTagihanClosed &&
        bill.status != 'CANCELLED' &&
        bill.items.length > 1 &&
        bill.paidTotal <= 0;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_brandGreen, _brandDeepGreen],
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: _brandDeepGreen.withValues(alpha: 0.16),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _StatusBadge(status: bill.status),
          const SizedBox(height: 14),
          Text(
            bill.billNo,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            identity,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: _brandCream.withValues(alpha: 0.96),
              height: 1.5,
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _HeaderMiniInfo(
                  icon: HeroiconsOutline.userGroup,
                  label: 'Jumlah Tamu',
                  value: '${bill.guestCount} tamu',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _HeaderMiniInfo(
                  icon: HeroiconsOutline.homeModern,
                  label: 'Tipe Layanan',
                  value: formatBillType(bill.billType),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _HeaderMetric(
                  label: 'Total Tagihan',
                  value: currency(bill.grandTotal),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _HeaderMetric(
                  label: 'Sisa Bayar',
                  value: currency(bill.balanceDue),
                  emphasize: bill.balanceDue > 0,
                ),
              ),
            ],
          ),
          if (canShowAddOrder ||
              canShowPayment ||
              canShowTransfer ||
              canShowReopen ||
              canShowVoid ||
              canShowMerge ||
              canShowSplit ||
              canPrintPreBill ||
              canPrintReceipt) ...[
            const SizedBox(height: 16),
            Column(
              children: [
                if (canShowAddOrder)
                  _ActionButtonCard(
                    label: 'Tambah Pesanan',
                    subtitle: 'Tambahkan item baru ke tagihan ini',
                    icon: HeroiconsOutline.plus,
                    kind: _ActionKind.primary,
                    onTap: onAddOrder,
                  ),
                if (canShowPayment) ...[
                  const SizedBox(height: 10),
                  _ActionButtonCard(
                    label: 'Pembayaran',
                    subtitle: 'Catat pembayaran untuk tagihan ini',
                    icon: HeroiconsOutline.banknotes,
                    kind: _ActionKind.secondary,
                    onTap: onPayment,
                  ),
                ],
                if (canShowTransfer) ...[
                  const SizedBox(height: 10),
                  _ActionButtonCard(
                    label: 'Transfer Meja',
                    subtitle:
                        'Pindahkan tagihan ini ke meja lain yang tersedia',
                    icon: isProcessingTransfer
                        ? null
                        : HeroiconsOutline.arrowsRightLeft,
                    kind: _ActionKind.outline,
                    trailing: isProcessingTransfer
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : null,
                    onTap: isProcessingTransfer ? null : onTransfer,
                  ),
                ],
                if (canShowReopen) ...[
                  const SizedBox(height: 10),
                  _ActionButtonCard(
                    label: 'Buka Kembali',
                    subtitle: 'Aktifkan lagi tagihan ini untuk dilanjutkan',
                    icon: isProcessingBillAction
                        ? null
                        : HeroiconsOutline.arrowPath,
                    kind: _ActionKind.secondary,
                    trailing: isProcessingBillAction
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : null,
                    onTap: isProcessingBillAction ? null : onReopen,
                  ),
                ],
                if (canShowVoid) ...[
                  const SizedBox(height: 10),
                  _ActionButtonCard(
                    label: 'Batalkan Tagihan',
                    subtitle: 'Batalkan tagihan ini sebelum ada pembayaran',
                    icon: isProcessingBillAction
                        ? null
                        : HeroiconsOutline.noSymbol,
                    kind: _ActionKind.outline,
                    trailing: isProcessingBillAction
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : null,
                    onTap: isProcessingBillAction ? null : onVoid,
                  ),
                ],
                if (canShowMerge) ...[
                  const SizedBox(height: 10),
                  _ActionButtonCard(
                    label: 'Gabungkan Tagihan',
                    subtitle: 'Pindahkan item ke tagihan lain',
                    icon: isProcessingBillAction
                        ? null
                        : HeroiconsOutline.arrowsRightLeft,
                    kind: _ActionKind.secondary,
                    trailing: isProcessingBillAction
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : null,
                    onTap: isProcessingBillAction ? null : onMerge,
                  ),
                ],
                if (canShowSplit) ...[
                  const SizedBox(height: 10),
                  _ActionButtonCard(
                    label: 'Pisah Tagihan',
                    subtitle: 'Pindahkan sebagian item ke tagihan baru',
                    icon: isProcessingBillAction
                        ? null
                        : HeroiconsOutline.rectangleStack,
                    kind: _ActionKind.outline,
                    trailing: isProcessingBillAction
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : null,
                    onTap: isProcessingBillAction ? null : onSplit,
                  ),
                ],
                if (canPrintPreBill) ...[
                  const SizedBox(height: 10),
                  _ActionButtonCard(
                    label: 'Cetak Pre-Bill',
                    subtitle: 'Cetak pesanan sementara untuk dapur atau bar',
                    icon: HeroiconsOutline.printer,
                    kind: _ActionKind.secondary,
                    onTap: onPrintPreBill,
                  ),
                  const SizedBox(height: 10),
                ],
                if (canPrintReceipt) ...[
                  const SizedBox(height: 10),
                  _ActionButtonCard(
                    label: 'Cetak Struk',
                    subtitle: 'Cetak atau unduh struk pembayaran',
                    icon: HeroiconsOutline.printer,
                    kind: _ActionKind.secondary,
                    onTap: onPrintReceipt,
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _TransferTableTile extends StatelessWidget {
  const _TransferTableTile({required this.table, required this.onTap});

  final TableSummary table;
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
                child: const Icon(
                  HeroiconsOutline.homeModern,
                  color: _brandGreen,
                ),
              ),
              const SizedBox(width: 14),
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
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      tableCapacityLabel(table.capacity),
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

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.child,
    this.subtitle,
    this.icon,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final Widget child;

  static const _outline = Color(0xFFFFE8A3);
  static const _brandGreen = Color(0xFF0D6B3A);
  static const _textMuted = Color(0xFF6E776C);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _outline),
        boxShadow: [
          BoxShadow(
            color: _brandGreen.withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: _brandGreen.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, color: _brandGreen, size: 20),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: _brandGreen,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: Theme.of(
                          context,
                        ).textTheme.bodySmall?.copyWith(color: _textMuted),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class _InlineSectionLoading extends StatelessWidget {
  const _InlineSectionLoading();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 18),
      child: Center(child: CircularProgressIndicator()),
    );
  }
}

class _SectionRetryState extends StatelessWidget {
  const _SectionRetryState({
    required this.message,
    required this.detail,
    required this.onRetry,
  });

  final String message;
  final String detail;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFCF1),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: const Color(0xFF0D6B3A),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            detail,
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: const Color(0xFF6E776C)),
          ),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: onRetry, child: const Text('Muat ulang')),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final String status;

  static const _brandGold = Color(0xFFE3B51C);
  static const _brandCream = Color(0xFFFFF6D8);
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: _brandCream.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: _brandGold.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
              color: _brandGold,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            'Status ${formatBillStatus(status)}',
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

// ignore: unused_element
class _ChecklistItemTile extends StatelessWidget {
  const _ChecklistItemTile({required this.item});

  final BillChecklistItem item;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFCF1),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFFFE8A3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.menuName?.isNotEmpty == true
                          ? item.menuName!
                          : 'Item',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: const Color(0xFF0D6B3A),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${item.qty} item • ${formatStationType(item.stationType)} • ${item.orderNo}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: const Color(0xFF6E776C),
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              _InlineBadge(label: formatOrderStatus(item.status)),
            ],
          ),
          if (item.notes != null && item.notes!.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              item.notes!,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: const Color(0xFF6E776C),
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _HeaderMiniInfo extends StatelessWidget {
  const _HeaderMiniInfo({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  static const _brandCream = Color(0xFFFFF6D8);

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 98),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 18),
          const SizedBox(height: 14),
          Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: _brandCream),
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.topLeft,
            child: Text(
              value,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                height: 1.25,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderMetric extends StatelessWidget {
  const _HeaderMetric({
    required this.label,
    required this.value,
    this.emphasize = false,
  });

  final String label;
  final String value;
  final bool emphasize;

  static const _brandCream = Color(0xFFFFF6D8);
  static const _brandGold = Color(0xFFE3B51C);

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 98),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: _brandCream),
          ),
          const SizedBox(height: 14),
          Align(
            alignment: Alignment.topLeft,
            child: Text(
              value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: emphasize ? _brandGold : Colors.white,
                fontWeight: FontWeight.w800,
                height: 1.1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum _ActionKind { primary, secondary, outline }

class _ActionButtonCard extends StatelessWidget {
  const _ActionButtonCard({
    required this.label,
    required this.subtitle,
    required this.kind,
    this.icon,
    this.trailing,
    this.onTap,
  });

  final String label;
  final String subtitle;
  final _ActionKind kind;
  final IconData? icon;
  final Widget? trailing;
  final VoidCallback? onTap;

  static const _brandDeepGreen = Color(0xFF004B36);
  static const _brandGold = Color(0xFFE3B51C);
  static const _brandCream = Color(0xFFFFF6D8);

  @override
  Widget build(BuildContext context) {
    final foreground = switch (kind) {
      _ActionKind.primary => _brandDeepGreen,
      _ActionKind.secondary => Colors.white,
      _ActionKind.outline => _brandCream,
    };
    final subtitleColor = switch (kind) {
      _ActionKind.primary => _brandDeepGreen.withValues(alpha: 0.78),
      _ActionKind.secondary => Colors.white.withValues(alpha: 0.78),
      _ActionKind.outline => _brandCream.withValues(alpha: 0.82),
    };
    final decoration = switch (kind) {
      _ActionKind.primary => BoxDecoration(
        color: _brandGold,
        borderRadius: BorderRadius.circular(20),
      ),
      _ActionKind.secondary => BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      _ActionKind.outline => BoxDecoration(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _brandGold.withValues(alpha: 0.7)),
      ),
    };

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.all(14),
          decoration: decoration,
          child: Row(
            children: [
              if (icon != null)
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: kind == _ActionKind.primary
                        ? Colors.white.withValues(alpha: 0.3)
                        : Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, color: foreground, size: 20),
                )
              else if (trailing != null)
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Center(child: trailing),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: foreground,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: subtitleColor,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(HeroiconsOutline.chevronRight, color: foreground, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.emphasized = false,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool emphasized;
  final bool highlight;

  static const _brandDeepGreen = Color(0xFF004B36);
  static const _brandGold = Color(0xFFE3B51C);
  static const _textMuted = Color(0xFF6E776C);

  @override
  Widget build(BuildContext context) {
    final labelStyle = emphasized
        ? Theme.of(context).textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w800,
            color: _brandDeepGreen,
          )
        : Theme.of(context).textTheme.bodyMedium?.copyWith(color: _textMuted);

    final valueStyle = emphasized
        ? Theme.of(context).textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w800,
            color: highlight ? _brandGold : _brandDeepGreen,
          )
        : Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: _brandDeepGreen,
            fontWeight: FontWeight.w700,
          );

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Expanded(child: Text(label, style: labelStyle)),
          const SizedBox(width: 12),
          Text(value, style: valueStyle),
        ],
      ),
    );
  }
}

class _BillItemTile extends StatelessWidget {
  const _BillItemTile({required this.item, required this.currency});

  final BillItemDetail item;
  final String Function(double value) currency;

  static const _brandGreen = Color(0xFF0D6B3A);
  static const _brandCream = Color(0xFFFFF6D8);
  static const _textMuted = Color(0xFF6E776C);

  @override
  Widget build(BuildContext context) {
    final parts = _BillMenuLabelParts.fromMenuName(item.menuName);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFCF1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _brandCream),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      parts.title,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: _brandGreen,
                      ),
                    ),
                    if (parts.variant != null) ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEAF7EF),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          parts.variant!,
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(
                                color: _brandGreen,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                currency(item.lineTotal),
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: _brandGreen,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${item.qty} x ${currency(item.unitPrice)}',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: _textMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (item.notes != null && item.notes!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                item.notes!,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: _brandGreen),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _BillItemsByCategory extends StatelessWidget {
  const _BillItemsByCategory({required this.items, required this.currency});

  final List<BillItemDetail> items;
  final String Function(double value) currency;

  @override
  Widget build(BuildContext context) {
    final groupedItems = <String, List<BillItemDetail>>{};

    for (final item in items) {
      final category = item.categoryName.trim().isEmpty
          ? _fallbackCategory(item.stationType)
          : item.categoryName.trim();
      groupedItems.putIfAbsent(category, () => <BillItemDetail>[]).add(item);
    }

    final sections = groupedItems.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));

    return Column(
      children: sections.map((section) {
        final subtotal = section.value.fold<double>(
          0,
          (sum, item) => sum + item.lineTotal,
        );

        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFCF1),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFFFE8A3)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        section.key,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF004B36),
                        ),
                      ),
                    ),
                    Text(
                      '${section.value.length} item',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: const Color(0xFF6E776C),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Subtotal ${currency(subtotal)}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: const Color(0xFF6E776C),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                ...section.value.map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _BillItemTile(item: item, currency: currency),
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  String _fallbackCategory(String stationType) {
    switch (stationType.toUpperCase()) {
      case 'KITCHEN':
        return 'Makanan';
      case 'BAR':
        return 'Minuman';
      default:
        return 'Lainnya';
    }
  }
}

class _BillMenuLabelParts {
  const _BillMenuLabelParts({required this.title, required this.variant});

  final String title;
  final String? variant;

  factory _BillMenuLabelParts.fromMenuName(String rawName) {
    final parts = rawName
        .split(' - ')
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toList();

    if (parts.length < 2) {
      return _BillMenuLabelParts(title: rawName, variant: null);
    }

    return _BillMenuLabelParts(
      title: parts.first,
      variant: parts.sublist(1).join(' - '),
    );
  }
}

class _SplitBillItemTile extends StatelessWidget {
  const _SplitBillItemTile({
    required this.item,
    required this.selectedQty,
    required this.currency,
    required this.onQtyChanged,
  });

  final BillItemDetail item;
  final int selectedQty;
  final String Function(double value) currency;
  final ValueChanged<int> onQtyChanged;

  @override
  Widget build(BuildContext context) {
    final isSelected = selectedQty > 0;
    final parts = _BillMenuLabelParts.fromMenuName(item.menuName);

    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => onQtyChanged(isSelected ? 0 : 1),
      child: Ink(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0x140D6B3A) : const Color(0xFFFFFCF1),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isSelected
                ? const Color(0xFF0D6B3A)
                : const Color(0xFFFFE8A3),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        parts.title,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF0D6B3A),
                        ),
                      ),
                      if (parts.variant != null) ...[
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEAF7EF),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            parts.variant!,
                            style: Theme.of(context).textTheme.labelMedium
                                ?.copyWith(
                                  color: const Color(0xFF0D6B3A),
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 4),
                      Text(
                        'Tersedia ${item.qty} x ${currency(item.unitPrice)}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: const Color(0xFF6E776C),
                        ),
                      ),
                      if (item.notes != null &&
                          item.notes!.trim().isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          item.notes!,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: const Color(0xFF6E776C),
                                fontStyle: FontStyle.italic,
                              ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  currency(item.lineTotal),
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: const Color(0xFF004B36),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _SplitQtyButton(
                  icon: HeroiconsOutline.minus,
                  onTap: selectedQty > 0
                      ? () => onQtyChanged(selectedQty - 1)
                      : null,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 10,
                      horizontal: 12,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? const Color(0xFFEAF7EF)
                          : Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isSelected
                            ? const Color(0xFF0D6B3A)
                            : const Color(0xFFFFE8A3),
                      ),
                    ),
                    child: Text(
                      selectedQty > 0
                          ? 'Dipindah $selectedQty'
                          : 'Belum dipilih',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: const Color(0xFF004B36),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                _SplitQtyButton(
                  icon: HeroiconsOutline.plus,
                  onTap: selectedQty < item.qty
                      ? () => onQtyChanged(selectedQty + 1)
                      : null,
                ),
              ],
            ),
            if (selectedQty > 0) ...[
              const SizedBox(height: 8),
              Text(
                'Nilai pindah ${currency(item.unitPrice * selectedQty)}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: const Color(0xFF6E776C),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SplitQtyButton extends StatelessWidget {
  const _SplitQtyButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Ink(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: onTap == null
              ? const Color(0xFFF3F1E6)
              : const Color(0xFFEAF7EF),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: onTap == null
                ? const Color(0xFFE6DFC5)
                : const Color(0xFFB9E7C9),
          ),
        ),
        child: Icon(
          icon,
          size: 18,
          color: onTap == null
              ? const Color(0xFF9AA49B)
              : const Color(0xFF0D6B3A),
        ),
      ),
    );
  }
}

class _MergeTargetBillTile extends StatelessWidget {
  const _MergeTargetBillTile({required this.bill, required this.onTap});

  final BillSummary bill;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final parts = <String>[
      formatBillType(bill.billType),
      if (bill.tableCode != null || bill.tableName != null)
        tableDisplayName(name: bill.tableName, code: bill.tableCode),
      if (bill.customerName != null && bill.customerName!.isNotEmpty)
        bill.customerName!,
    ];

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
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: const Color(0x140D6B3A),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(
                  HeroiconsOutline.receiptPercent,
                  color: Color(0xFF0D6B3A),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      bill.billNo,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF004B36),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      parts.join(' | '),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: const Color(0xFF6E776C),
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    _formatBillCurrency(bill.grandTotal),
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: const Color(0xFF0D6B3A),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Icon(
                    HeroiconsOutline.chevronRight,
                    color: Color(0xFF0D6B3A),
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

class _OrderTile extends StatelessWidget {
  const _OrderTile({required this.order});

  final OrderDetail order;

  static const _brandGreen = Color(0xFF0D6B3A);
  static const _brandCream = Color(0xFFFFF6D8);
  static const _textMuted = Color(0xFF6E776C);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFCF1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _brandCream),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  order.orderNo,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: _brandGreen,
                    height: 1.3,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              _InlineBadge(label: formatOrderStatus(order.status)),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Sumber ${order.source == 'POS' ? 'Kasir' : order.source}',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: _textMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          ...order.items.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        formatStationType(item.stationType),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: _brandGreen,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      '${item.qty} item',
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(color: _textMuted),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      formatOrderStatus(item.status),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: _brandGreen,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PaymentRecordTile extends StatelessWidget {
  const _PaymentRecordTile({required this.payment, required this.currency});

  final PaymentRecord payment;
  final String Function(double value) currency;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFCF1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFFFF6D8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      payment.paymentNo,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF0D6B3A),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      formatPaymentMethod(payment.paymentMethod),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: const Color(0xFF6E776C),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              _InlineBadge(label: formatPaymentStatus(payment.status)),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            currency(payment.amount),
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: const Color(0xFF0D6B3A),
              fontWeight: FontWeight.w800,
            ),
          ),
          if (payment.referenceNo != null &&
              payment.referenceNo!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                'Referensi: ${payment.referenceNo}',
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: const Color(0xFF0D6B3A)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _InlineBadge extends StatelessWidget {
  const _InlineBadge({required this.label});

  final String label;

  static const _brandGreen = Color(0xFF0D6B3A);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: _brandGreen.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: _brandGreen,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _ModalTextControllerHost extends StatefulWidget {
  const _ModalTextControllerHost({
    required this.initialValues,
    required this.builder,
  });

  final List<String> initialValues;
  final Widget Function(
    BuildContext context,
    List<TextEditingController> controllers,
  )
  builder;

  @override
  State<_ModalTextControllerHost> createState() =>
      _ModalTextControllerHostState();
}

class _ModalTextControllerHostState extends State<_ModalTextControllerHost> {
  late final List<TextEditingController> _controllers;

  @override
  void initState() {
    super.initState();
    _controllers = widget.initialValues
        .map((value) => TextEditingController(text: value))
        .toList(growable: false);
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _controllers);
}

class _SplitBillSheetResult {
  const _SplitBillSheetResult({
    required this.items,
    this.customerId,
    this.customerName,
    this.guestCount,
  });

  final List<SplitBillSelection> items;
  final int? customerId;
  final String? customerName;
  final int? guestCount;
}

String _formatBillCurrency(double value) {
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

class _EmptySectionState extends StatelessWidget {
  const _EmptySectionState({required this.message});

  final String message;

  static const _brandGreen = Color(0xFF0D6B3A);
  static const _textMuted = Color(0xFF6E776C);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFCF1),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Icon(
            HeroiconsOutline.inbox,
            color: _brandGreen.withValues(alpha: 0.7),
            size: 28,
          ),
          const SizedBox(height: 10),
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
