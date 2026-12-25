import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:heroicons_flutter/heroicons_flutter.dart';
import 'package:restopos_mobile/app/session/access_profile.dart';
import 'package:restopos_mobile/app/session/session_controller.dart';
import 'package:restopos_mobile/app/utils/app_label.dart';
import 'package:restopos_mobile/app/utils/indonesian_number.dart';
import 'package:restopos_mobile/app/utils/table_display.dart';
import 'package:restopos_mobile/app/widgets/app_toast.dart';
import 'package:restopos_mobile/app/widgets/swipe_back_wrapper.dart';
import 'package:restopos_mobile/features/bills/data/bills_repository.dart';
import 'package:restopos_mobile/features/payments/data/payments_repository.dart';

class PaymentScreen extends ConsumerStatefulWidget {
  const PaymentScreen({super.key, required this.billId});

  final int billId;

  @override
  ConsumerState<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends ConsumerState<PaymentScreen> {
  static const _brandGreen = Color(0xFF0D6B3A);
  static const _brandDeepGreen = Color(0xFF004B36);
  static const _brandCream = Color(0xFFFFF6D8);
  static const _outline = Color(0xFFFFE8A3);

  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _referenceController = TextEditingController();

  String _selectedMethod = PaymentsRepository.paymentMethods.first;
  bool _isSubmitting = false;
  bool _isClosing = false;
  bool _isUpdatingDiscount = false;
  bool _hasChanges = false;
  double? _lastSuggestedBalanceDue;

  @override
  void dispose() {
    _amountController.dispose();
    _referenceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionControllerProvider).session;
    final accessProfile = AppAccessProfile.fromSession(session);
    final billState = ref.watch(billDetailProvider(widget.billId));
    final paymentsState = ref.watch(billPaymentsProvider(widget.billId));
    final discountsState = ref.watch(billDiscountsProvider(widget.billId));

    return SwipeBackWrapper(
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) {
            return;
          }

          _handleBackNavigation();
        },
        child: Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: false,
            leading: _PaymentBackButton(onPressed: _handleBackNavigation),
            title: const Text('Pembayaran Tagihan'),
          ),
          body: RefreshIndicator(
            onRefresh: _refreshAll,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                billState.when(
                  data: (bill) => _buildHeader(context, bill),
                  loading: () => const _LoadingCard(),
                  error: (error, _) => _ErrorCard(
                    message: 'Gagal memuat data tagihan.',
                    detail: error.toString(),
                    onRetry: _refreshAll,
                  ),
                ),
                const SizedBox(height: 18),
                discountsState.when(
                  data: (discountData) => _buildDiscountSection(
                    context,
                    discountData,
                    accessProfile,
                  ),
                  loading: () => const _LoadingCard(),
                  error: (error, _) => _ErrorCard(
                    message: 'Gagal memuat diskon.',
                    detail: error.toString(),
                    onRetry: _refreshAll,
                  ),
                ),
                const SizedBox(height: 18),
                paymentsState.when(
                  data: (paymentData) =>
                      _buildPaymentForm(context, paymentData, accessProfile),
                  loading: () => const _LoadingCard(),
                  error: (error, _) => _ErrorCard(
                    message: 'Gagal memuat data pembayaran.',
                    detail: error.toString(),
                    onRetry: _refreshAll,
                  ),
                ),
                const SizedBox(height: 18),
                paymentsState.when(
                  data: (paymentData) =>
                      _buildPaymentHistory(context, paymentData, accessProfile),
                  loading: () => const SizedBox.shrink(),
                  error: (_, _) => const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDiscountSection(
    BuildContext context,
    BillDiscountsData data,
    AppAccessProfile accessProfile,
  ) {
    final canManage =
        accessProfile.hasPermission('bills.manage') &&
        !data.summary.isPaid &&
        data.summary.subtotal > 0;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF3C4),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  HeroiconsOutline.receiptPercent,
                  color: _brandGreen,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Diskon dan Potongan',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '${_currency(data.summary.subtotal)} sebelum potongan',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              if (canManage)
                FilledButton.tonalIcon(
                  onPressed: _isUpdatingDiscount
                      ? null
                      : () => _showAddDiscountSheet(data.summary),
                  icon: const Icon(HeroiconsOutline.plus, size: 17),
                  label: const Text('Tambah'),
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (data.discounts.isEmpty)
            Text(
              'Belum ada diskon pada tagihan ini.',
              style: Theme.of(context).textTheme.bodyMedium,
            )
          else
            ...data.discounts.map(
              (discount) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _DiscountTile(
                  discount: discount,
                  canRemove: canManage,
                  onRemove: () => _showRemoveDiscountDialog(discount),
                ),
              ),
            ),
          if (data.summary.discountTotal > 0) ...[
            const Divider(height: 24),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Total potongan',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                Text(
                  '- ${_currency(data.summary.discountTotal)}',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: _brandGreen,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ],
          if (data.summary.taxTotal > 0) ...[
            const Divider(height: 24),
            Row(
              children: [
                const Expanded(child: Text('Pajak')),
                Text(_currency(data.summary.taxTotal)),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context, BillDetail bill) {
    return Container(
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
            bill.billNo,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _identity(bill),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: _brandCream.withValues(alpha: 0.94),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _HeaderMetric(
                  label: 'Total Akhir',
                  value: _currency(bill.grandTotal),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _HeaderMetric(
                  label: 'Sisa Bayar',
                  value: _currency(bill.balanceDue),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentForm(
    BuildContext context,
    BillPaymentsData paymentData,
    AppAccessProfile accessProfile,
  ) {
    final summary = paymentData.summary;
    final canClose = summary.balanceDue <= 0 && summary.grandTotal > 0;
    final needsReference = _selectedMethod != 'CASH';
    final canRefund = accessProfile.hasPermission('bills.refund');
    final canSplit = accessProfile.canCreatePayment && summary.balanceDue > 0;

    _syncSuggestedPaymentAmount(summary.balanceDue);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Catat Pembayaran',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(
            canClose
                ? 'Pembayaran sudah lunas. Tutup tagihan jika transaksi di meja ini sudah selesai.'
                : 'Masukkan nominal yang dibayar pelanggan. Nominal tidak boleh melebihi sisa tagihan.',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(height: 1.45),
          ),
          const SizedBox(height: 18),
          _SummaryPillRow(summary: summary),
          if (summary.advancePayment.isApplicable) ...[
            const SizedBox(height: 14),
            _AdvancePaymentCard(data: summary.advancePayment),
          ],
          const SizedBox(height: 18),
          Form(
            key: _formKey,
            child: Column(
              children: [
                TextFormField(
                  controller: _amountController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [IndonesianNumberInputFormatter()],
                  decoration: InputDecoration(
                    labelText: 'Nominal Bayar',
                    prefixText: 'Rp ',
                    suffixIcon: TextButton(
                      onPressed: summary.balanceDue > 0
                          ? () {
                              _setSuggestedPaymentAmount(summary.balanceDue);
                            }
                          : null,
                      child: const Text('Bayar penuh'),
                    ),
                  ),
                  validator: (value) {
                    final amount = _parseCurrencyInput(value);

                    if (amount <= 0) {
                      return 'Nominal pembayaran wajib diisi.';
                    }

                    return null;
                  },
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: _selectedMethod,
                  decoration: const InputDecoration(
                    labelText: 'Metode Pembayaran',
                  ),
                  items: PaymentsRepository.paymentMethods
                      .map(
                        (method) => DropdownMenuItem<String>(
                          value: method,
                          child: Text(_labelForMethod(method)),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value == null) {
                      return;
                    }

                    setState(() {
                      _selectedMethod = value;
                    });
                  },
                ),
                if (needsReference) ...[
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _referenceController,
                    decoration: const InputDecoration(
                      labelText: 'Nomor Referensi',
                      hintText: 'Contoh: QRIS-20260708-001',
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: (summary.balanceDue <= 0 || _isSubmitting)
                            ? null
                            : () => _submitPayment(summary),
                        icon: _isSubmitting
                            ? const SizedBox(
                                height: 18,
                                width: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(HeroiconsOutline.banknotes),
                        label: Text(
                          _isSubmitting
                              ? 'Memproses...'
                              : summary.advancePayment.isApplicable &&
                                    _parseCurrencyInput(
                                          _amountController.text,
                                        ) <
                                        summary.balanceDue
                              ? 'Simpan DP'
                              : 'Simpan Pembayaran',
                        ),
                      ),
                    ),
                  ],
                ),
                if (canClose) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _isClosing ? null : _closeBill,
                          icon: _isClosing
                              ? const SizedBox(
                                  height: 18,
                                  width: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(HeroiconsOutline.checkBadge),
                          label: Text(
                            _isClosing ? 'Menutup tagihan...' : 'Tutup Tagihan',
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                if (canSplit || canRefund) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      if (canSplit)
                        OutlinedButton.icon(
                          onPressed: _isSubmitting
                              ? null
                              : () => _showSplitPaymentSheet(summary),
                          icon: const Icon(HeroiconsOutline.rectangleStack),
                          label: const Text('Pisah Pembayaran'),
                        ),
                      if (canRefund)
                        OutlinedButton.icon(
                          onPressed: summary.netPaidTotal <= 0 || _isSubmitting
                              ? null
                              : () => _showRefundSheet(summary),
                          icon: const Icon(HeroiconsOutline.arrowUturnLeft),
                          label: const Text('Refund'),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentHistory(
    BuildContext context,
    BillPaymentsData paymentData,
    AppAccessProfile accessProfile,
  ) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Riwayat Pembayaran',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 14),
          if (paymentData.payments.isEmpty)
            const Text('Belum ada pembayaran yang tercatat untuk tagihan ini.'),
          ...paymentData.payments.map(
            (payment) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _PaymentHistoryTile(
                payment: payment,
                canVoid:
                    accessProfile.hasPermission('payments.void') &&
                    payment.status == 'PAID',
                onVoid: () => _showVoidPaymentSheet(payment),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _submitPayment(PaymentSummaryData summary) async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final amount = _parseCurrencyInput(_amountController.text);

    if (amount > summary.balanceDue) {
      AppToast.info(context, 'Nominal melebihi sisa tagihan.');
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      final paymentType = summary.advancePayment.isApplicable
          ? (amount < summary.balanceDue ? 'DEPOSIT' : 'SETTLEMENT')
          : 'REGULAR';
      await ref
          .read(paymentsRepositoryProvider)
          .createPayment(
            billId: widget.billId,
            paymentMethod: _selectedMethod,
            amount: amount,
            referenceNo: _referenceController.text.trim(),
            paymentType: paymentType,
          );

      _amountController.clear();
      _lastSuggestedBalanceDue = null;
      _referenceController.clear();
      await _refreshAll();
      _hasChanges = true;

      if (!mounted) {
        return;
      }

      AppToast.success(
        context,
        paymentType == 'DEPOSIT'
            ? 'DP berhasil dicatat.'
            : 'Pembayaran berhasil disimpan.',
      );
    } on DioException catch (error) {
      if (!mounted) {
        return;
      }

      AppToast.error(context, _extractError(error));
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  Future<void> _closeBill() async {
    setState(() {
      _isClosing = true;
    });

    try {
      await ref.read(paymentsRepositoryProvider).closeBill(widget.billId);
      _hasChanges = true;
      await _refreshAll();

      if (!mounted) {
        return;
      }

      AppToast.success(context, 'Tagihan berhasil ditutup.');
      context.go('/bills/${widget.billId}/receipt-preview?auto_print=1');
    } on DioException catch (error) {
      if (!mounted) {
        return;
      }

      AppToast.error(context, _extractError(error));
    } finally {
      if (mounted) {
        setState(() {
          _isClosing = false;
        });
      }
    }
  }

  Future<void> _submitSplitPayments(List<SplitPaymentInput> payments) async {
    setState(() {
      _isSubmitting = true;
    });

    try {
      await ref
          .read(paymentsRepositoryProvider)
          .createSplitPayments(billId: widget.billId, payments: payments);
      await _refreshAll();
      _hasChanges = true;

      if (!mounted) {
        return;
      }

      AppToast.success(context, 'Split payment berhasil disimpan.');
    } on DioException catch (error) {
      if (!mounted) {
        return;
      }

      AppToast.error(context, _extractError(error));
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  Future<void> _submitRefund({
    required double amount,
    required String reason,
    required String paymentMethod,
    String? referenceNo,
  }) async {
    setState(() {
      _isSubmitting = true;
    });

    try {
      await ref
          .read(paymentsRepositoryProvider)
          .refundBill(
            billId: widget.billId,
            paymentMethod: paymentMethod,
            reason: reason,
            amount: amount,
            referenceNo: referenceNo,
          );
      await _refreshAll();
      _hasChanges = true;

      if (!mounted) {
        return;
      }

      AppToast.success(context, 'Refund berhasil diproses.');
    } on DioException catch (error) {
      if (!mounted) {
        return;
      }

      AppToast.error(context, _extractError(error));
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  Future<void> _submitVoidPayment({
    required int paymentId,
    required String reason,
  }) async {
    setState(() {
      _isSubmitting = true;
    });

    try {
      await ref
          .read(paymentsRepositoryProvider)
          .voidPayment(paymentId: paymentId, reason: reason);
      await _refreshAll();
      _hasChanges = true;

      if (!mounted) {
        return;
      }

      AppToast.success(context, 'Pembayaran berhasil di-void.');
    } on DioException catch (error) {
      if (!mounted) {
        return;
      }

      AppToast.error(context, _extractError(error));
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  Future<void> _refreshAll() async {
    ref.invalidate(billDetailProvider(widget.billId));
    ref.invalidate(billPaymentsProvider(widget.billId));
    ref.invalidate(billDiscountsProvider(widget.billId));
    ref.invalidate(activeBillsProvider);

    await Future.wait([
      ref.refresh(billDetailProvider(widget.billId).future),
      ref.refresh(billPaymentsProvider(widget.billId).future),
      ref.refresh(billDiscountsProvider(widget.billId).future),
      ref.refresh(activeBillsProvider.future),
    ]);
  }

  Future<void> _showAddDiscountSheet(PaymentSummaryData summary) async {
    final request = await showModalBottomSheet<_DiscountRequest>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _DiscountSheet(
        subtotal: summary.subtotal,
        currentDiscount: summary.discountTotal,
      ),
    );

    if (!mounted || request == null) {
      return;
    }

    setState(() => _isUpdatingDiscount = true);
    try {
      await ref
          .read(paymentsRepositoryProvider)
          .applyDiscount(
            billId: widget.billId,
            type: request.type,
            value: request.value,
            reason: request.reason,
            voucherCode: request.voucherCode,
          );
      _amountController.clear();
      _lastSuggestedBalanceDue = null;
      _hasChanges = true;
      await _refreshAll();
      if (mounted) {
        AppToast.success(context, 'Diskon berhasil diterapkan.');
      }
    } on DioException catch (error) {
      if (mounted) {
        AppToast.error(context, _extractError(error));
      }
    } finally {
      if (mounted) {
        setState(() => _isUpdatingDiscount = false);
      }
    }
  }

  Future<void> _showRemoveDiscountDialog(BillDiscountRecord discount) async {
    final reasonController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Batalkan diskon?'),
        content: TextField(
          controller: reasonController,
          maxLength: 255,
          decoration: const InputDecoration(
            labelText: 'Alasan pembatalan',
            hintText: 'Contoh: voucher tidak berlaku',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Kembali'),
          ),
          FilledButton(
            onPressed: () {
              if (reasonController.text.trim().isEmpty) {
                return;
              }
              Navigator.of(dialogContext).pop(true);
            },
            child: const Text('Batalkan Diskon'),
          ),
        ],
      ),
    );
    final reason = reasonController.text.trim();
    reasonController.dispose();

    if (!mounted || confirmed != true || reason.isEmpty) {
      return;
    }

    setState(() => _isUpdatingDiscount = true);
    try {
      await ref
          .read(paymentsRepositoryProvider)
          .removeDiscount(
            billId: widget.billId,
            discountId: discount.id,
            reason: reason,
          );
      _amountController.clear();
      _lastSuggestedBalanceDue = null;
      _hasChanges = true;
      await _refreshAll();
      if (mounted) {
        AppToast.success(context, 'Diskon berhasil dibatalkan.');
      }
    } on DioException catch (error) {
      if (mounted) {
        AppToast.error(context, _extractError(error));
      }
    } finally {
      if (mounted) {
        setState(() => _isUpdatingDiscount = false);
      }
    }
  }

  void _handleBackNavigation() {
    if (context.canPop()) {
      context.pop(_hasChanges);
      return;
    }

    context.go('/bills/${widget.billId}');
  }

  void _syncSuggestedPaymentAmount(double balanceDue) {
    final currentText = _amountController.text.trim();
    final currentAmount = _parseCurrencyInput(currentText);
    final previousSuggestion = _lastSuggestedBalanceDue;
    final stillUsingSuggestion =
        currentText.isEmpty ||
        (previousSuggestion != null &&
            (currentAmount - previousSuggestion).abs() < 0.01);

    if (!stillUsingSuggestion) {
      return;
    }

    _setSuggestedPaymentAmount(balanceDue);
  }

  void _setSuggestedPaymentAmount(double balanceDue) {
    final nextText = balanceDue > 0 ? formatIndonesianNumber(balanceDue) : '';

    if (_amountController.text != nextText) {
      _amountController.value = TextEditingValue(
        text: nextText,
        selection: TextSelection.collapsed(offset: nextText.length),
      );
    }

    _lastSuggestedBalanceDue = balanceDue;
  }

  Future<void> _showSplitPaymentSheet(PaymentSummaryData summary) async {
    final payments = await showModalBottomSheet<List<SplitPaymentInput>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => _SplitPaymentSheet(
        balanceDue: summary.balanceDue,
        isSubmitting: _isSubmitting,
        outline: _outline,
        brandDeepGreen: _brandDeepGreen,
        labelForMethod: _labelForMethod,
        parseCurrencyInput: _parseCurrencyInput,
        onSubmit: (payments) async {
          Navigator.of(sheetContext).pop(payments);
        },
      ),
    );

    if (!mounted || payments == null || payments.isEmpty) {
      return;
    }

    await _submitSplitPayments(payments);
  }

  Future<void> _showRefundSheet(PaymentSummaryData summary) async {
    final amountController = TextEditingController(
      text: formatIndonesianNumber(summary.netPaidTotal),
    );
    final reasonController = TextEditingController();
    final referenceController = TextEditingController();
    var selectedMethod = 'CASH';

    final refundRequest = await showModalBottomSheet<_RefundRequest>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final needsReference = selectedMethod != 'CASH';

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
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Refund Tagihan',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Masukkan nominal dan alasan refund.',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: const Color(0xFF6E776C)),
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: amountController,
                          keyboardType: TextInputType.number,
                          inputFormatters: [IndonesianNumberInputFormatter()],
                          decoration: const InputDecoration(
                            labelText: 'Nominal Refund',
                            prefixText: 'Rp ',
                          ),
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          initialValue: selectedMethod,
                          decoration: const InputDecoration(
                            labelText: 'Metode Refund',
                          ),
                          items: PaymentsRepository.paymentMethods
                              .map(
                                (method) => DropdownMenuItem<String>(
                                  value: method,
                                  child: Text(_labelForMethod(method)),
                                ),
                              )
                              .toList(),
                          onChanged: (value) {
                            if (value == null) {
                              return;
                            }
                            setSheetState(() {
                              selectedMethod = value;
                            });
                          },
                        ),
                        if (needsReference) ...[
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: referenceController,
                            decoration: const InputDecoration(
                              labelText: 'Nomor Referensi',
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: reasonController,
                          minLines: 2,
                          maxLines: 3,
                          decoration: const InputDecoration(
                            labelText: 'Alasan Refund',
                          ),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: _isSubmitting
                                ? null
                                : () async {
                                    final amount = _parseCurrencyInput(
                                      amountController.text,
                                    );
                                    final reason = reasonController.text.trim();

                                    if (amount <= 0) {
                                      AppToast.info(
                                        context,
                                        'Nominal refund wajib diisi.',
                                      );
                                      return;
                                    }

                                    if (reason.isEmpty) {
                                      AppToast.info(
                                        context,
                                        'Alasan refund wajib diisi.',
                                      );
                                      return;
                                    }

                                    Navigator.of(sheetContext).pop(
                                      _RefundRequest(
                                        amount: amount,
                                        reason: reason,
                                        paymentMethod: selectedMethod,
                                        referenceNo: referenceController.text
                                            .trim(),
                                      ),
                                    );
                                  },
                            child: const Text('Proses Refund'),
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

    amountController.dispose();
    reasonController.dispose();
    referenceController.dispose();

    if (!mounted || refundRequest == null) {
      return;
    }

    await _submitRefund(
      amount: refundRequest.amount,
      reason: refundRequest.reason,
      paymentMethod: refundRequest.paymentMethod,
      referenceNo: refundRequest.referenceNo,
    );
  }

  Future<void> _showVoidPaymentSheet(PaymentRecord payment) async {
    final reasonController = TextEditingController();

    final reason = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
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
                    'Void Pembayaran',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Masukkan alasan untuk membatalkan pembayaran ${payment.paymentNo}.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: const Color(0xFF6E776C),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: reasonController,
                    minLines: 2,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'Alasan Void'),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _isSubmitting
                          ? null
                          : () async {
                              final reason = reasonController.text.trim();

                              if (reason.isEmpty) {
                                AppToast.info(
                                  context,
                                  'Alasan void wajib diisi.',
                                );
                                return;
                              }

                              Navigator.of(sheetContext).pop(reason);
                            },
                      child: const Text('Void Pembayaran'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    reasonController.dispose();

    if (!mounted || reason == null || reason.trim().isEmpty) {
      return;
    }

    await _submitVoidPayment(paymentId: payment.id, reason: reason.trim());
  }

  double _parseCurrencyInput(String? raw) {
    return parseIndonesianNumber(raw);
  }

  String _extractError(DioException error) {
    final payload = error.response?.data;

    if (payload is Map<String, dynamic>) {
      final message = payload['message'];
      if (message is String && message.isNotEmpty) {
        return message;
      }
    }

    return 'Terjadi kesalahan saat memproses pembayaran.';
  }

  String _identity(BillDetail bill) {
    final parts = <String>[
      formatBillType(bill.billType),
      if (bill.tableCode != null || bill.tableName != null)
        tableDisplayName(name: bill.tableName, code: bill.tableCode),
      if (bill.customerName != null && bill.customerName!.isNotEmpty)
        bill.customerName!,
    ];

    return parts.join(' | ');
  }

  String _currency(double value) {
    return formatRupiah(value);
  }

  String _labelForMethod(String method) {
    return switch (method) {
      'CASH' => 'Tunai',
      'QRIS_MANUAL' => 'QRIS Manual',
      'TRANSFER' => 'Transfer',
      'DEBIT' => 'Kartu Debit',
      'KREDIT' => 'Kartu Kredit',
      'VOUCHER' => 'Voucher',
      _ => method,
    };
  }
}

class _PaymentBackButton extends StatelessWidget {
  const _PaymentBackButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: IconButton(
        tooltip: 'Kembali',
        onPressed: onPressed,
        icon: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: const Color(0xFFFFF6D8),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFFFE8A3)),
          ),
          child: const Icon(
            HeroiconsOutline.chevronLeft,
            size: 18,
            color: Color(0xFF004B36),
          ),
        ),
      ),
    );
  }
}

class _DiscountRequest {
  const _DiscountRequest({
    required this.type,
    required this.value,
    required this.reason,
    this.voucherCode,
  });

  final String type;
  final double value;
  final String reason;
  final String? voucherCode;
}

class _DiscountSheet extends StatefulWidget {
  const _DiscountSheet({required this.subtotal, required this.currentDiscount});

  final double subtotal;
  final double currentDiscount;

  @override
  State<_DiscountSheet> createState() => _DiscountSheetState();
}

class _DiscountSheetState extends State<_DiscountSheet> {
  final _formKey = GlobalKey<FormState>();
  final _valueController = TextEditingController();
  final _voucherController = TextEditingController();
  final _reasonController = TextEditingController();
  String _type = 'FIXED';

  @override
  void dispose() {
    _valueController.dispose();
    _voucherController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isPercentage = _type == 'PERCENTAGE';
    final isVoucher = _type == 'VOUCHER';
    final available = widget.subtotal - widget.currentDiscount;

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
          child: SingleChildScrollView(
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tambah Diskon',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Pilih jenis potongan sebelum pembayaran disimpan.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _typeChip('FIXED', 'Nominal'),
                      _typeChip('PERCENTAGE', 'Persentase'),
                      _typeChip('VOUCHER', 'Voucher'),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (isVoucher) ...[
                    TextFormField(
                      controller: _voucherController,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(
                        labelText: 'Kode Voucher',
                        hintText: 'Contoh: WB-50K',
                      ),
                      validator: (value) => value?.trim().isEmpty ?? true
                          ? 'Kode voucher wajib diisi.'
                          : null,
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextFormField(
                    controller: _valueController,
                    keyboardType: TextInputType.number,
                    inputFormatters: isPercentage
                        ? null
                        : [IndonesianNumberInputFormatter()],
                    decoration: InputDecoration(
                      labelText: isPercentage
                          ? 'Persentase Diskon'
                          : 'Nominal Potongan',
                      prefixText: isPercentage ? null : 'Rp ',
                      suffixText: isPercentage ? '%' : null,
                    ),
                    validator: (value) {
                      final parsed = _parse(value, isPercentage);
                      if (parsed <= 0) {
                        return 'Nilai diskon wajib diisi.';
                      }
                      if (isPercentage && parsed > 100) {
                        return 'Persentase maksimal 100%.';
                      }
                      final amount = isPercentage
                          ? widget.subtotal * parsed / 100
                          : parsed;
                      if (amount > available) {
                        return 'Potongan melebihi sisa subtotal.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _reasonController,
                    maxLength: 255,
                    decoration: const InputDecoration(
                      labelText: 'Alasan atau Program',
                      hintText: 'Contoh: promo pembukaan cabang',
                    ),
                    validator: (value) => value?.trim().isEmpty ?? true
                        ? 'Alasan diskon wajib diisi.'
                        : null,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Batas potongan tersisa ${formatRupiah(available)}.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _submit,
                      icon: const Icon(HeroiconsOutline.check),
                      label: const Text('Terapkan Diskon'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _typeChip(String value, String label) {
    return ChoiceChip(
      label: Text(label),
      selected: _type == value,
      onSelected: (_) {
        setState(() {
          _type = value;
          _valueController.clear();
        });
      },
    );
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    Navigator.of(context).pop(
      _DiscountRequest(
        type: _type,
        value: _parse(_valueController.text, _type == 'PERCENTAGE'),
        reason: _reasonController.text.trim(),
        voucherCode: _type == 'VOUCHER'
            ? _voucherController.text.trim().toUpperCase()
            : null,
      ),
    );
  }

  double _parse(String? raw, bool percentage) {
    if (percentage) {
      return double.tryParse((raw ?? '').replaceAll(',', '.')) ?? 0;
    }
    return double.tryParse((raw ?? '').replaceAll('.', '')) ?? 0;
  }
}

class _DiscountTile extends StatelessWidget {
  const _DiscountTile({
    required this.discount,
    required this.canRemove,
    required this.onRemove,
  });

  final BillDiscountRecord discount;
  final bool canRemove;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final typeLabel = switch (discount.type) {
      'PERCENTAGE' => 'Diskon ${discount.value.toStringAsFixed(0)}%',
      'VOUCHER' => 'Voucher ${discount.voucherCode ?? '-'}',
      _ => 'Potongan nominal',
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFCF1),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  typeLabel,
                  style: Theme.of(
                    context,
                  ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 3),
                Text(
                  '${discount.reason} | oleh ${discount.appliedByName}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            '- ${formatRupiah(discount.amount)}',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: const Color(0xFF0D6B3A),
              fontWeight: FontWeight.w800,
            ),
          ),
          if (canRemove) ...[
            const SizedBox(width: 4),
            IconButton(
              tooltip: 'Batalkan diskon',
              onPressed: onRemove,
              icon: const Icon(HeroiconsOutline.trash, size: 18),
            ),
          ],
        ],
      ),
    );
  }
}

class _SplitPaymentDraft {
  _SplitPaymentDraft({required this.method});

  String method;
  String amount = '';
  String referenceNo = '';
}

class _SplitPaymentSheet extends StatefulWidget {
  const _SplitPaymentSheet({
    required this.balanceDue,
    required this.isSubmitting,
    required this.outline,
    required this.brandDeepGreen,
    required this.labelForMethod,
    required this.parseCurrencyInput,
    required this.onSubmit,
  });

  final double balanceDue;
  final bool isSubmitting;
  final Color outline;
  final Color brandDeepGreen;
  final String Function(String method) labelForMethod;
  final double Function(String? raw) parseCurrencyInput;
  final Future<void> Function(List<SplitPaymentInput> payments) onSubmit;

  @override
  State<_SplitPaymentSheet> createState() => _SplitPaymentSheetState();
}

class _SplitPaymentSheetState extends State<_SplitPaymentSheet> {
  late final List<_SplitPaymentDraft> _drafts = [
    _SplitPaymentDraft(method: 'CASH'),
    _SplitPaymentDraft(method: 'QRIS_MANUAL'),
  ];

  @override
  Widget build(BuildContext context) {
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
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Split Payment',
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Text(
                  'Bagi sisa tagihan ke dua metode pembayaran.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: const Color(0xFF6E776C),
                  ),
                ),
                const SizedBox(height: 16),
                ..._drafts.asMap().entries.map((entry) {
                  final draft = entry.value;
                  final needsReference = draft.method != 'CASH';

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFCF1),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: widget.outline),
                      ),
                      child: Column(
                        children: [
                          DropdownButtonFormField<String>(
                            initialValue: draft.method,
                            decoration: InputDecoration(
                              labelText: 'Metode ${entry.key + 1}',
                            ),
                            items: PaymentsRepository.paymentMethods
                                .map(
                                  (method) => DropdownMenuItem<String>(
                                    value: method,
                                    child: Text(widget.labelForMethod(method)),
                                  ),
                                )
                                .toList(),
                            onChanged: (value) {
                              if (value == null) {
                                return;
                              }
                              setState(() {
                                draft.method = value;
                                if (value == 'CASH') {
                                  draft.referenceNo = '';
                                }
                              });
                            },
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            initialValue: draft.amount,
                            keyboardType: TextInputType.number,
                            inputFormatters: [IndonesianNumberInputFormatter()],
                            decoration: const InputDecoration(
                              labelText: 'Nominal',
                              prefixText: 'Rp ',
                            ),
                            onChanged: (value) => draft.amount = value,
                          ),
                          if (needsReference) ...[
                            const SizedBox(height: 12),
                            TextFormField(
                              initialValue: draft.referenceNo,
                              decoration: const InputDecoration(
                                labelText: 'Nomor Referensi',
                              ),
                              onChanged: (value) => draft.referenceNo = value,
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                }),
                Text(
                  'Sisa bayar: ${_currency(widget.balanceDue)}',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: widget.brandDeepGreen,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: widget.isSubmitting ? null : _handleSubmit,
                    child: const Text('Simpan Split Payment'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _handleSubmit() async {
    final payments = _drafts
        .map(
          (draft) => SplitPaymentInput(
            paymentMethod: draft.method,
            amount: widget.parseCurrencyInput(draft.amount),
            referenceNo: draft.referenceNo.trim(),
          ),
        )
        .where((item) => item.amount > 0)
        .toList();
    final total = payments.fold<double>(0, (sum, item) => sum + item.amount);

    if (payments.length < 2) {
      AppToast.info(context, 'Isi minimal dua pembayaran.');
      return;
    }

    if (total != widget.balanceDue) {
      AppToast.info(
        context,
        'Total pisah pembayaran harus sama dengan sisa bayar.',
      );
      return;
    }

    await widget.onSubmit(payments);
  }

  String _currency(double value) {
    return formatRupiah(value);
  }
}

class _SummaryPillRow extends StatelessWidget {
  const _SummaryPillRow({required this.summary});

  final PaymentSummaryData summary;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        _SummaryPill(
          icon: HeroiconsOutline.wallet,
          label: 'Pembayaran bersih ${_currency(summary.netPaidTotal)}',
        ),
        _SummaryPill(
          icon: HeroiconsOutline.receiptPercent,
          label: 'Status ${formatPaymentStatus(summary.status)}',
        ),
        _SummaryPill(
          icon: HeroiconsOutline.creditCard,
          label: '${summary.paidPaymentsCount} pembayaran',
        ),
      ],
    );
  }

  String _currency(double value) {
    return formatRupiah(value);
  }
}

class _AdvancePaymentCard extends StatelessWidget {
  const _AdvancePaymentCard({required this.data});

  final AdvancePaymentData data;

  @override
  Widget build(BuildContext context) {
    final dueAt = data.paymentDueAt?.toLocal();
    final dueLabel = dueAt == null
        ? 'Belum ditentukan'
        : '${MaterialLocalizations.of(context).formatCompactDate(dueAt)} ${TimeOfDay.fromDateTime(dueAt).format(context)}';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: data.isPaymentOverdue
            ? const Color(0xFFFFF0ED)
            : const Color(0xFFFFFCF1),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'DP Katering/Event',
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _SummaryPill(
                icon: HeroiconsOutline.banknotes,
                label:
                    'DP ${formatRupiah(data.depositTotal)} / ${formatRupiah(data.depositTarget)}',
              ),
              _SummaryPill(
                icon: HeroiconsOutline.calendarDays,
                label: data.isPaymentOverdue
                    ? 'Pelunasan terlambat'
                    : 'Jatuh tempo $dueLabel',
              ),
            ],
          ),
          if (data.cancellationPolicy?.trim().isNotEmpty ?? false) ...[
            const SizedBox(height: 10),
            Text(
              'Ketentuan pembatalan: ${data.cancellationPolicy}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}

class _SummaryPill extends StatelessWidget {
  const _SummaryPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF6D8),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: const Color(0xFF004B36)),
          const SizedBox(width: 8),
          Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _PaymentHistoryTile extends StatelessWidget {
  const _PaymentHistoryTile({
    required this.payment,
    required this.canVoid,
    required this.onVoid,
  });

  final PaymentRecord payment;
  final bool canVoid;
  final VoidCallback onVoid;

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
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 42,
                width: 42,
                decoration: BoxDecoration(
                  color: const Color(0x140D6B3A),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  HeroiconsOutline.creditCard,
                  color: Color(0xFF0D6B3A),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      payment.paymentNo,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${payment.paymentType == 'DEPOSIT'
                          ? 'DP'
                          : payment.paymentType == 'SETTLEMENT'
                          ? 'Pelunasan'
                          : 'Pembayaran'} | ${formatPaymentMethod(payment.paymentMethod)} | ${formatPaymentStatus(payment.status)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (payment.referenceNo != null &&
                        payment.referenceNo!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Referensi: ${payment.referenceNo}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                _currency(payment.amount),
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: const Color(0xFF0D6B3A),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          if (canVoid) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                onPressed: onVoid,
                icon: const Icon(HeroiconsOutline.noSymbol, size: 16),
                label: const Text('Void'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _currency(double value) {
    return formatRupiah(value);
  }
}

class _HeaderMetric extends StatelessWidget {
  const _HeaderMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: Colors.white70,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _RefundRequest {
  const _RefundRequest({
    required this.amount,
    required this.reason,
    required this.paymentMethod,
    required this.referenceNo,
  });

  final double amount;
  final String reason;
  final String paymentMethod;
  final String referenceNo;
}

class _LoadingCard extends StatelessWidget {
  const _LoadingCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 160,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
      ),
      child: const Center(child: CircularProgressIndicator()),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({
    required this.message,
    required this.detail,
    required this.onRetry,
  });

  final String message;
  final String detail;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(detail, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          FilledButton(onPressed: onRetry, child: const Text('Coba lagi')),
        ],
      ),
    );
  }
}
