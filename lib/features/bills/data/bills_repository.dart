import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:restopos_mobile/app/network/api_client.dart';

final billsRepositoryProvider = Provider<BillsRepository>((ref) {
  return BillsRepository(ref.watch(authorizedDioProvider));
});

final activeBillsProvider = FutureProvider<List<BillSummary>>((ref) async {
  return ref.watch(billsRepositoryProvider).fetchActiveBills();
});

final recentBillsProvider = FutureProvider<List<BillSummary>>((ref) async {
  return ref.watch(billsRepositoryProvider).fetchRecentBills();
});

class BillsRepository {
  const BillsRepository(this._dio);

  final Dio _dio;

  Future<List<BillSummary>> fetchActiveBills() async {
    final bills = await _fetchBills(perPage: 20);

    return bills.where((bill) => bill.isOperational).toList();
  }

  Future<List<BillSummary>> fetchRecentBills() async {
    final bills = await _fetchBills(perPage: 40);

    return bills.where((bill) => !bill.isOperational).toList();
  }

  Future<BillSummary?> fetchOperationalBillByTable(int tableId) async {
    final bills = await _fetchBills(
      perPage: 10,
      queryParameters: {'table_id': tableId},
    );

    final operationalBills = bills.where((bill) => bill.isOperational).toList();

    if (operationalBills.isEmpty) {
      return null;
    }

    return operationalBills.first;
  }

  Future<BillDetail> fetchBillDetail(int billId) async {
    final response = await _dio.get<Map<String, dynamic>>('/bills/$billId');
    final payload = response.data;
    final data = payload?['data'];

    if (data is! Map<String, dynamic>) {
      throw const FormatException('Detail tagihan belum dapat ditampilkan.');
    }

    return BillDetail.fromJson(data);
  }

  Future<List<OrderDetail>> fetchBillOrders(int billId) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/bills/$billId/orders',
    );
    final data = (response.data?['data'] as List<dynamic>? ?? const []);

    return data
        .map((item) => OrderDetail.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<BillChecklistData> fetchBillChecklist(int billId) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/bills/$billId/checklist',
    );
    final data = response.data?['data'] as Map<String, dynamic>? ?? const {};

    return BillChecklistData.fromJson(data);
  }

  Future<CreatedBill> createBill({
    required String billType,
    int? tableId,
    List<int> extraTableIds = const [],
    int? customerId,
    String? customerName,
    int guestCount = 1,
    DateTime? eventScheduledAt,
    int? depositRequiredPercent,
    DateTime? paymentDueAt,
    String? cancellationPolicy,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/bills',
      data: {
        'bill_type': billType,
        'guest_count': guestCount,
        'table_id': tableId,
        'extra_table_ids': extraTableIds,
        'customer_id': customerId,
        'customer_name': customerName,
        'event_scheduled_at': eventScheduledAt?.toIso8601String(),
        'deposit_required_percent': depositRequiredPercent,
        'payment_due_at': paymentDueAt?.toIso8601String(),
        'cancellation_policy': cancellationPolicy?.trim().isEmpty ?? true
            ? null
            : cancellationPolicy?.trim(),
      },
    );

    final data = response.data?['data'] as Map<String, dynamic>;

    return CreatedBill.fromJson(data);
  }

  Future<void> transferBillTable({
    required int billId,
    required int tableId,
  }) async {
    await _dio.post<Map<String, dynamic>>(
      '/bills/$billId/transfer-table',
      data: {'table_id': tableId},
    );
  }

  Future<void> reopenBill(int billId) async {
    await _dio.post<Map<String, dynamic>>('/bills/$billId/reopen');
  }

  Future<void> voidBill({required int billId, required String reason}) async {
    await _dio.post<Map<String, dynamic>>(
      '/bills/$billId/void',
      data: {'reason': reason},
    );
  }

  Future<CreatedBill> mergeBill({
    required int billId,
    required int targetBillId,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/bills/$billId/merge',
      data: {'target_bill_id': targetBillId},
    );

    final data = response.data?['data'] as Map<String, dynamic>;
    return CreatedBill.fromJson(data);
  }

  Future<CreatedBill> splitBill({
    required int billId,
    required List<SplitBillSelection> items,
    int? customerId,
    String? customerName,
    int? guestCount,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/bills/$billId/split',
      data: {
        'items': items
            .map((item) => {'bill_item_id': item.billItemId, 'qty': item.qty})
            .toList(),
        'customer_id': customerId,
        'customer_name': customerName?.trim().isEmpty ?? true
            ? null
            : customerName?.trim(),
        'guest_count': guestCount,
      },
    );

    final data = response.data?['data'] as Map<String, dynamic>;
    return CreatedBill.fromJson(data);
  }

  Future<List<BillSummary>> _fetchBills({
    required int perPage,
    Map<String, dynamic>? queryParameters,
  }) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/bills',
      queryParameters: {'per_page': perPage, ...?queryParameters},
    );

    final data = (response.data?['data'] as List<dynamic>? ?? const []);

    return data
        .map((item) => BillSummary.fromJson(item as Map<String, dynamic>))
        .toList();
  }
}

