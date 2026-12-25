import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:restopos_mobile/app/debug/app_logger.dart';
import 'package:restopos_mobile/app/network/api_client.dart';

final dashboardRepositoryProvider = Provider<DashboardRepository>((ref) {
  return DashboardRepository(ref.watch(authorizedDioProvider));
});

final dashboardSummaryProvider = FutureProvider<DashboardSummary>((ref) async {
  return ref.watch(dashboardRepositoryProvider).fetchSummary();
});

class DashboardRepository {
  const DashboardRepository(this._dio);

  final Dio _dio;

  Future<DashboardSummary> fetchSummary() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>('/dashboard');
      final summary = _asStringMap(response.data?['summary']);
      final analytics = _asStringMap(response.data?['analytics']);
      final reminders = _asStringMap(response.data?['reminders']);

      if (summary.isEmpty) {
        throw const FormatException(
          'Respons dashboard tidak memiliki summary.',
        );
      }

      return DashboardSummary.fromJson(summary, analytics, reminders);
    } on DioException catch (error, stackTrace) {
      AppLogger.logError(
        'DASHBOARD_API',
        error,
        stackTrace: stackTrace,
        message:
            'GET /dashboard gagal | status=${error.response?.statusCode} | response=${error.response?.data}',
      );
      rethrow;
    }
  }
}

class DashboardSummary {
  const DashboardSummary({
    required this.totalTables,
    required this.availableTables,
    required this.occupiedTables,
    required this.openBills,
    required this.readyToPayBills,
    required this.todaySales,
    required this.todayBills,
    required this.averageBill,
    required this.salesGrowthPercent,
    required this.salesTrend,
    required this.topItems,
    required this.paymentMethods,
    required this.billTypes,
    required this.inventory,
    required this.stationLoad,
    required this.reminders,
    required this.branchComparison,
  });

  final int totalTables;
  final int availableTables;
  final int occupiedTables;
  final int openBills;
  final int readyToPayBills;
  final double todaySales;
  final int todayBills;
  final double averageBill;
  final double salesGrowthPercent;
  final List<DashboardTrendPoint> salesTrend;
  final List<DashboardTopItem> topItems;
  final List<DashboardPaymentMethod> paymentMethods;
  final List<DashboardBillType> billTypes;
  final DashboardInventorySnapshot inventory;
  final DashboardStationLoad stationLoad;
  final DashboardReminderPayload reminders;
  final DashboardBranchComparison branchComparison;

  factory DashboardSummary.fromJson(
    Map<String, dynamic> summary,
    Map<String, dynamic> analytics,
    Map<String, dynamic> reminders,
  ) {
    return DashboardSummary(
      totalTables: _asInt(summary['total_tables']),
      availableTables: _asInt(summary['available_tables']),
      occupiedTables: _asInt(summary['occupied_tables']),
      openBills: _asInt(summary['open_bills']),
      readyToPayBills: _asInt(summary['ready_to_pay_bills']),
      todaySales: _asDouble(summary['today_sales']),
      todayBills: _asInt(summary['today_bills']),
      averageBill: _asDouble(summary['average_bill']),
      salesGrowthPercent: _asDouble(summary['sales_growth_percent']),
      salesTrend: _asMapList(
        analytics['sales_trend'],
      ).map(DashboardTrendPoint.fromJson).toList(),
      topItems: _asMapList(
        analytics['top_items'],
      ).map(DashboardTopItem.fromJson).toList(),
      paymentMethods: _asMapList(
        analytics['payment_methods'],
      ).map(DashboardPaymentMethod.fromJson).toList(),
      billTypes: _asMapList(
        analytics['bill_types'],
      ).map(DashboardBillType.fromJson).toList(),
      inventory: DashboardInventorySnapshot.fromJson({
        ...summary,
        ..._asStringMap(analytics['inventory']),
      }),
      stationLoad: DashboardStationLoad.fromJson(
        _asStringMap(analytics['station_load']),
      ),
      reminders: DashboardReminderPayload.fromJson(reminders),
      branchComparison: DashboardBranchComparison.fromJson(
        _asStringMap(analytics['branch_comparison']),
      ),
    );
  }
}

