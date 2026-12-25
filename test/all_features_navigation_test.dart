import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:restopos_mobile/app/session/session_controller.dart';
import 'package:restopos_mobile/app/theme/app_theme.dart';
import 'package:restopos_mobile/app/widgets/swipe_back_wrapper.dart';
import 'package:restopos_mobile/features/auth/data/models/app_session.dart';
import 'package:restopos_mobile/features/dashboard/presentation/all_features_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const shellDestinations = <String, String>{
    'Meja': '/tables',
    'Tagihan': '/bills',
    'Pesanan Baru': '/orders/new',
    'Riwayat': '/history',
    'Antrian Antar': '/operations/queue',
  };
  const rootDestinations = <String, String>{
    'Pesanan QR': '/qr-orders',
    'Reservasi': '/settings/master-data/reservations',
    'Data Meja': '/settings/master-data/tables',
    'Kategori Menu': '/settings/master-data/categories',
    'Data Menu': '/settings/master-data/menus',
    'Stok Barang': '/settings/master-data/ingredients',
    'Data Pelanggan': '/settings/master-data/customers',
    'Kelola Cabang': '/settings/branches',
    'Reminder Operasional': '/settings/reminders',
    'Profil Restoran': '/settings/restaurant-profile',
    'Manajemen Pengguna': '/settings/users',
    'Master Data': '/settings/master-data',
    'Koneksi Printer': '/settings/printers',
    'Laporan Penjualan': '/settings/sales-summary',
  };
  const destinations = <String, String>{
    ...shellDestinations,
    ...rootDestinations,
  };

  for (final entry in destinations.entries) {
    testWidgets('${entry.key} dapat dibuka dari halaman Semua Fitur', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final preferences = await SharedPreferences.getInstance();
      final router = GoRouter(
        initialLocation: '/features',
        routes: [
          ShellRoute(
            builder: (_, _, child) => Scaffold(body: child),
            routes: [
              GoRoute(
                path: '/features',
                builder: (_, _) => const AllFeaturesScreen(),
              ),
              ...shellDestinations.values.map(
                (path) => GoRoute(
                  path: path,
                  builder: (_, _) => SwipeBackWrapper(
                    child: Center(
                      key: ValueKey('destination:$path'),
                      child: Text(path),
                    ),
                  ),
                ),
              ),
            ],
          ),
          ...rootDestinations.values.map(
            (path) => GoRoute(
              path: path,
              builder: (_, _) => SwipeBackWrapper(
                child: Center(
                  key: ValueKey('destination:$path'),
                  child: Text(path),
                ),
              ),
            ),
          ),
        ],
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
          ],
          child: MaterialApp.router(
            theme: AppTheme.light(),
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text(entry.key));
      await tester.pumpAndSettle();
      await tester.tap(find.text(entry.key));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        find.byKey(ValueKey('destination:${entry.value}')),
        findsOneWidget,
      );

      await tester.dragFrom(const Offset(2, 400), const Offset(120, 0));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Semua Fitur'), findsOneWidget);
    });
  }
}

const _session = AppSession(
  token: 'navigation-test-token',
  user: AuthUser(
    id: 2,
    name: 'Owner Test',
    username: 'owner-test',
    roles: ['Owner'],
    permissions: [
      'dashboard.view',
      'tables.view',
      'tables.manage',
      'menus.manage',
      'customers.manage',
      'reservations.view',
      'bills.view',
      'bills.create',
      'orders.create',
      'orders.serve',
      'qr-orders.approve',
      'settings.view',
      'settings.manage',
      'branches.view',
      'users.view',
      'prints.view',
    ],
  ),
);
