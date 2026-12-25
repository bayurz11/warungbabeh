import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:restopos_mobile/app/network/api_client.dart';

final ownerRepositoryProvider = Provider<OwnerRepository>((ref) {
  return OwnerRepository(ref.watch(authorizedDioProvider));
});

class OwnerRepository {
  const OwnerRepository(this._dio);

  final Dio _dio;

  Future<SalesSummaryReport> fetchSalesSummary({
    required String dateFrom,
    required String dateTo,
  }) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/reports/sales-summary',
      queryParameters: {'date_from': dateFrom, 'date_to': dateTo},
    );

    final data = response.data ?? const {};

    return SalesSummaryReport.fromJson(data);
  }

  Future<List<int>> downloadSalesSummaryCsv({
    required String dateFrom,
    required String dateTo,
  }) async {
    final response = await _dio.get<List<int>>(
      '/reports/sales-summary/export',
      queryParameters: {'date_from': dateFrom, 'date_to': dateTo},
      options: Options(responseType: ResponseType.bytes),
    );

    return response.data ?? const <int>[];
  }

  Future<List<int>> downloadSalesSummaryExcel({
    required String dateFrom,
    required String dateTo,
  }) async {
    final response = await _dio.get<List<int>>(
      '/reports/sales-summary/export-excel',
      queryParameters: {'date_from': dateFrom, 'date_to': dateTo},
      options: Options(responseType: ResponseType.bytes),
    );

    return response.data ?? const <int>[];
  }

  Future<AuditLogPage> fetchAuditLogs({
    required String dateFrom,
    required String dateTo,
    int perPage = 20,
  }) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/audit-logs',
      queryParameters: {
        'date_from': dateFrom,
        'date_to': dateTo,
        'per_page': perPage,
      },
    );

    final data = response.data ?? const {};

    return AuditLogPage.fromJson(data);
  }
}

class SalesSummaryReport {
  const SalesSummaryReport({
    required this.dateFrom,
    required this.dateTo,
    required this.periodDays,
    required this.summary,
    required this.comparison,
    required this.paymentMethods,
    required this.billTypes,
    required this.topItems,
    required this.categorySales,
    required this.dailyTrend,
    required this.topTables,
    required this.hourlyTrend,
    required this.topCustomers,
    required this.branchComparison,
  });

  final String dateFrom;
  final String dateTo;
  final int periodDays;
  final SalesSummaryMetrics summary;
  final SalesSummaryComparison comparison;
  final List<SalesPaymentMethod> paymentMethods;
  final List<SalesBillType> billTypes;
  final List<SalesTopItem> topItems;
  final List<SalesCategorySale> categorySales;
  final List<SalesTrendPoint> dailyTrend;
  final List<SalesTopTable> topTables;
  final List<SalesHourlyPoint> hourlyTrend;
  final List<SalesTopCustomer> topCustomers;
  final OrganizationBranchComparison branchComparison;

  factory SalesSummaryReport.fromJson(Map<String, dynamic> json) {
    final filters = json['filters'] as Map<String, dynamic>? ?? const {};

    return SalesSummaryReport(
      dateFrom: filters['date_from']?.toString() ?? '',
      dateTo: filters['date_to']?.toString() ?? '',
      periodDays: _toInt(filters['period_days']),
      summary: SalesSummaryMetrics.fromJson(
        json['summary'] as Map<String, dynamic>? ?? const {},
      ),
      comparison: SalesSummaryComparison.fromJson(
        json['comparison'] as Map<String, dynamic>? ?? const {},
      ),
      paymentMethods: (json['payment_methods'] as List<dynamic>? ?? const [])
          .map(
            (item) => SalesPaymentMethod.fromJson(item as Map<String, dynamic>),
          )
          .toList(),
      billTypes: (json['bill_types'] as List<dynamic>? ?? const [])
          .map((item) => SalesBillType.fromJson(item as Map<String, dynamic>))
          .toList(),
      topItems: (json['top_items'] as List<dynamic>? ?? const [])
          .map((item) => SalesTopItem.fromJson(item as Map<String, dynamic>))
          .toList(),
      categorySales: (json['category_sales'] as List<dynamic>? ?? const [])
          .map(
            (item) => SalesCategorySale.fromJson(item as Map<String, dynamic>),
          )
          .toList(),
      dailyTrend: (json['daily_trend'] as List<dynamic>? ?? const [])
          .map((item) => SalesTrendPoint.fromJson(item as Map<String, dynamic>))
          .toList(),
      topTables: (json['top_tables'] as List<dynamic>? ?? const [])
          .map((item) => SalesTopTable.fromJson(item as Map<String, dynamic>))
          .toList(),
      hourlyTrend: (json['hourly_trend'] as List<dynamic>? ?? const [])
          .map(
            (item) => SalesHourlyPoint.fromJson(item as Map<String, dynamic>),
          )
          .toList(),
      topCustomers: (json['top_customers'] as List<dynamic>? ?? const [])
          .map(
            (item) => SalesTopCustomer.fromJson(item as Map<String, dynamic>),
          )
          .toList(),
      branchComparison: OrganizationBranchComparison.fromJson(
        json['organization_branch_comparison'] as Map<String, dynamic>? ??
            const {},
      ),
    );
  }
}