class DashboardBranchComparison {
  const DashboardBranchComparison({required this.branches});

  final List<DashboardBranchMetric> branches;

  factory DashboardBranchComparison.fromJson(Map<String, dynamic> json) {
    return DashboardBranchComparison(
      branches: _asMapList(
        json['branches'],
      ).map(DashboardBranchMetric.fromJson).toList(growable: false),
    );
  }
}

class DashboardBranchMetric {
  const DashboardBranchMetric({
    required this.name,
    required this.netSales,
    required this.paidBillsCount,
  });

  final String name;
  final double netSales;
  final int paidBillsCount;

  factory DashboardBranchMetric.fromJson(Map<String, dynamic> json) {
    return DashboardBranchMetric(
      name: json['branch_name']?.toString() ?? '-',
      netSales: _asDouble(json['net_sales']),
      paidBillsCount: _asInt(json['paid_bills_count']),
    );
  }
}

class DashboardInventorySnapshot {
  const DashboardInventorySnapshot({
    required this.stockItemsCount,
    required this.lowStockItemsCount,
    required this.outOfStockItemsCount,
    required this.inventoryAssetValue,
    required this.openShoppingNotesCount,
    required this.shoppingEstimateTotal,
    required this.todayPurchaseTotal,
    required this.todayEstimatedCogs,
    required this.todayEstimatedProfit,
  });

  final int stockItemsCount;
  final int lowStockItemsCount;
  final int outOfStockItemsCount;
  final double inventoryAssetValue;
  final int openShoppingNotesCount;
  final double shoppingEstimateTotal;
  final double todayPurchaseTotal;
  final double todayEstimatedCogs;
  final double todayEstimatedProfit;

  factory DashboardInventorySnapshot.fromJson(Map<String, dynamic> json) {
    return DashboardInventorySnapshot(
      stockItemsCount: _asInt(json['stock_items_count']),
      lowStockItemsCount: _asInt(json['low_stock_items_count']),
      outOfStockItemsCount: _asInt(json['out_of_stock_items_count']),
      inventoryAssetValue: _asDouble(json['inventory_asset_value']),
      openShoppingNotesCount: _asInt(json['open_shopping_notes_count']),
      shoppingEstimateTotal: _asDouble(json['shopping_estimate_total']),
      todayPurchaseTotal: _asDouble(json['today_purchase_total']),
      todayEstimatedCogs: _asDouble(json['today_estimated_cogs']),
      todayEstimatedProfit: _asDouble(json['today_estimated_profit']),
    );
  }
}

class DashboardReminderPayload {
  const DashboardReminderPayload({
    required this.settings,
    required this.summary,
    required this.items,
  });

  final DashboardReminderSettings settings;
  final DashboardReminderSummary summary;
  final List<DashboardReminderItem> items;

  factory DashboardReminderPayload.fromJson(Map<String, dynamic> json) {
    return DashboardReminderPayload(
      settings: DashboardReminderSettings.fromJson(
        _asStringMap(json['settings']),
      ),
      summary: DashboardReminderSummary.fromJson(_asStringMap(json['summary'])),
      items: _asMapList(
        json['items'],
      ).map(DashboardReminderItem.fromJson).toList(),
    );
  }
}

class DashboardReminderSettings {
  const DashboardReminderSettings({
    required this.reservationEnabled,
    required this.reservationLeadMinutes,
    required this.eventEnabled,
    required this.eventLeadMinutes,
    required this.dashboardLimit,
  });

  final bool reservationEnabled;
  final int reservationLeadMinutes;
  final bool eventEnabled;
  final int eventLeadMinutes;
  final int dashboardLimit;

  factory DashboardReminderSettings.fromJson(Map<String, dynamic> json) {
    return DashboardReminderSettings(
      reservationEnabled: _asBool(
        json['reservation_reminders_enabled'],
        fallback: true,
      ),
      reservationLeadMinutes: _asInt(
        json['reservation_reminder_minutes_before'],
      ),
      eventEnabled: _asBool(json['event_reminders_enabled'], fallback: true),
      eventLeadMinutes: _asInt(json['event_reminder_minutes_before'] ?? 1440),
      dashboardLimit: _asInt(json['dashboard_reminder_limit']),
    );
  }
}

