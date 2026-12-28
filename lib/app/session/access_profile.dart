import 'package:restopos_mobile/features/auth/data/models/app_session.dart';

class AppAccessProfile {
  const AppAccessProfile({required this.session});

  final AppSession? session;

  factory AppAccessProfile.fromSession(AppSession? session) {
    return AppAccessProfile(session: session);
  }

  List<String> get roles => session?.user.roles ?? const [];
  List<String> get permissions => session?.user.permissions ?? const [];

  String get primaryRole => roles.isEmpty ? '' : roles.first.toLowerCase();

  bool get isOwnerAdmin => primaryRole == 'owner' || primaryRole == 'admin';
  bool get isCashier => primaryRole == 'kasir';
  bool get isWaiter => primaryRole == 'waiter';
  bool get isKitchen => primaryRole == 'kitchen';
  bool get isBar => primaryRole == 'bar';

  bool hasPermission(String permission) => permissions.contains(permission);

  bool get canViewDashboard => hasPermission('dashboard.view');
  bool get canViewBills => hasPermission('bills.view');
  bool get canViewHistory => canViewBills && (isOwnerAdmin || isCashier);
  bool get canViewOperationsHistory =>
      canUseOperationsQueue && (isKitchen || isBar);
  bool get canViewTables => hasPermission('tables.view');
  bool get canManageTables => hasPermission('tables.manage');
  bool get canViewMenus => hasPermission('menus.view');
  bool get canManageMenus => hasPermission('menus.manage');
  bool get canViewCustomers => hasPermission('customers.view');
  bool get canManageCustomers => hasPermission('customers.manage');
  bool get canViewReservations => hasPermission('reservations.view');
  bool get canManageReservations => hasPermission('reservations.manage');
  bool get canOperateReservations =>
      hasPermission('reservations.operate') ||
      isOwnerAdmin ||
      isCashier ||
      isWaiter;
  bool get canManageDeposits => hasPermission('deposits.manage');
  bool get canCreateOrder => hasPermission('bills.create');
  bool get canAddOrderToBill => hasPermission('orders.create');
  bool get canApproveQrOrders => hasPermission('qr-orders.approve');
  bool get canCreatePayment => hasPermission('payments.create');
  bool get canViewPrinters => hasPermission('prints.view');
  bool get canTestPrinter => hasPermission('prints.create');
  bool get canCancelPrintJob => hasPermission('prints.cancel');
  bool get canUseOperationsQueue =>
      hasPermission('orders.update-status') || hasPermission('orders.serve');
  bool get canOpenSettings =>
      hasPermission('settings.view') ||
      isOwnerAdmin ||
      canManageTables ||
      canManageMenus ||
      canManageCustomers ||
      canManageReservations ||
      canOperateReservations;
  bool get canViewNotifications => canViewDashboard;
  bool get canManageRestaurantProfile =>
      isOwnerAdmin || hasPermission('settings.manage');
  bool get canManageReminderSettings => canManageRestaurantProfile;
  bool get canViewUsers => hasPermission('users.view');
  bool get canManageUsers => hasPermission('users.manage');
  bool get canViewBranches => hasPermission('branches.view');
  bool get canManageBranches => hasPermission('branches.manage');

  String get defaultRoute {
    if (canUseOperationsQueue && (isKitchen || isBar || isWaiter)) {
      return '/operations/queue';
    }

    if (canViewDashboard) {
      return '/dashboard';
    }

    if (canViewBills) {
      return '/bills';
    }

    if (canViewTables) {
      return '/tables';
    }

    return '/dashboard';
  }

  bool canAccessPath(String path) {
    if (path == '/login') {
      return true;
    }

    if (path == '/dashboard') {
      return canViewDashboard;
    }

    if (path == '/features') {
      return canViewDashboard;
    }

    if (path == '/bills') {
      return canViewBills;
    }

    if (path == '/history') {
      return canViewHistory;
    }

    if (path == '/operations/history') {
      return canViewOperationsHistory;
    }

    if (path == '/orders/new') {
      return canCreateOrder;
    }

    if (path == '/operations/queue') {
      return canUseOperationsQueue;
    }

    if (path == '/tables') {
      return canViewTables;
    }

    if (path == '/settings') {
      return canOpenSettings;
    }

    if (path == '/notifications') {
      return canViewNotifications;
    }

    if (path == '/qr-orders') {
      return canApproveQrOrders;
    }

    if (path == '/settings/master-data') {
      return canOpenSettings;
    }

    if (path == '/settings/restaurant-profile') {
      return canManageRestaurantProfile;
    }

    if (path == '/settings/tax') {
      return canManageRestaurantProfile;
    }

    if (path == '/settings/app-update') {
      return canOpenSettings;
    }

    if (path == '/settings/reminders') {
      return canManageReminderSettings;
    }

    if (path == '/settings/push-notifications') {
      return canManageRestaurantProfile;
    }

    if (path == '/settings/printers') {
      return canViewPrinters;
    }

    if (path == '/settings/users') {
      return canViewUsers;
    }

    if (path == '/settings/branches') {
      return canViewBranches;
    }

    if (path == '/settings/sales-summary' || path == '/settings/audit-logs') {
      return isOwnerAdmin;
    }

    if (path == '/settings/master-data/tables') {
      return canManageTables;
    }

    if (path == '/settings/master-data/table-qrs') {
      return canManageTables;
    }

    if (path == '/settings/master-data/customers' ||
        path.startsWith('/settings/master-data/customers/')) {
      return isOwnerAdmin || canManageCustomers;
    }

    if (path == '/settings/master-data/reservations') {
      return canManageReservations ||
          canOperateReservations ||
          canViewReservations;
    }

    if (path == '/settings/master-data/categories' ||
        path == '/settings/master-data/menus' ||
        path == '/settings/master-data/ingredients') {
      return isOwnerAdmin || canManageMenus;
    }

    if (path == '/settings/master-data/shopping-notes') {
      return isOwnerAdmin || canManageMenus;
    }

    if (path.startsWith('/bills/') && path.endsWith('/add-order')) {
      return canAddOrderToBill;
    }

    if (path.startsWith('/bills/') && path.endsWith('/payments')) {
      return canViewBills && canCreatePayment;
    }

    if (path.startsWith('/bills/')) {
      return canViewBills;
    }

    return false;
  }
}
