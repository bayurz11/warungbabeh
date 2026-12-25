import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:restopos_mobile/app/network/api_client.dart';
import 'package:restopos_mobile/app/session/access_profile.dart';
import 'package:restopos_mobile/app/session/session_controller.dart';
import 'package:restopos_mobile/app/theme/app_theme.dart';
import 'package:restopos_mobile/features/auth/data/models/app_session.dart';
import 'package:restopos_mobile/features/auth/presentation/login_screen.dart';
import 'package:restopos_mobile/features/bills/presentation/bill_detail_screen.dart';
import 'package:restopos_mobile/features/bills/presentation/bill_history_screen.dart';
import 'package:restopos_mobile/features/bills/presentation/bills_screen.dart';
import 'package:restopos_mobile/features/dashboard/presentation/dashboard_screen.dart';
import 'package:restopos_mobile/features/dashboard/presentation/all_features_screen.dart';
import 'package:restopos_mobile/features/notifications/presentation/notifications_screen.dart';
import 'package:restopos_mobile/features/operations/presentation/operations_queue_screen.dart';
import 'package:restopos_mobile/features/orders/presentation/add_order_screen.dart';
import 'package:restopos_mobile/features/orders/presentation/new_order_screen.dart';
import 'package:restopos_mobile/features/owner/presentation/audit_logs_screen.dart';
import 'package:restopos_mobile/features/owner/presentation/sales_summary_screen.dart';
import 'package:restopos_mobile/features/payments/presentation/payment_screen.dart';
import 'package:restopos_mobile/features/printing/presentation/receipt_preview_screen.dart';
import 'package:restopos_mobile/features/qr_orders/presentation/qr_orders_screen.dart';
import 'package:restopos_mobile/features/settings/presentation/master_data_categories_screen.dart';
import 'package:restopos_mobile/features/settings/presentation/branch_management_screen.dart';
import 'package:restopos_mobile/features/settings/presentation/customer_purchase_history_screen.dart';
import 'package:restopos_mobile/features/settings/presentation/master_data_customers_screen.dart';
import 'package:restopos_mobile/features/settings/presentation/master_data_ingredients_screen.dart';
import 'package:restopos_mobile/features/settings/presentation/master_data_menus_screen.dart';
import 'package:restopos_mobile/features/settings/presentation/master_data_reservations_screen.dart';
import 'package:restopos_mobile/features/settings/presentation/master_data_screen.dart';
import 'package:restopos_mobile/features/settings/presentation/master_data_shopping_notes_screen.dart';
import 'package:restopos_mobile/features/settings/presentation/master_data_tables_screen.dart';
import 'package:restopos_mobile/features/settings/presentation/printer_connections_screen.dart';
import 'package:restopos_mobile/features/settings/presentation/reminder_settings_screen.dart';
import 'package:restopos_mobile/features/settings/presentation/restaurant_profile_screen.dart';
import 'package:restopos_mobile/features/settings/presentation/settings_screen.dart';
import 'package:restopos_mobile/features/settings/presentation/table_qr_screen.dart';
import 'package:restopos_mobile/features/settings/presentation/user_management_screen.dart';
import 'package:restopos_mobile/features/tables/presentation/tables_screen.dart';

typedef _ScreenBuilder = Widget Function();

class _ScreenCase {
  const _ScreenCase(this.name, this.builder);

  final String name;
  final _ScreenBuilder builder;
}

class _Viewport {
  const _Viewport(this.name, this.size);

  final String name;
  final Size size;
}

const _permissions = <String>[
  'auth.login',
  'dashboard.view',
  'settings.view',
  'settings.manage',
  'branches.view',
  'branches.manage',
  'users.view',
  'users.manage',
  'tables.view',
  'tables.update-status',
  'tables.manage',
  'menus.view',
  'menus.manage',
  'customers.view',
  'customers.manage',
  'reservations.view',
  'reservations.manage',
  'reservations.operate',
  'deposits.manage',
  'bills.view',
  'bills.create',
  'bills.manage',
  'bills.transfer',
  'bills.merge',
  'bills.split',
  'bills.reopen',
  'bills.void',
  'bills.refund',
  'orders.create',
  'qr-orders.approve',
  'orders.update-status',
  'orders.serve',
  'payments.create',
  'payments.void',
  'prints.view',
  'prints.create',
  'reports.view',
];