class DashboardReminderSummary {
  const DashboardReminderSummary({
    required this.reservationDueCount,
    required this.reservationOverdueCount,
    required this.eventDueCount,
    required this.eventPaymentDueCount,
    required this.totalDueCount,
  });

  final int reservationDueCount;
  final int reservationOverdueCount;
  final int eventDueCount;
  final int eventPaymentDueCount;
  final int totalDueCount;

  factory DashboardReminderSummary.fromJson(Map<String, dynamic> json) {
    return DashboardReminderSummary(
      reservationDueCount: _asInt(json['reservation_due_count']),
      reservationOverdueCount: _asInt(json['reservation_overdue_count']),
      eventDueCount: _asInt(json['event_due_count']),
      eventPaymentDueCount: _asInt(json['event_payment_due_count']),
      totalDueCount: _asInt(json['total_due_count']),
    );
  }
}

class DashboardReminderItem {
  const DashboardReminderItem({
    required this.type,
    required this.id,
    required this.code,
    required this.title,
    required this.subtitle,
    required this.customerName,
    required this.tableCode,
    required this.tableName,
    required this.guestCount,
    required this.status,
    required this.scheduledAt,
    required this.minutesRemaining,
    required this.priority,
    required this.notes,
    required this.actionRoute,
  });

  final String type;
  final int id;
  final String code;
  final String title;
  final String subtitle;
  final String? customerName;
  final String? tableCode;
  final String? tableName;
  final int guestCount;
  final String status;
  final DateTime? scheduledAt;
  final int? minutesRemaining;
  final String priority;
  final String? notes;
  final String actionRoute;

  bool get isReservation => type == 'reservation';
  bool get isEvent => type == 'event';
  bool get isEventPayment => type == 'event_payment';
  bool get isOverdue => priority == 'overdue';
  bool get isSoon => priority == 'soon';

  factory DashboardReminderItem.fromJson(Map<String, dynamic> json) {
    return DashboardReminderItem(
      type: json['type']?.toString() ?? 'reservation',
      id: _asInt(json['id']),
      code: json['code']?.toString() ?? '-',
      title: json['title']?.toString() ?? '-',
      subtitle: json['subtitle']?.toString() ?? '-',
      customerName: json['customer_name']?.toString(),
      tableCode: json['table_code']?.toString(),
      tableName: json['table_name']?.toString(),
      guestCount: _asInt(json['guest_count']),
      status: json['status']?.toString() ?? '-',
      scheduledAt: DateTime.tryParse(json['scheduled_at']?.toString() ?? ''),
      minutesRemaining: json['minutes_remaining'] == null
          ? null
          : _asInt(json['minutes_remaining']),
      priority: json['priority']?.toString() ?? 'upcoming',
      notes: json['notes']?.toString(),
      actionRoute: json['action_route']?.toString() ?? '/dashboard',
    );
  }
}

class DashboardTrendPoint {
  const DashboardTrendPoint({
    required this.date,
    required this.label,
    required this.netSales,
    required this.paidBillsCount,
  });

  final String date;
  final String label;
  final double netSales;
  final int paidBillsCount;

  factory DashboardTrendPoint.fromJson(Map<String, dynamic> json) {
    return DashboardTrendPoint(
      date: json['date']?.toString() ?? '-',
      label: json['label']?.toString() ?? '-',
      netSales: _asDouble(json['net_sales']),
      paidBillsCount: _asInt(json['paid_bills_count']),
    );
  }
}

class DashboardTopItem {
  const DashboardTopItem({
    required this.menuName,
    required this.stationType,
    required this.qtySold,
    required this.grossTotal,
  });

  final String menuName;
  final String stationType;
  final int qtySold;
  final double grossTotal;

