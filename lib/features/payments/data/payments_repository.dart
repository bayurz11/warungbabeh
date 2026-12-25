import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:restopos_mobile/app/network/api_client.dart';

final paymentsRepositoryProvider = Provider<PaymentsRepository>((ref) {
  return PaymentsRepository(ref.watch(authorizedDioProvider));
});

final billPaymentsProvider = FutureProvider.family<BillPaymentsData, int>((
  ref,
  billId,
) async {
  return ref.watch(paymentsRepositoryProvider).fetchBillPayments(billId);
});

final billDiscountsProvider = FutureProvider.family<BillDiscountsData, int>((
  ref,
  billId,
) async {
  return ref.watch(paymentsRepositoryProvider).fetchBillDiscounts(billId);
});

class PaymentsRepository {
  const PaymentsRepository(this._dio);

  final Dio _dio;

  static const paymentMethods = <String>[
    'CASH',
    'QRIS_MANUAL',
    'TRANSFER',
    'DEBIT',
    'KREDIT',
    'VOUCHER',
  ];

  Future<BillPaymentsData> fetchBillPayments(int billId) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/bills/$billId/payments',
    );
    final payments = (response.data?['data'] as List<dynamic>? ?? const [])
        .map((item) => PaymentRecord.fromJson(item as Map<String, dynamic>))
        .toList();
    final summary = PaymentSummaryData.fromJson(
      response.data?['summary'] as Map<String, dynamic>? ?? const {},
    );

    return BillPaymentsData(payments: payments, summary: summary);
  }

  Future<BillDiscountsData> fetchBillDiscounts(int billId) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/bills/$billId/discounts',
    );
    final discounts = (response.data?['data'] as List<dynamic>? ?? const [])
        .map(
          (item) => BillDiscountRecord.fromJson(item as Map<String, dynamic>),
        )
        .toList();
    final summary = PaymentSummaryData.fromJson(
      response.data?['summary'] as Map<String, dynamic>? ?? const {},
    );

    return BillDiscountsData(discounts: discounts, summary: summary);
  }

  Future<void> applyDiscount({
    required int billId,
    required String type,
    required double value,
    required String reason,
    String? voucherCode,
  }) async {
    await _dio.post<Map<String, dynamic>>(
      '/bills/$billId/discounts',
      data: {
        'type': type,
        'value': value,
        'reason': reason,
        if (voucherCode != null && voucherCode.isNotEmpty)
          'voucher_code': voucherCode,
      },
    );
  }

  Future<void> removeDiscount({
    required int billId,
    required int discountId,
    required String reason,
  }) async {
    await _dio.delete<Map<String, dynamic>>(
      '/bills/$billId/discounts/$discountId',
      data: {'reason': reason},
    );
  }

  Future<void> createPayment({
    required int billId,
    required String paymentMethod,
    required double amount,
    String? referenceNo,
    String? paymentType,
  }) async {
    await _dio.post<Map<String, dynamic>>(
      '/bills/$billId/payments',
      data: {
        'payment_method': paymentMethod,
        'amount': amount,
        'payment_type': ?paymentType,
        if (referenceNo != null && referenceNo.isNotEmpty)
          'reference_no': referenceNo,
      },
    );
  }

  Future<void> createSplitPayments({
    required int billId,
    required List<SplitPaymentInput> payments,
  }) async {
    await _dio.post<Map<String, dynamic>>(
      '/bills/$billId/split-payment',
      data: {
        'payments': payments
            .map(
              (payment) => {
                'payment_method': payment.paymentMethod,
                'amount': payment.amount,
                if (payment.referenceNo != null &&
                    payment.referenceNo!.isNotEmpty)
                  'reference_no': payment.referenceNo,
              },
            )
            .toList(),
      },
    );
  }

  Future<void> refundBill({
    required int billId,
    required String paymentMethod,
    required String reason,
    double? amount,
    String? referenceNo,
  }) async {
    await _dio.post<Map<String, dynamic>>(
      '/bills/$billId/refund',
      data: {
        'payment_method': paymentMethod,
        'reason': reason,
        if (amount != null && amount > 0) 'amount': amount,
        if (referenceNo != null && referenceNo.isNotEmpty)
          'reference_no': referenceNo,
      },
    );
  }

  Future<void> voidPayment({
    required int paymentId,
    required String reason,
  }) async {
    await _dio.post<Map<String, dynamic>>(
      '/payments/$paymentId/void',
      data: {'reason': reason},
    );
  }

  Future<void> closeBill(int billId) async {
    await _dio.post<Map<String, dynamic>>('/bills/$billId/close');
  }
}

class BillPaymentsData {
  const BillPaymentsData({required this.payments, required this.summary});

  final List<PaymentRecord> payments;
  final PaymentSummaryData summary;
}

class BillDiscountsData {
  const BillDiscountsData({required this.discounts, required this.summary});

  final List<BillDiscountRecord> discounts;
  final PaymentSummaryData summary;
}

class BillDiscountRecord {
  const BillDiscountRecord({
    required this.id,
    required this.type,
    required this.value,
    required this.amount,
    required this.voucherCode,
    required this.reason,
    required this.appliedByName,
  });

  final int id;
  final String type;
  final double value;
  final double amount;
  final String? voucherCode;
  final String reason;
  final String appliedByName;

