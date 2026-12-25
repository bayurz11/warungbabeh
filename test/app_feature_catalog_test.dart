import 'package:flutter_test/flutter_test.dart';
import 'package:restopos_mobile/app/navigation/app_feature_catalog.dart';
import 'package:restopos_mobile/app/session/access_profile.dart';
import 'package:restopos_mobile/features/auth/data/models/app_session.dart';

void main() {
  test(
    'owner receives every permitted master data feature without duplicates',
    () {
      final profile = _profile(
        role: 'Owner',
        permissions: const [
          'dashboard.view',
          'tables.view',
          'tables.manage',
          'menus.manage',
          'customers.manage',
          'reservations.view',
          'reservations.manage',
          'bills.view',
          'bills.create',
          'qr-orders.approve',
          'settings.view',
          'settings.manage',
          'branches.view',
          'users.view',
          'prints.view',
        ],
      );

      final routes = buildAvailableFeatures(
        profile,
      ).map((feature) => feature.route).toList();

      expect(routes, contains('/settings/master-data/tables'));
      expect(routes, contains('/settings/master-data/categories'));
      expect(routes, contains('/settings/master-data/menus'));
      expect(routes, contains('/settings/master-data/ingredients'));
      expect(routes, contains('/settings/master-data/customers'));
      expect(routes, contains('/settings/master-data/reservations'));
      expect(routes, contains('/settings/branches'));
      expect(routes, contains('/settings/reminders'));
      expect(routes, contains('/settings/restaurant-profile'));
      expect(routes, contains('/settings/users'));
      expect(routes, contains('/settings/master-data'));
      expect(routes, contains('/settings/printers'));
      expect(routes, contains('/settings/sales-summary'));
      expect(routes.toSet().length, routes.length);
    },
  );

  test(
    'dashboard uses seven direct actions and Lihat Semua from eight features',
    () {
      final profile = _profile(
        role: 'Owner',
        permissions: const [
          'dashboard.view',
          'tables.view',
          'tables.manage',
          'menus.manage',
          'customers.manage',
          'reservations.view',
          'bills.view',
          'bills.create',
          'qr-orders.approve',
        ],
      );

      final actions = buildDashboardFeatureEntries(profile);

      expect(actions, hasLength(8));
      expect(actions.last.title, 'Lihat Semua');
      expect(actions.last.route, '/features');
    },
  );

  test('dashboard keeps all actions when fewer than eight are permitted', () {
    final profile = _profile(
      role: 'Kitchen',
      permissions: const ['dashboard.view', 'orders.update-status'],
    );

    final actions = buildDashboardFeatureEntries(profile);

    expect(actions.map((feature) => feature.title), [
      'Antrian Dapur',
      'Riwayat Produksi',
    ]);
    expect(actions.any((feature) => feature.route == '/features'), isFalse);
  });

  test('eighth dashboard slot becomes Lihat Semua', () {
    final profile = _profile(
      role: 'Kasir',
      permissions: const [
        'dashboard.view',
        'tables.view',
        'bills.view',
        'bills.create',
        'qr-orders.approve',
        'orders.serve',
        'customers.manage',
      ],
    );

    final allFeatures = buildAvailableFeatures(profile);
    final dashboardFeatures = buildDashboardFeatureEntries(profile);

    expect(allFeatures.length, greaterThanOrEqualTo(8));
    expect(dashboardFeatures, hasLength(8));
    expect(dashboardFeatures.last.title, 'Lihat Semua');
  });

  test('master data features are hidden without their permissions', () {
    final profile = _profile(
      role: 'Kasir',
      permissions: const ['dashboard.view', 'bills.view', 'bills.create'],
    );

    final routes = buildAvailableFeatures(profile).map((item) => item.route);

    expect(routes, isNot(contains('/settings/master-data/tables')));
    expect(routes, isNot(contains('/settings/master-data/menus')));
    expect(routes, isNot(contains('/settings/master-data/customers')));
    expect(routes, isNot(contains('/settings/branches')));
    expect(routes, isNot(contains('/settings/users')));
    expect(routes, isNot(contains('/settings/printers')));
    expect(routes, isNot(contains('/settings/sales-summary')));
  });
}

AppAccessProfile _profile({
  required String role,
  required List<String> permissions,
}) {
  return AppAccessProfile(
    session: AppSession(
      token: 'test-token',
      user: AuthUser(
        id: 1,
        name: role,
        username: role.toLowerCase(),
        roles: [role],
        permissions: permissions,
      ),
    ),
  );
}