const _session = AppSession(
  token: 'responsive-test-token',
  user: AuthUser(
    id: 1,
    name: 'Owner Test',
    username: 'owner',
    email: 'owner@example.test',
    roles: ['Owner'],
    permissions: _permissions,
  ),
);

final _viewports = <_Viewport>[
  const _Viewport('mobile', Size(390, 844)),
  const _Viewport('tablet', Size(1024, 768)),
  const _Viewport('windows', Size(1440, 900)),
];

final _screens = <_ScreenCase>[
  const _ScreenCase('login', LoginScreen.new),
  const _ScreenCase('dashboard', DashboardScreen.new),
  const _ScreenCase('all features', AllFeaturesScreen.new),
  const _ScreenCase('bills', BillsScreen.new),
  const _ScreenCase('bill history', BillHistoryScreen.new),
  const _ScreenCase('bill detail', _billDetail),
  const _ScreenCase('add order', _addOrder),
  const _ScreenCase('new order', NewOrderScreen.new),
  const _ScreenCase('payment', _payment),
  const _ScreenCase('receipt preview', _receiptPreview),
  const _ScreenCase('pre-bill preview', _preBillPreview),
  const _ScreenCase('operations queue', OperationsQueueScreen.new),
  const _ScreenCase('operations history', _operationsHistory),
  const _ScreenCase('tables', TablesScreen.new),
  const _ScreenCase('QR approvals', QrOrdersScreen.new),
  const _ScreenCase('notifications', NotificationsScreen.new),
  const _ScreenCase('settings', SettingsScreen.new),
  const _ScreenCase('user management', UserManagementScreen.new),
  const _ScreenCase('branch management', BranchManagementScreen.new),
  _ScreenCase(
    'master data',
    () => MasterDataScreen(profile: AppAccessProfile(session: _session)),
  ),
  const _ScreenCase('master tables', MasterDataTablesScreen.new),
  const _ScreenCase('table QR', TableQrScreen.new),
  const _ScreenCase('menu categories', MasterDataCategoriesScreen.new),
  const _ScreenCase('customers', MasterDataCustomersScreen.new),
  const _ScreenCase('customer purchase history', _customerPurchaseHistory),
  const _ScreenCase('menus', MasterDataMenusScreen.new),
  const _ScreenCase('stock items', MasterDataIngredientsScreen.new),
  const _ScreenCase('shopping notes', MasterDataShoppingNotesScreen.new),
  const _ScreenCase('reservations', MasterDataReservationsScreen.new),
  const _ScreenCase('restaurant profile', RestaurantProfileScreen.new),
  const _ScreenCase('reminder settings', ReminderSettingsScreen.new),
  const _ScreenCase('printer connections', PrinterConnectionsScreen.new),
  const _ScreenCase('sales report', SalesSummaryScreen.new),
  const _ScreenCase('audit logs', AuditLogsScreen.new),
];

Widget _billDetail() => const BillDetailScreen(billId: 1);
Widget _addOrder() => const AddOrderScreen(billId: 1);
Widget _payment() => const PaymentScreen(billId: 1);
Widget _receiptPreview() => const ReceiptPreviewScreen(billId: 1);
Widget _preBillPreview() =>
    const ReceiptPreviewScreen(billId: 1, mode: ReceiptPreviewMode.preBill);