class SplitBillSelection {
  const SplitBillSelection({required this.billItemId, required this.qty});

  final int billItemId;
  final int qty;
}

class BillSummary {
  const BillSummary({
    required this.id,
    required this.billNo,
    required this.billType,
    required this.status,
    required this.grandTotal,
    required this.balanceDue,
    required this.guestCount,
    required this.tableCode,
    required this.tableName,
    required this.tables,
    required this.customerName,
    required this.createdAt,
    required this.openedAt,
    required this.closedAt,
    required this.updatedAt,
    required this.eventScheduledAt,
    required this.depositRequiredPercent,
    required this.paymentDueAt,
    required this.cancellationPolicy,
  });

  final int id;
  final String billNo;
  final String billType;
  final String status;
  final double grandTotal;
  final double balanceDue;
  final int guestCount;
  final String? tableCode;
  final String? tableName;
  final List<BillTableRef> tables;
  final String? customerName;
  final DateTime? createdAt;
  final DateTime? openedAt;
  final DateTime? closedAt;
  final DateTime? updatedAt;
  final DateTime? eventScheduledAt;
  final int? depositRequiredPercent;
  final DateTime? paymentDueAt;
  final String? cancellationPolicy;

  DateTime? get historyTimestamp =>
      closedAt ?? updatedAt ?? openedAt ?? createdAt;

  bool get isOperational => switch (status) {
    'OPEN' ||
    'ORDERING' ||
    'READY_TO_PAY' ||
    'PARTIALLY_PAID' ||
    'SERVED' => true,
    _ => false,
  };

  factory BillSummary.fromJson(Map<String, dynamic> json) {
    final table = json['table'] as Map<String, dynamic>?;
    final customer = json['customer'] as Map<String, dynamic>?;
    final tables = (json['tables'] as List<dynamic>? ?? const [])
        .map((item) => BillTableRef.fromJson(item as Map<String, dynamic>))
        .toList();

    return BillSummary(
      id: _toInt(json['id']),
      billNo: json['bill_no'] as String? ?? '-',
      billType: json['bill_type'] as String? ?? '-',
      status: json['status'] as String? ?? 'OPEN',
      grandTotal: _toDouble(json['grand_total']),
      balanceDue: _toDouble(json['balance_due']),
      guestCount: _toInt(json['guest_count']),
      tableCode: table?['code'] as String?,
      tableName: table?['name'] as String?,
      tables: tables,
      customerName: (customer?['name'] ?? json['customer_name']) as String?,
      createdAt: _toDateTime(json['created_at']),
      openedAt: _toDateTime(json['opened_at']),
      closedAt: _toDateTime(json['closed_at']),
      updatedAt: _toDateTime(json['updated_at']),
      eventScheduledAt: _toDateTime(json['event_scheduled_at']),
      depositRequiredPercent: (json['deposit_required_percent'] as num?)
          ?.toInt(),
      paymentDueAt: _toDateTime(json['payment_due_at']),
      cancellationPolicy: json['cancellation_policy'] as String?,
    );
  }
}

