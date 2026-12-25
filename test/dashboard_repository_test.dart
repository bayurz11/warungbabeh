import 'package:flutter_test/flutter_test.dart';
import 'package:restopos_mobile/features/dashboard/data/dashboard_repository.dart';

void main() {
  group('DashboardSummary.fromJson', () {
    test('menerima koleksi analytics berbentuk object dari cache lama', () {
      final summary = DashboardSummary.fromJson(
        const <String, dynamic>{'total_tables': 4},
        <String, dynamic>{
          'sales_trend': {
            '0': {
              'date': '2026-07-18',
              'label': '18 Jul',
              'net_sales': 42000,
              'paid_bills_count': 1,
            },
          },
          'top_items': {
            '3': {
              'menu_name': 'Ayam Bakar',
              'station_type': 'KITCHEN',
              'qty_sold': 2,
              'gross_total': 64000,
            },
          },
          'payment_methods': const <String, dynamic>{},
          'bill_types': const <String, dynamic>{},
        },
        <String, dynamic>{
          'items': {
            '4': {
              'type': 'reservation',
              'id': 4,
              'title': 'Reservasi akan datang',
            },
          },
        },
      );

      expect(summary.totalTables, 4);
      expect(summary.salesTrend.single.netSales, 42000);
      expect(summary.topItems.single.menuName, 'Ayam Bakar');
      expect(summary.paymentMethods, isEmpty);
      expect(summary.reminders.items.single.id, 4);
    });

    test('mengabaikan koleksi null atau item yang bukan object', () {
      final summary = DashboardSummary.fromJson(
        const <String, dynamic>{},
        const <String, dynamic>{
          'sales_trend': null,
          'top_items': ['tidak-valid'],
        },
        const <String, dynamic>{'items': 'tidak-valid'},
      );

      expect(summary.salesTrend, isEmpty);
      expect(summary.topItems, isEmpty);
      expect(summary.reminders.items, isEmpty);
    });
  });
}