Widget _operationsHistory() => const OperationsQueueScreen(completedOnly: true);
Widget _customerPurchaseHistory() =>
    const CustomerPurchaseHistoryScreen(customerId: 1);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferences preferences;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    preferences = await SharedPreferences.getInstance();
  });

  for (final viewport in _viewports) {
    for (final screen in _screens) {
      testWidgets('${screen.name} renders on ${viewport.name}', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = viewport.size;
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);

        final dio = _fixtureDio();
        final router = GoRouter(
          initialLocation: '/',
          routes: [GoRoute(path: '/', builder: (_, _) => screen.builder())],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(preferences),
              secureStorageProvider.overrideWithValue(
                const FlutterSecureStorage(),
              ),
              initialSessionJsonProvider.overrideWithValue(
                jsonEncode(_session.toJson()),
              ),
              publicDioProvider.overrideWithValue(dio),
              authorizedDioProvider.overrideWithValue(dio),
            ],
            child: MaterialApp.router(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.light(),
              routerConfig: router,
            ),
          ),
        );

        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));

        final exception = tester.takeException();
        expect(
          exception,
          isNull,
          reason: '${screen.name} gagal pada viewport ${viewport.name}',
        );
        expect(find.byType(Scaffold), findsWidgets);

        if (screen.name == 'QR approvals') {
          final detailButton = find.text('Lihat Detail');
          expect(detailButton, findsOneWidget);
          await tester.ensureVisible(detailButton);
          await tester.tap(detailButton);
          await tester.pumpAndSettle();

          expect(
            tester.takeException(),
            isNull,
            reason: 'Detail QR overflow pada viewport ${viewport.name}',
          );
          expect(find.text('Ayam Bakar Madu - Paha Atas'), findsOneWidget);
          expect(find.text('Es Jeruk'), findsOneWidget);
        }

        if (screen.name == 'customers' || screen.name == 'reservations') {
          final addLabel = screen.name == 'customers'
              ? 'Tambah Pelanggan'
              : 'Tambah Reservasi';
          final addButton = find.text(addLabel);
          expect(addButton, findsOneWidget);
          await tester.tap(addButton);
          await tester.pumpAndSettle();

          expect(find.text(addLabel), findsWidgets);
          Navigator.of(tester.element(find.byType(BottomSheet))).pop();
          await tester.pumpAndSettle();

          expect(
            tester.takeException(),
            isNull,
            reason:
                'Membatalkan modal $addLabel gagal pada viewport ${viewport.name}',
          );
        }
      });
    }
  }
}

Dio _fixtureDio() {
  final dio = Dio(BaseOptions(baseUrl: 'https://fixture.test/api/v1'));
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        if (options.path.contains('/print/receipt/') ||
            options.path.contains('/print/pre-bill/')) {
          handler.reject(
            DioException(
              requestOptions: options,
              response: Response<dynamic>(
                requestOptions: options,
                statusCode: 404,
                data: const {'message': 'Preview fixture tidak tersedia.'},
              ),
              type: DioExceptionType.badResponse,
            ),
          );
          return;
        }

        handler.resolve(
          Response<dynamic>(
            requestOptions: options,
            statusCode: 200,
            data: _fixtureFor(options.path),
          ),
        );
      },
    ),
  );
  return dio;
}