class CreatedBill {
  const CreatedBill({
    required this.id,
    required this.billNo,
    required this.billType,
    required this.status,
    required this.tableCode,
    required this.tableName,
    required this.tables,
  });

  final int id;
  final String billNo;
  final String billType;
  final String status;
  final String? tableCode;
  final String? tableName;
  final List<BillTableRef> tables;

  factory CreatedBill.fromJson(Map<String, dynamic> json) {
    final table = json['table'] as Map<String, dynamic>?;
    final tables = (json['tables'] as List<dynamic>? ?? const [])
        .map((item) => BillTableRef.fromJson(item as Map<String, dynamic>))
        .toList();

    return CreatedBill(
      id: _toInt(json['id']),
      billNo: json['bill_no'] as String? ?? '-',
      billType: json['bill_type'] as String? ?? 'OPEN',
      status: json['status'] as String? ?? 'OPEN',
      tableCode: table?['code'] as String?,
      tableName: table?['name'] as String?,
      tables: tables,
    );
  }
}

final billDetailProvider = FutureProvider.family<BillDetail, int>((
  ref,
  billId,
) async {
  return ref.watch(billsRepositoryProvider).fetchBillDetail(billId);
});

final billOrdersProvider = FutureProvider.family<List<OrderDetail>, int>((
  ref,
  billId,
) async {
  return ref.watch(billsRepositoryProvider).fetchBillOrders(billId);
});

final billChecklistProvider = FutureProvider.family<BillChecklistData, int>((
  ref,
  billId,
) async {
  return ref.watch(billsRepositoryProvider).fetchBillChecklist(billId);
});

class BillDetail {
  const BillDetail({
    required this.id,
    required this.billNo,
    required this.billType,
    required this.status,
    required this.guestCount,
    required this.subtotal,
    required this.discountTotal,
    required this.taxTotal,
    required this.taxRatePercent,
    required this.serviceTotal,
    required this.grandTotal,
    required this.paidTotal,
    required this.balanceDue,
    required this.tableCode,
    required this.tableName,
    required this.tables,
    required this.customerName,
    required this.items,
    required this.orders,
    required this.payments,
    required this.eventScheduledAt,
    required this.depositRequiredPercent,
    required this.paymentDueAt,
    required this.cancellationPolicy,
  });

  final int id;
  final String billNo;
  final String billType;
  final String status;
  final int guestCount;
  final double subtotal;
  final double discountTotal;
  final double taxTotal;
  final double taxRatePercent;
  final double serviceTotal;
  final double grandTotal;
  final double paidTotal;
  final double balanceDue;
  final String? tableCode;
  final String? tableName;
  final List<BillTableRef> tables;
  final String? customerName;
  final List<BillItemDetail> items;
  final List<OrderDetail> orders;
  final List<PaymentDetail> payments;
  final DateTime? eventScheduledAt;
  final int? depositRequiredPercent;
  final DateTime? paymentDueAt;
  final String? cancellationPolicy;

