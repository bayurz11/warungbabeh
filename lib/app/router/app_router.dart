import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:restopos_mobile/app/debug/app_logger.dart';
import 'package:restopos_mobile/app/session/access_profile.dart';
import 'package:restopos_mobile/app/session/session_controller.dart';
import 'package:restopos_mobile/app/widgets/app_shell_scaffold.dart';
import 'package:restopos_mobile/features/auth/presentation/login_screen.dart';
import 'package:restopos_mobile/features/bills/presentation/bill_detail_screen.dart';
import 'package:restopos_mobile/features/bills/presentation/bill_history_screen.dart';
import 'package:restopos_mobile/features/bills/presentation/bills_screen.dart';
import 'package:restopos_mobile/features/dashboard/presentation/dashboard_screen.dart';
import 'package:restopos_mobile/features/dashboard/presentation/all_features_screen.dart';
import 'package:restopos_mobile/features/notifications/presentation/notifications_screen.dart';
import 'package:restopos_mobile/features/owner/presentation/audit_logs_screen.dart';
import 'package:restopos_mobile/features/owner/presentation/sales_summary_screen.dart';
import 'package:restopos_mobile/features/orders/presentation/add_order_screen.dart';
import 'package:restopos_mobile/features/orders/presentation/new_order_screen.dart';
import 'package:restopos_mobile/features/operations/presentation/operations_queue_screen.dart';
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
import 'package:restopos_mobile/features/settings/presentation/master_data_shopping_notes_screen.dart';
import 'package:restopos_mobile/features/settings/presentation/master_data_screen.dart';
import 'package:restopos_mobile/features/settings/presentation/master_data_tables_screen.dart';
import 'package:restopos_mobile/features/settings/presentation/printer_connections_screen.dart';
import 'package:restopos_mobile/features/settings/presentation/reminder_settings_screen.dart';
import 'package:restopos_mobile/features/settings/presentation/push_notification_settings_screen.dart';
import 'package:restopos_mobile/features/settings/presentation/restaurant_profile_screen.dart';
import 'package:restopos_mobile/features/settings/presentation/settings_screen.dart';
import 'package:restopos_mobile/features/settings/presentation/tax_settings_screen.dart';
import 'package:restopos_mobile/features/settings/presentation/app_update_screen.dart';
import 'package:restopos_mobile/features/settings/presentation/table_qr_screen.dart';
import 'package:restopos_mobile/features/settings/presentation/user_management_screen.dart';
import 'package:restopos_mobile/features/tables/presentation/tables_screen.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>(
  debugLabel: 'rootNavigator',
);
final _shellNavigatorKey = GlobalKey<NavigatorState>(
  debugLabel: 'shellNavigator',
);