  factory DashboardTopItem.fromJson(Map<String, dynamic> json) {
    return DashboardTopItem(
      menuName: json['menu_name']?.toString() ?? '-',
      stationType: json['station_type']?.toString() ?? 'GENERAL',
      qtySold: _asInt(json['qty_sold']),
      grossTotal: _asDouble(json['gross_total']),
    );
  }
}

class DashboardPaymentMethod {
  const DashboardPaymentMethod({
    required this.paymentMethod,
    required this.total,
  });

  final String paymentMethod;
  final double total;

  factory DashboardPaymentMethod.fromJson(Map<String, dynamic> json) {
    return DashboardPaymentMethod(
      paymentMethod: json['payment_method']?.toString() ?? '-',
      total: _asDouble(json['total']),
    );
  }
}

class DashboardBillType {
  const DashboardBillType({
    required this.billType,
    required this.billsCount,
    required this.grossTotal,
  });

  final String billType;
  final int billsCount;
  final double grossTotal;

  factory DashboardBillType.fromJson(Map<String, dynamic> json) {
    return DashboardBillType(
      billType: json['bill_type']?.toString() ?? '-',
      billsCount: _asInt(json['bills_count']),
      grossTotal: _asDouble(json['gross_total']),
    );
  }
}

class DashboardStationLoad {
  const DashboardStationLoad({
    required this.kitchen,
    required this.bar,
    required this.waiter,
  });

  final DashboardStationStatus kitchen;
  final DashboardStationStatus bar;
  final DashboardWaiterStatus waiter;

  factory DashboardStationLoad.fromJson(Map<String, dynamic> json) {
    return DashboardStationLoad(
      kitchen: DashboardStationStatus.fromJson(_asStringMap(json['kitchen'])),
      bar: DashboardStationStatus.fromJson(_asStringMap(json['bar'])),
      waiter: DashboardWaiterStatus.fromJson(_asStringMap(json['waiter'])),
    );
  }
}

Map<String, dynamic> _asStringMap(Object? value) {
  if (value is Map<String, dynamic>) {
    return value;
  }
  if (value is Map) {
    return value.map((key, item) => MapEntry(key.toString(), item));
  }
  return const <String, dynamic>{};
}

List<Map<String, dynamic>> _asMapList(Object? value) {
  final Iterable<Object?> items;
  if (value is List) {
    items = value.cast<Object?>();
  } else if (value is Map) {
    // Older/cached Laravel payloads can preserve numeric keys and become {}.
    items = value.values.cast<Object?>();
  } else {
    return const <Map<String, dynamic>>[];
  }

  return items
      .whereType<Map>()
      .map((item) => _asStringMap(item))
      .toList(growable: false);
}

class DashboardStationStatus {
  const DashboardStationStatus({
    required this.waitingCount,
    required this.processingCount,
    required this.readyCount,
  });

  final int waitingCount;
  final int processingCount;
  final int readyCount;

  factory DashboardStationStatus.fromJson(Map<String, dynamic> json) {
    return DashboardStationStatus(
      waitingCount: _asInt(json['waiting_count']),
      processingCount: _asInt(json['processing_count']),
      readyCount: _asInt(json['ready_count']),
    );
  }
}

class DashboardWaiterStatus {
  const DashboardWaiterStatus({
    required this.readyToServeCount,
    required this.servedTodayCount,
  });

  final int readyToServeCount;
  final int servedTodayCount;

  factory DashboardWaiterStatus.fromJson(Map<String, dynamic> json) {
    return DashboardWaiterStatus(
      readyToServeCount: _asInt(json['ready_to_serve_count']),
      servedTodayCount: _asInt(json['served_today_count']),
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

double _asDouble(Object? value) {
  if (value is num) {
    return value.toDouble();
  }

  if (value is String) {
    return double.tryParse(value) ?? 0;
  }

  return 0;
}

bool _asBool(Object? value, {bool fallback = false}) {
  if (value is bool) {
    return value;
  }

  if (value is num) {
    return value != 0;
  }

  if (value is String) {
    final normalized = value.trim().toLowerCase();
    if (normalized == 'true' || normalized == '1') {
      return true;
    }
    if (normalized == 'false' || normalized == '0') {
      return false;
    }
  }

  return fallback;
}