  factory BillDetail.fromJson(Map<String, dynamic> json) {
    final table = json['table'] as Map<String, dynamic>?;
    final customer = json['customer'] as Map<String, dynamic>?;
    final tables = (json['tables'] as List<dynamic>? ?? const [])
        .map((item) => BillTableRef.fromJson(item as Map<String, dynamic>))
        .toList();
    final items = (json['items'] as List<dynamic>? ?? const [])
        .map((item) => BillItemDetail.fromJson(item as Map<String, dynamic>))
        .toList();
    final orders = (json['orders'] as List<dynamic>? ?? const [])
        .map((item) => OrderDetail.fromJson(item as Map<String, dynamic>))
        .toList();
    final payments = (json['payments'] as List<dynamic>? ?? const [])
        .map((item) => PaymentDetail.fromJson(item as Map<String, dynamic>))
        .toList();

    return BillDetail(
      id: _toInt(json['id']),
      billNo: json['bill_no'] as String? ?? '-',
      billType: json['bill_type'] as String? ?? '-',
      status: json['status'] as String? ?? 'OPEN',
      guestCount: _toInt(json['guest_count']),
      subtotal: _toDouble(json['subtotal']),
      discountTotal: _toDouble(json['discount_total']),
      taxTotal: _toDouble(json['tax_total']),
      taxRatePercent: _toDouble(json['tax_rate_percent']),
      serviceTotal: _toDouble(json['service_total']),
      grandTotal: _toDouble(json['grand_total']),
      paidTotal: _toDouble(json['paid_total']),
      balanceDue: _toDouble(json['balance_due']),
      tableCode: table?['code'] as String?,
      tableName: table?['name'] as String?,
      tables: tables,
      customerName: (customer?['name'] ?? json['customer_name']) as String?,
      items: items,
      orders: orders,
      payments: payments,
      eventScheduledAt: _toDateTime(json['event_scheduled_at']),
      depositRequiredPercent: (json['deposit_required_percent'] as num?)
          ?.toInt(),
      paymentDueAt: _toDateTime(json['payment_due_at']),
      cancellationPolicy: json['cancellation_policy'] as String?,
    );
  }
}

class BillTableRef {
  const BillTableRef({
    required this.id,
    required this.code,
    required this.name,
    required this.status,
    required this.capacity,
    required this.area,
  });

  final int id;
  final String code;
  final String name;
  final String status;
  final int capacity;
  final String? area;

  factory BillTableRef.fromJson(Map<String, dynamic> json) {
    return BillTableRef(
      id: _toInt(json['id']),
      code: json['code'] as String? ?? '-',
      name: json['name'] as String? ?? '-',
      status: json['status'] as String? ?? 'AVAILABLE',
      capacity: _toInt(json['capacity']),
      area: json['area'] as String?,
    );
  }
}

class BillItemDetail {
  const BillItemDetail({
    required this.id,
    required this.menuName,
    required this.qty,
    required this.unitPrice,
    required this.lineTotal,
    required this.notes,
    required this.customerName,
    required this.categoryName,
    required this.stationType,
  });

  final int id;
  final String menuName;
  final int qty;
  final double unitPrice;
  final double lineTotal;
  final String? notes;
  final String? customerName;
  final String categoryName;
  final String stationType;

  factory BillItemDetail.fromJson(Map<String, dynamic> json) {
    return BillItemDetail(
      id: _toInt(json['id']),
      menuName: json['menu_name'] as String? ?? '-',
      qty: _toInt(json['qty']),
      unitPrice: _toDouble(json['unit_price']),
      lineTotal: _toDouble(json['line_total']),
      notes: json['notes'] as String?,
      customerName: json['customer_name'] as String?,
      categoryName: json['category_name']?.toString() ?? 'Lainnya',
      stationType: json['station_type']?.toString() ?? '-',
    );
  }
}

class OrderDetail {
  const OrderDetail({
    required this.id,
    required this.orderNo,
    required this.status,
    required this.source,
    required this.items,
  });

  final int id;
  final String orderNo;
  final String status;
  final String source;
  final List<OrderItemDetail> items;

  factory OrderDetail.fromJson(Map<String, dynamic> json) {
    final items = (json['items'] as List<dynamic>? ?? const [])
        .map((item) => OrderItemDetail.fromJson(item as Map<String, dynamic>))
        .toList();

    return OrderDetail(
      id: _toInt(json['id']),
      orderNo: json['order_no'] as String? ?? '-',
      status: json['status'] as String? ?? 'WAITING',
      source: json['source'] as String? ?? 'POS',
      items: items,
    );
  }
}

class OrderItemDetail {
  const OrderItemDetail({
    required this.id,
    required this.stationType,
    required this.qty,
    required this.status,
    required this.notes,
  });

  final int id;
  final String stationType;
  final int qty;
  final String status;
  final String? notes;

