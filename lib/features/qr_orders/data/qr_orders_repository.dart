import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:restopos_mobile/app/network/api_client.dart';

final qrOrdersRepositoryProvider = Provider<QrOrdersRepository>((ref) {
  return QrOrdersRepository(ref.watch(authorizedDioProvider));
});

final pendingQrOrdersProvider = FutureProvider<List<QrOrderRecord>>((
  ref,
) async {
  return ref.watch(qrOrdersRepositoryProvider).fetchPendingOrders();
});

class QrOrdersRepository {
  const QrOrdersRepository(this._dio);

  final Dio _dio;

  Future<List<QrOrderRecord>> fetchPendingOrders() async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/qr-orders',
      queryParameters: const {'status': 'PENDING', 'per_page': 100},
    );

    final rawItems = response.data?['data'] as List<dynamic>? ?? const [];
    return rawItems
        .map((item) => QrOrderRecord.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<QrOrderApprovalResult> approveOrder(int qrOrderId) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/qr-orders/$qrOrderId/approve',
    );

    return QrOrderApprovalResult.fromJson(response.data ?? const {});
  }

  Future<void> rejectOrder(int qrOrderId, {required String reason}) async {
    await _dio.post<Map<String, dynamic>>(
      '/qr-orders/$qrOrderId/reject',
      data: {'reason': reason},
    );
  }
}

class QrOrderApprovalResult {
  const QrOrderApprovalResult({
    required this.message,
    required this.billId,
    required this.billNo,
  });

  final String message;
  final int? billId;
  final String? billNo;

  factory QrOrderApprovalResult.fromJson(Map<String, dynamic> json) {
    final bill = json['bill'] as Map<String, dynamic>? ?? const {};
    return QrOrderApprovalResult(
      message: json['message']?.toString() ?? 'Pesanan QR berhasil diproses.',
      billId: _asNullableInt(bill['id']),
      billNo: bill['bill_no']?.toString(),
    );
  }
}

class QrOrderRecord {
  const QrOrderRecord({
    required this.id,
    required this.orderNo,
    required this.customerName,
    required this.customerPhone,
    required this.guestCount,
    required this.notes,
    required this.status,
    required this.subtotal,
    required this.grandTotal,
    required this.submittedAt,
    required this.table,
    required this.items,
  });

  final int id;
  final String orderNo;
  final String? customerName;
  final String? customerPhone;
  final int guestCount;
  final String? notes;
  final String status;
  final double subtotal;
  final double grandTotal;
  final DateTime? submittedAt;
  final QrOrderTableInfo? table;
  final List<QrOrderItemRecord> items;

  int get totalItems => items.fold<int>(0, (sum, item) => sum + item.qty);

  List<String> get stations {
    final uniqueStations = items
        .map((item) => item.stationType)
        .where((value) => value.isNotEmpty)
        .toSet()
        .toList();
    uniqueStations.sort();
    return uniqueStations;
  }

  factory QrOrderRecord.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] as List<dynamic>? ?? const [];

    return QrOrderRecord(
      id: _asInt(json['id']),
      orderNo: json['order_no']?.toString() ?? '-',
      customerName: _nullableText(json['customer_name']),
      customerPhone: _nullableText(json['customer_phone']),
      guestCount: _asInt(json['guest_count']),
      notes: _nullableText(json['notes']),
      status: json['status']?.toString() ?? 'PENDING',
      subtotal: _asDouble(json['subtotal']),
      grandTotal: _asDouble(json['grand_total']),
      submittedAt: _asDateTime(json['submitted_at']),
      table: json['table'] is Map<String, dynamic>
          ? QrOrderTableInfo.fromJson(json['table'] as Map<String, dynamic>)
          : null,
      items: rawItems
          .map(
            (item) => QrOrderItemRecord.fromJson(item as Map<String, dynamic>),
          )
          .toList(),
    );
  }
}

class QrOrderTableInfo {
  const QrOrderTableInfo({
    required this.id,
    required this.code,
    required this.name,
    required this.area,
  });

  final int id;
  final String code;
  final String name;
  final String? area;

  factory QrOrderTableInfo.fromJson(Map<String, dynamic> json) {
    return QrOrderTableInfo(
      id: _asInt(json['id']),
      code: json['code']?.toString() ?? '-',
      name: json['name']?.toString() ?? '-',
      area: _nullableText(json['area']),
    );
  }
}

class QrOrderItemRecord {
  const QrOrderItemRecord({
    required this.id,
    required this.menuName,
    required this.stationType,
    required this.qty,
    required this.unitPrice,
    required this.lineTotal,
    required this.notes,
    required this.status,
  });

  final int id;
  final String menuName;
  final String stationType;
  final int qty;
  final double unitPrice;
  final double lineTotal;
  final String? notes;
  final String status;

  factory QrOrderItemRecord.fromJson(Map<String, dynamic> json) {
    return QrOrderItemRecord(
      id: _asInt(json['id']),
      menuName: json['menu_name']?.toString() ?? '-',
      stationType: json['station_type']?.toString() ?? '',
      qty: _asInt(json['qty']),
      unitPrice: _asDouble(json['unit_price']),
      lineTotal: _asDouble(json['line_total']),
      notes: _nullableText(json['notes']),
      status: json['status']?.toString() ?? '-',
    );
  }
}

int _asInt(Object? value) {
  if (value is num) {
    return value.toInt();
  }

  if (value is String) {
    return int.tryParse(value) ?? 0;
  }

  return 0;
}

int? _asNullableInt(Object? value) {
  if (value == null) {
    return null;
  }

  final parsed = _asInt(value);
  return parsed == 0 ? null : parsed;
}

double _asDouble(Object? value) {
  if (value is num) {
    return value.toDouble();
  }

  if (value is String) {
    return double.tryParse(value) ?? 0;
  }

  return 0;
}

DateTime? _asDateTime(Object? value) {
  if (value == null) {
    return null;
  }

  return DateTime.tryParse(value.toString())?.toLocal();
}

String? _nullableText(Object? value) {
  final text = value?.toString().trim();
  if (text == null || text.isEmpty) {
    return null;
  }

  return text;
}