class OrganizationBranchComparison {
  const OrganizationBranchComparison({
    required this.branchesCount,
    required this.netSales,
    required this.paidBillsCount,
    required this.branches,
  });

  final int branchesCount;
  final double netSales;
  final int paidBillsCount;
  final List<BranchSalesMetric> branches;

  factory OrganizationBranchComparison.fromJson(Map<String, dynamic> json) {
    final summary = json['summary'] as Map<String, dynamic>? ?? const {};
    return OrganizationBranchComparison(
      branchesCount: _toInt(summary['branches_count']),
      netSales: _toDouble(summary['net_sales']),
      paidBillsCount: _toInt(summary['paid_bills_count']),
      branches: (json['branches'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(BranchSalesMetric.fromJson)
          .toList(),
    );
  }
}

class BranchSalesMetric {
  const BranchSalesMetric({
    required this.id,
    required this.code,
    required this.name,
    required this.netSales,
    required this.paidBillsCount,
    required this.averageBill,
  });

  final int id;
  final String code;
  final String name;
  final double netSales;
  final int paidBillsCount;
  final double averageBill;

  factory BranchSalesMetric.fromJson(Map<String, dynamic> json) {
    return BranchSalesMetric(
      id: _toInt(json['branch_id']),
      code: json['branch_code']?.toString() ?? '-',
      name: json['branch_name']?.toString() ?? '-',
      netSales: _toDouble(json['net_sales']),
      paidBillsCount: _toInt(json['paid_bills_count']),
      averageBill: _toDouble(json['average_bill']),
    );
  }
}

class SalesSummaryComparison {
  const SalesSummaryComparison({
    required this.previousPeriod,
    required this.netSales,
    required this.paidBillsCount,
    required this.averageBill,
    required this.estimatedProfit,
    required this.refundTotal,
  });

  final SalesPreviousPeriod previousPeriod;
  final SalesComparisonMetric netSales;
  final SalesComparisonMetric paidBillsCount;
  final SalesComparisonMetric averageBill;
  final SalesComparisonMetric estimatedProfit;
  final SalesComparisonMetric refundTotal;

  factory SalesSummaryComparison.fromJson(Map<String, dynamic> json) {
    return SalesSummaryComparison(
      previousPeriod: SalesPreviousPeriod.fromJson(
        json['previous_period'] as Map<String, dynamic>? ?? const {},
      ),
      netSales: SalesComparisonMetric.fromJson(
        json['net_sales'] as Map<String, dynamic>? ?? const {},
      ),
      paidBillsCount: SalesComparisonMetric.fromJson(
        json['paid_bills_count'] as Map<String, dynamic>? ?? const {},
      ),
      averageBill: SalesComparisonMetric.fromJson(
        json['average_bill'] as Map<String, dynamic>? ?? const {},
      ),
      estimatedProfit: SalesComparisonMetric.fromJson(
        json['estimated_profit'] as Map<String, dynamic>? ?? const {},
      ),
      refundTotal: SalesComparisonMetric.fromJson(
        json['refund_total'] as Map<String, dynamic>? ?? const {},
      ),
    );
  }
}

class SalesPreviousPeriod {
  const SalesPreviousPeriod({
    required this.dateFrom,
    required this.dateTo,
    required this.grossSales,
    required this.refundTotal,
    required this.netSales,
    required this.purchaseTotal,
    required this.estimatedCogs,
    required this.estimatedProfit,
    required this.paidBillsCount,
    required this.averageBill,
  });

  final String dateFrom;
  final String dateTo;
  final double grossSales;
  final double refundTotal;
  final double netSales;
  final double purchaseTotal;
  final double estimatedCogs;
  final double estimatedProfit;
  final int paidBillsCount;
  final double averageBill;

  factory SalesPreviousPeriod.fromJson(Map<String, dynamic> json) {
    return SalesPreviousPeriod(
      dateFrom: json['date_from']?.toString() ?? '',
      dateTo: json['date_to']?.toString() ?? '',
      grossSales: _toDouble(json['gross_sales']),
      refundTotal: _toDouble(json['refund_total']),
      netSales: _toDouble(json['net_sales']),
      purchaseTotal: _toDouble(json['purchase_total']),
      estimatedCogs: _toDouble(json['estimated_cogs']),
      estimatedProfit: _toDouble(json['estimated_profit']),
      paidBillsCount: _toInt(json['paid_bills_count']),
      averageBill: _toDouble(json['average_bill']),
    );
  }
}

class SalesComparisonMetric {
  const SalesComparisonMetric({
    required this.current,
    required this.previous,
    required this.delta,
    required this.deltaPercent,
    required this.direction,
  });

  final double current;
  final double previous;
  final double delta;
  final double deltaPercent;
  final String direction;

  factory SalesComparisonMetric.fromJson(Map<String, dynamic> json) {
    return SalesComparisonMetric(
      current: _toDouble(json['current']),
      previous: _toDouble(json['previous']),
      delta: _toDouble(json['delta']),
      deltaPercent: _toDouble(json['delta_percent']),
      direction: json['direction']?.toString() ?? 'flat',
    );
  }
}

class SalesSummaryMetrics {
  const SalesSummaryMetrics({
    required this.grossSales,
    required this.refundTotal,
    required this.voidTotal,
    required this.netSales,
    required this.purchaseTotal,
    required this.estimatedCogs,
    required this.estimatedProfit,
    required this.paidBillsCount,
    required this.refundedBillsCount,
    required this.averageBill,
  });

  final double grossSales;
  final double refundTotal;
  final double voidTotal;
  final double netSales;
  final double purchaseTotal;
  final double estimatedCogs;
  final double estimatedProfit;
  final int paidBillsCount;
  final int refundedBillsCount;
  final double averageBill;

  factory SalesSummaryMetrics.fromJson(Map<String, dynamic> json) {
    return SalesSummaryMetrics(
      grossSales: _toDouble(json['gross_sales']),
      refundTotal: _toDouble(json['refund_total']),
      voidTotal: _toDouble(json['void_total']),
      netSales: _toDouble(json['net_sales']),
      purchaseTotal: _toDouble(json['purchase_total']),
      estimatedCogs: _toDouble(json['estimated_cogs']),
      estimatedProfit: _toDouble(json['estimated_profit']),
      paidBillsCount: _toInt(json['paid_bills_count']),
      refundedBillsCount: _toInt(json['refunded_bills_count']),
      averageBill: _toDouble(json['average_bill']),
    );
  }
}

class SalesPaymentMethod {
  const SalesPaymentMethod({
    required this.paymentMethod,
    required this.grossTotal,
    required this.refundTotal,
    required this.voidTotal,
    required this.netTotal,
    required this.paymentsCount,
  });

  final String paymentMethod;
  final double grossTotal;
  final double refundTotal;
  final double voidTotal;
  final double netTotal;
  final int paymentsCount;

  factory SalesPaymentMethod.fromJson(Map<String, dynamic> json) {
    return SalesPaymentMethod(
      paymentMethod: json['payment_method']?.toString() ?? '-',
      grossTotal: _toDouble(json['gross_total']),
      refundTotal: _toDouble(json['refund_total']),
      voidTotal: _toDouble(json['void_total']),
      netTotal: _toDouble(json['net_total']),
      paymentsCount: _toInt(json['payments_count']),
    );
  }
}

class SalesBillType {
  const SalesBillType({
    required this.billType,
    required this.grossTotal,
    required this.billsCount,
  });

  final String billType;
  final double grossTotal;
  final int billsCount;

  factory SalesBillType.fromJson(Map<String, dynamic> json) {
    return SalesBillType(
      billType: json['bill_type']?.toString() ?? '-',
      grossTotal: _toDouble(json['gross_total']),
      billsCount: _toInt(json['bills_count']),
    );
  }
}

class SalesTopItem {
  const SalesTopItem({
    required this.menuId,
    required this.menuName,
    required this.totalQty,
    required this.grossTotal,
  });

  final int menuId;
  final String menuName;
  final int totalQty;
  final double grossTotal;

  factory SalesTopItem.fromJson(Map<String, dynamic> json) {
    return SalesTopItem(
      menuId: _toInt(json['menu_id']),
      menuName: json['menu_name']?.toString() ?? '-',
      totalQty: _toInt(json['total_qty']),
      grossTotal: _toDouble(json['gross_total']),
    );
  }
}

class SalesTrendPoint {
  const SalesTrendPoint({
    required this.date,
    required this.grossTotal,
    required this.refundTotal,
    required this.netTotal,
    required this.paidBillsCount,
  });

  final String date;
  final double grossTotal;
  final double refundTotal;
  final double netTotal;
  final int paidBillsCount;

  factory SalesTrendPoint.fromJson(Map<String, dynamic> json) {
    return SalesTrendPoint(
      date: json['date']?.toString() ?? '',
      grossTotal: _toDouble(json['gross_total']),
      refundTotal: _toDouble(json['refund_total']),
      netTotal: _toDouble(json['net_total']),
      paidBillsCount: _toInt(json['paid_bills_count']),
    );
  }
}

class SalesCategorySale {
  const SalesCategorySale({
    required this.categoryName,
    required this.billsCount,
    required this.totalQty,
    required this.grossTotal,
  });

  final String categoryName;
  final int billsCount;
  final int totalQty;
  final double grossTotal;

  factory SalesCategorySale.fromJson(Map<String, dynamic> json) {
    return SalesCategorySale(
      categoryName: json['category_name']?.toString() ?? '-',
      billsCount: _toInt(json['bills_count']),
      totalQty: _toInt(json['total_qty']),
      grossTotal: _toDouble(json['gross_total']),
    );
  }
}

class SalesTopTable {
  const SalesTopTable({
    required this.tableId,
    required this.tableCode,
    required this.tableName,
    required this.grossTotal,
    required this.billsCount,
  });

  final int tableId;
  final String? tableCode;
  final String? tableName;
  final double grossTotal;
  final int billsCount;

  factory SalesTopTable.fromJson(Map<String, dynamic> json) {
    return SalesTopTable(
      tableId: _toInt(json['table_id']),
      tableCode: json['table_code']?.toString(),
      tableName: json['table_name']?.toString(),
      grossTotal: _toDouble(json['gross_total']),
      billsCount: _toInt(json['bills_count']),
    );
  }
}

class SalesHourlyPoint {
  const SalesHourlyPoint({
    required this.hour,
    required this.hourLabel,
    required this.grossTotal,
    required this.paidBillsCount,
  });

  final int hour;
  final String hourLabel;
  final double grossTotal;
  final int paidBillsCount;

  factory SalesHourlyPoint.fromJson(Map<String, dynamic> json) {
    return SalesHourlyPoint(
      hour: _toInt(json['hour']),
      hourLabel: json['hour_label']?.toString() ?? '-',
      grossTotal: _toDouble(json['gross_total']),
      paidBillsCount: _toInt(json['paid_bills_count']),
    );
  }
}

class SalesTopCustomer {
  const SalesTopCustomer({
    required this.customerName,
    required this.grossTotal,
    required this.billsCount,
    required this.averageBill,
  });

  final String customerName;
  final double grossTotal;
  final int billsCount;
  final double averageBill;

  factory SalesTopCustomer.fromJson(Map<String, dynamic> json) {
    return SalesTopCustomer(
      customerName: json['customer_name']?.toString() ?? '-',
      grossTotal: _toDouble(json['gross_total']),
      billsCount: _toInt(json['bills_count']),
      averageBill: _toDouble(json['average_bill']),
    );
  }
}

class AuditLogPage {
  const AuditLogPage({
    required this.data,
    required this.currentPage,
    required this.lastPage,
    required this.total,
  });

  final List<AuditLogEntry> data;
  final int currentPage;
  final int lastPage;
  final int total;

  factory AuditLogPage.fromJson(Map<String, dynamic> json) {
    return AuditLogPage(
      data: (json['data'] as List<dynamic>? ?? const [])
          .map((item) => AuditLogEntry.fromJson(item as Map<String, dynamic>))
          .toList(),
      currentPage: _toInt(json['current_page']),
      lastPage: _toInt(json['last_page']),
      total: _toInt(json['total']),
    );
  }
}

class AuditLogEntry {
  const AuditLogEntry({
    required this.id,
    required this.userName,
    required this.username,
    required this.roleName,
    required this.action,
    required this.entityType,
    required this.entityId,
    required this.reason,
    required this.loggedAt,
  });

  final int id;
  final String? userName;
  final String? username;
  final String? roleName;
  final String action;
  final String entityType;
  final int entityId;
  final String? reason;
  final DateTime? loggedAt;

  factory AuditLogEntry.fromJson(Map<String, dynamic> json) {
    return AuditLogEntry(
      id: _toInt(json['id']),
      userName: json['user_name']?.toString(),
      username: json['username']?.toString(),
      roleName: json['role_name']?.toString(),
      action: json['action']?.toString() ?? '-',
      entityType: json['entity_type']?.toString() ?? '-',
      entityId: _toInt(json['entity_id']),
      reason: json['reason']?.toString(),
      loggedAt: _toDateTime(json['logged_at']),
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
  if (value is String && value.isNotEmpty) {
    return DateTime.tryParse(value);
  }

  return null;
}