Object _fixtureFor(String path) {
  if (path == '/dashboard') {
    return {
      'summary': {
        'total_tables': 8,
        'available_tables': 5,
        'occupied_tables': 3,
        'open_bills': 3,
        'ready_to_pay_bills': 1,
        'today_sales': 1250000,
        'today_bills': 18,
        'average_bill': 69444,
        'sales_growth_percent': 8.4,
      },
      'analytics': {
        'sales_trend': List.generate(
          7,
          (index) => {
            'label': 'H${index + 1}',
            'net_sales': (index + 1) * 125000,
            'paid_bills_count': index + 2,
          },
        ),
        'top_items': const [],
        'payment_methods': const [],
        'bill_types': const [],
        'inventory': const {},
        'station_load': const {},
      },
      'reminders': const {},
    };
  }

  if (path == '/bills/1') {
    return {'data': _billFixture};
  }

  if (path == '/bills/1/payments') {
    return {
      'data': const [],
      'summary': {
        'status': 'ORDERING',
        'grand_total': 64000,
        'paid_total': 0,
        'balance_due': 64000,
        'payment_progress': const {},
      },
    };
  }

  if (path == '/customers/1/purchase-history') {
    return {
      'data': {
        'customer': const {
          'id': 1,
          'name': 'Bayu Pelanggan',
          'phone': '081234567890',
          'email': 'bayu@example.test',
          'member_code': 'MBR-000001',
          'notes': 'Pelanggan tetap',
        },
        'summary': const {
          'transaction_count': 1,
          'total_spent': 42000,
          'average_transaction': 42000,
          'last_purchase_at': '2026-07-18T18:56:00+07:00',
        },
        'purchases': const [
          {
            'id': 1,
            'bill_no': 'BILL-TEST-001',
            'bill_type': 'DINE_IN',
            'status': 'PAID',
            'grand_total': 42000,
            'paid_total': 42000,
            'items_count': 2,
            'closed_at': '2026-07-18T18:56:00+07:00',
            'table': {'id': 1, 'code': 'T01', 'name': 'Meja 01'},
            'items': [
              {
                'id': 1,
                'bill_id': 1,
                'menu_name': 'Ayam Bakar Madu',
                'qty': 1,
                'unit_price': 32000,
                'line_total': 32000,
              },
              {
                'id': 2,
                'bill_id': 1,
                'menu_name': 'Es Jeruk',
                'qty': 1,
                'unit_price': 10000,
                'line_total': 10000,
              },
            ],
          },
        ],
      },
    };
  }

  if (path == '/settings/restaurant-profile') {
    return {
      'data': const {
        'restaurant_name': 'Warung Babeh',
        'restaurant_address': 'Jakarta',
        'restaurant_logo_url': null,
      },
    };
  }

  if (path == '/settings/reminders') {
    return {
      'data': const {
        'reservation_reminders_enabled': true,
        'reservation_reminder_minutes_before': 1440,
        'event_reminders_enabled': true,
        'event_reminder_minutes_before': 1440,
        'dashboard_reminder_limit': 5,
      },
    };
  }

  if (path == '/users') {
    return {
      'data': const [
        {
          'id': 1,
          'name': 'Owner Test',
          'username': 'owner',
          'email': 'owner@example.test',
          'role': 'Owner',
          'is_active': true,
          'active_sessions': 1,
        },
        {
          'id': 2,
          'name': 'Kasir Pagi',
          'username': 'kasir01',
          'email': null,
          'role': 'Kasir',
          'is_active': true,
          'active_sessions': 0,
        },
      ],
    };
  }

  if (path == '/users/roles') {
    return {
      'data': const ['Owner', 'Admin', 'Kasir', 'Waiter', 'Kitchen', 'Bar'],
    };
  }

  if (path == '/branches/manage') {
    return {
      'data': const [
        {
          'id': 1,
          'code': 'PUSAT',
          'name': 'Warung Babeh Cabang Utama',
          'address': 'Jakarta',
          'phone': '021123456',
          'timezone': 'Asia/Jakarta',
          'is_active': true,
          'active_users_count': 2,
          'active_menus_count': 40,
          'users': [
            {
              'id': 1,
              'name': 'Owner Test',
              'username': 'owner',
              'role': 'Owner',
              'is_default': true,
              'is_active': true,
            },
          ],
        },
      ],
      'available_users': const [
        {
          'id': 1,
          'name': 'Owner Test',
          'username': 'owner',
          'role': 'Owner',
          'is_active': true,
        },
      ],
    };
  }

  if (path == '/notifications') {
    return {'summary': const {}, 'data': const []};
  }

  if (path == '/qr-orders') {
    return {
      'data': const [
        {
          'id': 1,
          'order_no': 'QRO-TEST-001',
          'customer_name': 'Bayu',
          'customer_phone': '081234567890',
          'guest_count': 1,
          'notes': 'Sambal dipisah',
          'status': 'PENDING',
          'subtotal': 42000,
          'grand_total': 42000,
          'submitted_at': '2026-07-18T18:56:00+07:00',
          'table': {
            'id': 4,
            'code': 'T04',
            'name': 'Meja 04',
            'area': 'Indoor',
          },
          'items': [
            {
              'id': 1,
              'menu_name': 'Ayam Bakar Madu - Paha Atas',
              'station_type': 'KITCHEN',
              'qty': 1,
              'unit_price': 32000,
              'line_total': 32000,
              'notes': 'Matang',
              'status': 'PENDING',
            },
            {
              'id': 2,
              'menu_name': 'Es Jeruk',
              'station_type': 'BAR',
              'qty': 1,
              'unit_price': 10000,
              'line_total': 10000,
              'notes': null,
              'status': 'PENDING',
            },
          ],
        },
      ],
    };
  }

  if (path == '/reports/sales-summary') {
    return {
      'filters': const {
        'date_from': '2026-07-01',
        'date_to': '2026-07-18',
        'period_days': 18,
      },
      'summary': const {
        'gross_sales': 6500000,
        'refund_total': 0,
        'void_total': 0,
        'net_sales': 6500000,
        'purchase_total': 5980000,
        'estimated_cogs': 3200000,
        'estimated_profit': 3300000,
        'paid_bills_count': 28,
        'refunded_bills_count': 0,
        'average_bill': 232143,
      },
      'comparison': const {
        'previous_period': {
          'date_from': '2026-06-13',
          'date_to': '2026-06-30',
          'gross_sales': 5000000,
          'net_sales': 5000000,
          'estimated_profit': 2400000,
          'paid_bills_count': 24,
          'average_bill': 208333,
        },
        'net_sales': {
          'current': 6500000,
          'previous': 5000000,
          'delta': 1500000,
          'delta_percent': 30,
          'direction': 'up',
        },
      },
      'payment_methods': const [
        {
          'payment_method': 'CASH',
          'gross_total': 3250000,
          'refund_total': 0,
          'void_total': 0,
          'net_total': 3250000,
          'payments_count': 14,
        },
      ],
      'bill_types': const [],
      'top_items': const [
        {
          'menu_id': 1,
          'menu_name': 'Es Jeruk',
          'total_qty': 42,
          'gross_total': 420000,
        },
      ],
      'category_sales': const [
        {
          'category_name': 'Makanan',
          'bills_count': 26,
          'total_qty': 68,
          'gross_total': 2800000,
        },
      ],
      'daily_trend': const [
        {
          'date': '2026-07-18',
          'gross_total': 6500000,
          'refund_total': 0,
          'net_total': 6500000,
          'paid_bills_count': 28,
        },
      ],
      'top_tables': const [
        {
          'table_id': 0,
          'table_code': null,
          'table_name': 'Transaksi tanpa meja',
          'gross_total': 1350000,
          'bills_count': 12,
        },
      ],
      'hourly_trend': const [
        {
          'hour': 19,
          'hour_label': '19.00 - 20.00',
          'gross_total': 1750000,
          'paid_bills_count': 8,
        },
      ],
      'top_customers': const [
        {
          'customer_name': 'Pelanggan Langsung',
          'gross_total': 900000,
          'bills_count': 4,
          'average_bill': 225000,
        },
      ],
    };
  }

  if (path == '/audit-logs') {
    return {'data': const [], 'meta': const {}};
  }

  if (path == '/bills/1/checklist') {
    return {'data': const {}};
  }

  return {'data': const []};
}

const _billFixture = <String, dynamic>{
  'id': 1,
  'bill_no': 'BILL-TEST-001',
  'bill_type': 'DINE_IN',
  'status': 'ORDERING',
  'guest_count': 4,
  'subtotal': 64000,
  'discount_total': 0,
  'tax_total': 0,
  'service_total': 0,
  'grand_total': 64000,
  'paid_total': 0,
  'balance_due': 64000,
  'table': {'id': 1, 'code': 'T01', 'name': 'Meja 01'},
  'tables': [
    {'id': 1, 'code': 'T01', 'name': 'Meja 01'},
  ],
  'customer_name': 'Diana',
  'items': <Map<String, dynamic>>[],
  'orders': <Map<String, dynamic>>[],
  'payments': <Map<String, dynamic>>[],
  'event_scheduled_at': null,
};
