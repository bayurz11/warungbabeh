import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:restopos_mobile/app/network/api_client.dart';
import 'package:restopos_mobile/app/session/session_controller.dart';

final operationsRepositoryProvider = Provider<OperationsRepository>((ref) {
  return OperationsRepository(ref.watch(authorizedDioProvider));
});

final roleQueueProvider = FutureProvider<List<RoleQueueItem>>((ref) async {
  final session = ref.watch(sessionControllerProvider).session;
  final roles = session?.user.roles ?? const <String>[];

  return ref.watch(operationsRepositoryProvider).fetchRoleQueue(roles);
});

class OperationsRepository {
  const OperationsRepository(this._dio);

  final Dio _dio;

  Future<List<RoleQueueItem>> fetchRoleQueue(List<String> roles) async {
    final role = roles.isEmpty ? '' : roles.first.toLowerCase();

    if (role == 'waiter') {
      final response = await _dio.get<Map<String, dynamic>>(
        '/waiter/ready-items',
      );
      final data = (response.data?['data'] as List<dynamic>? ?? const []);

      return data
          .map(
            (item) =>
                RoleQueueItem.fromWaiterJson(item as Map<String, dynamic>),
          )
          .toList();
    }

    if (role == 'kitchen') {
      final response = await _dio.get<Map<String, dynamic>>('/kitchen/orders');
      final data = (response.data?['data'] as List<dynamic>? ?? const []);

      return data
          .map(
            (item) =>
                RoleQueueItem.fromStationJson(item as Map<String, dynamic>),
          )
          .toList();
    }

    if (role == 'bar') {
      final response = await _dio.get<Map<String, dynamic>>('/bar/orders');
      final data = (response.data?['data'] as List<dynamic>? ?? const []);

      return data
          .map(
            (item) =>
                RoleQueueItem.fromStationJson(item as Map<String, dynamic>),
          )
          .toList();
    }

    return const [];
  }

  Future<void> updateOrderItemStatus({
    required int orderItemId,
    required String status,
  }) async {
    await _dio.patch<Map<String, dynamic>>(
      '/order-items/$orderItemId/status',
      data: {'status': status},
    );
  }
}

class RoleQueueItem {
  const RoleQueueItem({
    required this.id,
    required this.orderNo,
    required this.billNo,
    required this.menuName,
    required this.qty,
    required this.status,
    required this.stationType,
    required this.tableCode,
    required this.tableName,
    required this.customerName,
    required this.notes,
    required this.orderSentAt,
    required this.readyAt,
    required this.servedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  final int id;
  final String orderNo;
  final String billNo;
  final String menuName;
  final int qty;
  final String status;
  final String stationType;
  final String? tableCode;
  final String? tableName;
  final String? customerName;
  final String? notes;
  final DateTime? orderSentAt;
  final DateTime? readyAt;
  final DateTime? servedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  static int _toInt(dynamic value, {int fallback = 0}) {
    if (value is num) {
      return value.toInt();
    }

    if (value is String) {
      return int.tryParse(value) ?? fallback;
    }

    return fallback;
  }

  static String _toText(dynamic value, {String fallback = '-'}) {
    if (value == null) {
      return fallback;
    }

    final text = value.toString().trim();
    return text.isEmpty ? fallback : text;
  }

  static DateTime? _toLocalDateTime(dynamic value) {
    final raw = value?.toString().trim();

    if (raw == null || raw.isEmpty) {
      return null;
    }

    final parsed = DateTime.tryParse(raw);
    if (parsed == null) {
      return null;
    }

    return parsed.isUtc ? parsed.toLocal() : parsed;
  }

  factory RoleQueueItem.fromWaiterJson(Map<String, dynamic> json) {
    final order = json['order'] as Map<String, dynamic>?;
    final bill = json['bill'] as Map<String, dynamic>?;
    final table = json['table'] as Map<String, dynamic>?;
    final customer = json['customer'] as Map<String, dynamic>?;
    final menu = json['menu'] as Map<String, dynamic>?;
    final menuName =
        json['menu_name']?.toString() ?? menu?['name']?.toString() ?? '-';

    return RoleQueueItem(
      id: _toInt(json['id']),
      orderNo: _toText(order?['order_no']),
      billNo: _toText(bill?['bill_no']),
      menuName: _toText(menuName),
      qty: _toInt(json['qty']),
      status: _toText(json['status'], fallback: 'READY'),
      stationType: _toText(json['station_type']),
      tableCode: table?['code']?.toString(),
      tableName: table?['name']?.toString(),
      customerName: customer?['name']?.toString(),
      notes: json['notes']?.toString(),
      orderSentAt: _toLocalDateTime(order?['sent_at']),
      readyAt: _toLocalDateTime(json['ready_at']),
      servedAt: _toLocalDateTime(json['served_at']),
      createdAt: _toLocalDateTime(json['created_at']),
      updatedAt: _toLocalDateTime(json['updated_at']),
    );
  }

  factory RoleQueueItem.fromStationJson(Map<String, dynamic> json) {
    final order = json['order'] as Map<String, dynamic>?;
    final bill = order?['bill'] as Map<String, dynamic>?;
    final table = bill?['table'] as Map<String, dynamic>?;
    final menu = json['menu'] as Map<String, dynamic>?;
    final billItem = json['bill_item'] as Map<String, dynamic>?;
    final menuName =
        billItem?['menu_name']?.toString() ??
        json['menu_name']?.toString() ??
        menu?['name']?.toString() ??
        '-';

    return RoleQueueItem(
      id: _toInt(json['id']),
      orderNo: _toText(order?['order_no']),
      billNo: _toText(bill?['bill_no']),
      menuName: _toText(menuName),
      qty: _toInt(json['qty']),
      status: _toText(json['status'], fallback: 'WAITING'),
      stationType: _toText(json['station_type']),
      tableCode: table?['code']?.toString(),
      tableName: table?['name']?.toString(),
      customerName: null,
      notes: json['notes']?.toString(),
      orderSentAt: _toLocalDateTime(order?['sent_at']),
      readyAt: _toLocalDateTime(json['ready_at']),
      servedAt: _toLocalDateTime(json['served_at']),
      createdAt: _toLocalDateTime(json['created_at']),
      updatedAt: _toLocalDateTime(json['updated_at']),
    );
  }
}