NoTransitionPage<void> _rootPage({
  required GoRouterState state,
  required Widget child,
}) {
  return NoTransitionPage<void>(
    key: ValueKey('${state.uri.toString()}#${identityHashCode(state)}'),
    child: child,
  );
}

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/login',
    observers: [AppNavigationObserver()],
    redirect: (context, state) {
      final sessionState = ref.read(sessionControllerProvider);
      final accessProfile = AppAccessProfile.fromSession(sessionState.session);
      final isAuthenticated = sessionState.isAuthenticated;
      final isLoginRoute = state.matchedLocation == '/login';
      final currentPath = state.uri.path;

      AppLogger.log(
        'ROUTER',
        'redirect-check | current=$currentPath | matched=${state.matchedLocation} '
            '| auth=$isAuthenticated | default=${accessProfile.defaultRoute}',
      );

      if (!isAuthenticated && !isLoginRoute) {
        AppLogger.log('ROUTER', 'redirect -> /login');
        return '/login';
      }

      if (isAuthenticated && isLoginRoute) {
        AppLogger.log('ROUTER', 'redirect -> ${accessProfile.defaultRoute}');
        return accessProfile.defaultRoute;
      }

      if (isAuthenticated && !accessProfile.canAccessPath(currentPath)) {
        AppLogger.log(
          'ROUTER',
          'blocked-path -> $currentPath, redirect -> ${accessProfile.defaultRoute}',
        );
        return accessProfile.defaultRoute;
      }

      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      ShellRoute(
        navigatorKey: _shellNavigatorKey,
        builder: (context, state, child) => AppShellScaffold(child: child),
        routes: [
          GoRoute(
            path: '/features',
            builder: (context, state) => const AllFeaturesScreen(),
          ),
          GoRoute(
            path: '/dashboard',
            builder: (context, state) => const DashboardScreen(),
          ),
          GoRoute(
            path: '/bills',
            builder: (context, state) => const BillsScreen(),
          ),
          GoRoute(
            path: '/history',
            builder: (context, state) => const BillHistoryScreen(),
          ),
          GoRoute(
            path: '/operations/history',
            builder: (context, state) =>
                const OperationsQueueScreen(completedOnly: true),
          ),
          GoRoute(
            path: '/orders/new',
            builder: (context, state) => const NewOrderScreen(),
          ),
          GoRoute(
            path: '/operations/queue',
            builder: (context, state) => const OperationsQueueScreen(),
          ),
          GoRoute(
            path: '/tables',
            builder: (context, state) => const TablesScreen(),
          ),
        ],
      ),
      GoRoute(
        path: '/bills/:billId',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) {
          final billId = int.tryParse(state.pathParameters['billId'] ?? '');
          return _rootPage(
            state: state,
            child: BillDetailScreen(billId: billId ?? 0),
          );
        },
      ),
      GoRoute(
        path: '/bills/:billId/add-order',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) {
          final billId = int.tryParse(state.pathParameters['billId'] ?? '');
          return _rootPage(
            state: state,
            child: AddOrderScreen(billId: billId ?? 0),
          );
        },
      ),
      GoRoute(
        path: '/bills/:billId/payments',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) {
          final billId = int.tryParse(state.pathParameters['billId'] ?? '');
          return _rootPage(
            state: state,
            child: PaymentScreen(billId: billId ?? 0),
          );
        },
      ),
      GoRoute(
        path: '/bills/:billId/receipt-preview',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) {
          final billId = int.tryParse(state.pathParameters['billId'] ?? '');
          final autoPrint =
              state.uri.queryParameters['auto_print'] == '1' ||
              state.uri.queryParameters['autoPrint'] == 'true';
          final mode =
              state.uri.queryParameters['mode'] == 'prebill' ||
                  state.uri.queryParameters['mode'] == 'pre-bill'
              ? ReceiptPreviewMode.preBill
              : ReceiptPreviewMode.finalReceipt;

          return _rootPage(
            state: state,
            child: ReceiptPreviewScreen(
              billId: billId ?? 0,
              mode: mode,
              autoPrint: autoPrint,
            ),
          );
        },
      ),
      GoRoute(
        path: '/qr-orders',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) =>
            _rootPage(state: state, child: const QrOrdersScreen()),
      ),
      GoRoute(
        path: '/settings',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) =>
            _rootPage(state: state, child: const SettingsScreen()),
      ),
      GoRoute(
        path: '/settings/reminders',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) =>
            _rootPage(state: state, child: const ReminderSettingsScreen()),
      ),
      GoRoute(
        path: '/settings/push-notifications',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) => _rootPage(
          state: state,
          child: const PushNotificationSettingsScreen(),
        ),
      ),
      GoRoute(
        path: '/settings/restaurant-profile',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) =>
            _rootPage(state: state, child: const RestaurantProfileScreen()),
      ),
      GoRoute(
        path: '/settings/tax',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) =>
            _rootPage(state: state, child: const TaxSettingsScreen()),
      ),
      GoRoute(
        path: '/settings/app-update',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) =>
            _rootPage(state: state, child: const AppUpdateScreen()),
      ),
      GoRoute(
        path: '/settings/printers',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) =>
            _rootPage(state: state, child: const PrinterConnectionsScreen()),
      ),
      GoRoute(
        path: '/settings/users',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) =>
            _rootPage(state: state, child: const UserManagementScreen()),
      ),
      GoRoute(
        path: '/settings/branches',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) =>
            _rootPage(state: state, child: const BranchManagementScreen()),
      ),
      GoRoute(
        path: '/settings/master-data',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) {
          final sessionState = ref.read(sessionControllerProvider);
          final accessProfile = AppAccessProfile.fromSession(
            sessionState.session,
          );
          return _rootPage(
            state: state,
            child: MasterDataScreen(profile: accessProfile),
          );
        },
      ),
      GoRoute(
        path: '/settings/master-data/tables',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) =>
            _rootPage(state: state, child: const MasterDataTablesScreen()),
      ),
      GoRoute(
        path: '/settings/master-data/table-qrs',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) =>
            _rootPage(state: state, child: const TableQrScreen()),
      ),
      GoRoute(
        path: '/settings/master-data/categories',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) =>
            _rootPage(state: state, child: const MasterDataCategoriesScreen()),
      ),
      GoRoute(
        path: '/settings/master-data/customers',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) =>
            _rootPage(state: state, child: const MasterDataCustomersScreen()),
      ),
      GoRoute(
        path: '/settings/master-data/customers/:customerId/history',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) {
          final customerId = int.tryParse(
            state.pathParameters['customerId'] ?? '',
          );
          return _rootPage(
            state: state,
            child: CustomerPurchaseHistoryScreen(customerId: customerId ?? 0),
          );
        },
      ),
      GoRoute(
        path: '/settings/master-data/menus',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) =>
            _rootPage(state: state, child: const MasterDataMenusScreen()),
      ),
      GoRoute(
        path: '/settings/master-data/ingredients',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) =>
            _rootPage(state: state, child: const MasterDataIngredientsScreen()),
      ),
      GoRoute(
        path: '/settings/master-data/shopping-notes',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) => _rootPage(
          state: state,
          child: const MasterDataShoppingNotesScreen(),
        ),
      ),
      GoRoute(
        path: '/settings/master-data/reservations',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) => _rootPage(
          state: state,
          child: const MasterDataReservationsScreen(),
        ),
      ),
      GoRoute(
        path: '/settings/sales-summary',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) =>
            _rootPage(state: state, child: const SalesSummaryScreen()),
      ),
      GoRoute(
        path: '/settings/audit-logs',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) =>
            _rootPage(state: state, child: const AuditLogsScreen()),
      ),
      GoRoute(
        path: '/notifications',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) =>
            _rootPage(state: state, child: const NotificationsScreen()),
      ),
    ],
  );
});