  factory OrderItemDetail.fromJson(Map<String, dynamic> json) {
    return OrderItemDetail(
      id: _toInt(json['id']),
      stationType: json['station_type'] as String? ?? '-',
      qty: _toInt(json['qty']),
      status: json['status'] as String? ?? 'WAITING',
      notes: json['notes'] as String?,
    );
  }
}

class PaymentDetail {
  const PaymentDetail({
    required this.id,
    required this.paymentNo,
    required this.paymentMethod,
    required this.amount,
    required this.status,
    required this.referenceNo,
  });

  final int id;
  final String paymentNo;
  final String paymentMethod;
  final double amount;
  final String status;
  final String? referenceNo;

  factory PaymentDetail.fromJson(Map<String, dynamic> json) {
    return PaymentDetail(
      id: _toInt(json['id']),
      paymentNo: json['payment_no'] as String? ?? '-',
      paymentMethod: json['payment_method'] as String? ?? '-',
      amount: _toDouble(json['amount']),
      status: json['status'] as String? ?? 'PAID',
      referenceNo: json['reference_no'] as String?,
    );
  }
}

class BillChecklistData {
  const BillChecklistData({required this.summary, required this.items});

  final BillChecklistSummary summary;
  final List<BillChecklistItem> items;

  factory BillChecklistData.fromJson(Map<String, dynamic> json) {
    final items = (json['items'] as List<dynamic>? ?? const [])
        .map((item) => BillChecklistItem.fromJson(item as Map<String, dynamic>))
        .toList();

    return BillChecklistData(
      summary: BillChecklistSummary.fromJson(
        json['summary'] as Map<String, dynamic>? ?? const {},
      ),
      items: items,
    );
  }
}

class BillChecklistSummary {
  const BillChecklistSummary({
    required this.totalItems,
    required this.waiting,
    required this.accepted,
    required this.preparing,
    required this.ready,
    required this.served,
    required this.cancelled,
  });

  final int totalItems;
  final int waiting;
  final int accepted;
  final int preparing;
  final int ready;
  final int served;
  final int cancelled;

  factory BillChecklistSummary.fromJson(Map<String, dynamic> json) {
    return BillChecklistSummary(
      totalItems: _toInt(json['total_items']),
      waiting: _toInt(json['waiting']),
      accepted: _toInt(json['accepted']),
      preparing: _toInt(json['preparing']),
      ready: _toInt(json['ready']),
      served: _toInt(json['served']),
      cancelled: _toInt(json['cancelled']),
    );
  }
}

class BillChecklistItem {
  const BillChecklistItem({
    required this.id,
    required this.orderId,
    required this.orderNo,
    required this.menuName,
    required this.qty,
    required this.notes,
    required this.stationType,
    required this.status,
    required this.readyAt,
    required this.servedAt,
  });

  final int id;
  final int orderId;
  final String orderNo;
  final String? menuName;
  final int qty;
  final String? notes;
  final String stationType;
  final String status;
  final DateTime? readyAt;
  final DateTime? servedAt;

  factory BillChecklistItem.fromJson(Map<String, dynamic> json) {
    return BillChecklistItem(
      id: _toInt(json['id']),
      orderId: _toInt(json['order_id']),
      orderNo: json['order_no'] as String? ?? '-',
      menuName: json['menu_name'] as String?,
      qty: _toInt(json['qty']),
      notes: json['notes'] as String?,
      stationType: json['station_type'] as String? ?? '-',
      status: json['status'] as String? ?? 'WAITING',
      readyAt: _toDateTime(json['ready_at']),
      servedAt: _toDateTime(json['served_at']),
    );
  }
}

int _toInt(Object? value) {
  if (value is num) {
    return value.toInt();
  }

  if (value is String) {
    return int.tryParse(value) ?? 0;
  }

  return 0;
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

DateTime? _toDateTime(Object? value) {
  if (value is DateTime) {
    return value;
  }

  if (value is String && value.isNotEmpty) {
    return DateTime.tryParse(value);
  }

  return null;
}