  factory BillDiscountRecord.fromJson(Map<String, dynamic> json) {
    final appliedBy = json['applied_by'] as Map<String, dynamic>? ?? const {};

    return BillDiscountRecord(
      id: (json['id'] as num).toInt(),
      type: json['type'] as String? ?? 'FIXED',
      value: _toDouble(json['value']),
      amount: _toDouble(json['amount']),
      voucherCode: json['voucher_code'] as String?,
      reason: json['reason'] as String? ?? '-',
      appliedByName: appliedBy['name'] as String? ?? '-',
    );
  }
}

class PaymentSummaryData {
  const PaymentSummaryData({
    required this.status,
    required this.subtotal,
    required this.discountTotal,
    required this.taxTotal,
    required this.grandTotal,
    required this.paidTotal,
    required this.balanceDue,
    required this.paidPaymentsCount,
    required this.refundPaymentsCount,
    required this.voidPaymentsCount,
    required this.netPaidTotal,
    required this.isUnpaid,
    required this.isPartial,
    required this.isPaid,
    required this.advancePayment,
  });

  final String status;
  final double subtotal;
  final double discountTotal;
  final double taxTotal;
  final double grandTotal;
  final double paidTotal;
  final double balanceDue;
  final int paidPaymentsCount;
  final int refundPaymentsCount;
  final int voidPaymentsCount;
  final double netPaidTotal;
  final bool isUnpaid;
  final bool isPartial;
  final bool isPaid;
  final AdvancePaymentData advancePayment;

  factory PaymentSummaryData.fromJson(Map<String, dynamic> json) {
    final progress =
        json['payment_progress'] as Map<String, dynamic>? ?? const {};
    final advance =
        json['advance_payment'] as Map<String, dynamic>? ?? const {};

    return PaymentSummaryData(
      status: json['status'] as String? ?? 'OPEN',
      subtotal: _toDouble(json['subtotal']),
      discountTotal: _toDouble(json['discount_total']),
      taxTotal: _toDouble(json['tax_total']),
      grandTotal: _toDouble(json['grand_total']),
      paidTotal: _toDouble(json['paid_total']),
      balanceDue: _toDouble(json['balance_due']),
      paidPaymentsCount: (json['paid_payments_count'] as num?)?.toInt() ?? 0,
      refundPaymentsCount:
          (json['refund_payments_count'] as num?)?.toInt() ?? 0,
      voidPaymentsCount: (json['void_payments_count'] as num?)?.toInt() ?? 0,
      netPaidTotal: _toDouble(json['net_paid_total']),
      isUnpaid: progress['is_unpaid'] as bool? ?? false,
      isPartial: progress['is_partial'] as bool? ?? false,
      isPaid: progress['is_paid'] as bool? ?? false,
      advancePayment: AdvancePaymentData.fromJson(advance),
    );
  }
}

class AdvancePaymentData {
  const AdvancePaymentData({
    required this.isApplicable,
    required this.depositRequiredPercent,
    required this.depositTarget,
    required this.depositTotal,
    required this.depositStatus,
    required this.paymentDueAt,
    required this.isPaymentOverdue,
    required this.cancellationPolicy,
  });

  final bool isApplicable;
  final int depositRequiredPercent;
  final double depositTarget;
  final double depositTotal;
  final String depositStatus;
  final DateTime? paymentDueAt;
  final bool isPaymentOverdue;
  final String? cancellationPolicy;

  factory AdvancePaymentData.fromJson(Map<String, dynamic> json) {
    return AdvancePaymentData(
      isApplicable: json['is_applicable'] as bool? ?? false,
      depositRequiredPercent:
          (json['deposit_required_percent'] as num?)?.toInt() ?? 0,
      depositTarget: _toDouble(json['deposit_target']),
      depositTotal: _toDouble(json['deposit_total']),
      depositStatus: json['deposit_status'] as String? ?? 'NOT_APPLICABLE',
      paymentDueAt: DateTime.tryParse(json['payment_due_at'] as String? ?? ''),
      isPaymentOverdue: json['is_payment_overdue'] as bool? ?? false,
      cancellationPolicy: json['cancellation_policy'] as String?,
    );
  }
}

class PaymentRecord {
  const PaymentRecord({
    required this.id,
    required this.paymentNo,
    required this.paymentMethod,
    required this.amount,
    required this.status,
    required this.referenceNo,
    required this.paidAt,
    required this.paymentType,
  });

  final int id;
  final String paymentNo;
  final String paymentMethod;
  final double amount;
  final String status;
  final String? referenceNo;
  final DateTime? paidAt;
  final String paymentType;

  factory PaymentRecord.fromJson(Map<String, dynamic> json) {
    return PaymentRecord(
      id: (json['id'] as num).toInt(),
      paymentNo: json['payment_no'] as String? ?? '-',
      paymentMethod: json['payment_method'] as String? ?? '-',
      amount: _toDouble(json['amount']),
      status: json['status'] as String? ?? 'PAID',
      referenceNo: json['reference_no'] as String?,
      paidAt: DateTime.tryParse(json['paid_at'] as String? ?? ''),
      paymentType: json['payment_type'] as String? ?? 'REGULAR',
    );
  }
}

class SplitPaymentInput {
  const SplitPaymentInput({
    required this.paymentMethod,
    required this.amount,
    this.referenceNo,
  });

  final String paymentMethod;
  final double amount;
  final String? referenceNo;
}

double _toDouble(Object? value) {
  if (value is num) {
    return value.toDouble();
  }

  if (value is String) {
    return double.tryParse(value) ?? 0;
  }

  return 0;
}
