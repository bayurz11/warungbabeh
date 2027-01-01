import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:restopos_mobile/app/network/api_client.dart';

final notificationsRepositoryProvider = Provider<NotificationsRepository>((
  ref,
) {
  return NotificationsRepository(ref.watch(authorizedDioProvider));
});

final notificationsProvider = FutureProvider<NotificationsData>((ref) async {
  return ref.watch(notificationsRepositoryProvider).fetchNotifications();
});

class NotificationsRepository {
  const NotificationsRepository(this._dio);

  final Dio _dio;

  Future<OperationalEventsPage> fetchOperationalEvents({int? afterId}) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/notifications/operational-events',
      queryParameters: {if (afterId != null) 'after_id': afterId},
    );
    final json = response.data ?? const <String, dynamic>{};
    return OperationalEventsPage(
      branchId: _asInt(json['branch_id']),
      cursor: _asInt(json['cursor']),
      events: (json['data'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList(),
    );
  }

  Future<NotificationsData> fetchNotifications() async {
    final response = await _dio.get<Map<String, dynamic>>('/notifications');
    final summary = NotificationSummary.fromJson(
      response.data?['summary'] as Map<String, dynamic>? ?? const {},
    );
    final data = (response.data?['data'] as List<dynamic>? ?? const [])
        .map((item) => NotificationItem.fromJson(item as Map<String, dynamic>))
        .toList();

    return NotificationsData(summary: summary, items: data);
  }

  Future<void> markNotificationRead({
    required String channel,
    required String entityType,
    required int entityId,
  }) async {
    await _dio.post<void>(
      '/notifications/mark-read',
      data: {
        'channel': channel,
        'entity_type': entityType,
        'entity_id': entityId,
      },
    );
  }

  Future<void> markAllNotificationsRead({String? channel}) async {
    await _dio.post<void>(
      '/notifications/mark-all-read',
      data: {if (channel != null && channel.isNotEmpty) 'channel': channel},
    );
  }
}

class OperationalEventsPage {
  const OperationalEventsPage({
    required this.branchId,
    required this.cursor,
    required this.events,
  });

  final int branchId;
  final int cursor;
  final List<Map<String, dynamic>> events;
}

class NotificationsData {
  const NotificationsData({required this.summary, required this.items});

  final NotificationSummary summary;
  final List<NotificationItem> items;

  int get badgeCount {
    return summary.totalUnreadCount;
  }
}

class NotificationSummary {
  const NotificationSummary({
    required this.kitchenQueueCount,
    required this.barQueueCount,
    required this.readyItemsCount,
    required this.pendingQrOrdersCount,
    required this.cashierActionBillsCount,
    required this.kitchenQueueUnreadCount,
    required this.barQueueUnreadCount,
    required this.readyItemsUnreadCount,
    required this.pendingQrOrdersUnreadCount,
    required this.cashierActionUnreadCount,
    required this.totalUnreadCount,
  });

  final int kitchenQueueCount;
  final int barQueueCount;
  final int readyItemsCount;
  final int pendingQrOrdersCount;
  final int cashierActionBillsCount;
  final int kitchenQueueUnreadCount;
  final int barQueueUnreadCount;
  final int readyItemsUnreadCount;
  final int pendingQrOrdersUnreadCount;
  final int cashierActionUnreadCount;
  final int totalUnreadCount;

  int get totalActiveCount =>
      kitchenQueueCount +
      barQueueCount +
      readyItemsCount +
      pendingQrOrdersCount +
      cashierActionBillsCount;

  factory NotificationSummary.fromJson(Map<String, dynamic> json) {
    return NotificationSummary(
      kitchenQueueCount: _asInt(json['kitchen_queue_count']),
      barQueueCount: _asInt(json['bar_queue_count']),
      readyItemsCount: _asInt(json['ready_items_count']),
      pendingQrOrdersCount: _asInt(json['pending_qr_orders_count']),
      cashierActionBillsCount: _asInt(json['cashier_action_bills_count']),
      kitchenQueueUnreadCount: _asInt(json['kitchen_queue_unread_count']),
      barQueueUnreadCount: _asInt(json['bar_queue_unread_count']),
      readyItemsUnreadCount: _asInt(json['ready_items_unread_count']),
      pendingQrOrdersUnreadCount: _asInt(
        json['pending_qr_orders_unread_count'],
      ),
      cashierActionUnreadCount: _asInt(json['cashier_action_unread_count']),
      totalUnreadCount: _asInt(json['total_unread_count']),
    );
  }
}

class NotificationItem {
  const NotificationItem({
    required this.type,
    required this.channel,
    required this.title,
    required this.message,
    required this.occurredAt,
    required this.entityType,
    required this.entityId,
    required this.meta,
    required this.isRead,
    required this.readAt,
  });

  final String type;
  final String channel;
  final String title;
  final String message;
  final DateTime? occurredAt;
  final String entityType;
  final int entityId;
  final Map<String, dynamic> meta;
  final bool isRead;
  final DateTime? readAt;

  int? get billId => _asNullableInt(meta['bill_id']);

  factory NotificationItem.fromJson(Map<String, dynamic> json) {
    return NotificationItem(
      type: json['type']?.toString() ?? '-',
      channel: json['channel']?.toString() ?? '-',
      title: json['title']?.toString() ?? '-',
      message: json['message']?.toString() ?? '-',
      occurredAt: _asDateTime(json['occurred_at']),
      entityType: json['entity_type']?.toString() ?? '-',
      entityId: _asInt(json['entity_id']),
      meta: (json['meta'] as Map<String, dynamic>? ?? const {}),
      isRead: json['is_read'] == true,
      readAt: _asDateTime(json['read_at']),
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

DateTime? _asDateTime(Object? value) {
  if (value == null) {
    return null;
  }

  final parsed = DateTime.tryParse(value.toString());
  if (parsed == null) {
    return null;
  }

  return parsed.toLocal();
}
