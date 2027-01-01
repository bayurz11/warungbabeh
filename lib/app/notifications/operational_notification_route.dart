import 'package:restopos_mobile/app/session/access_profile.dart';

String? operationalNotificationRoute(
  Map<String, dynamic> data,
  AppAccessProfile access,
) {
  final channel = data['channel']?.toString();
  final billId = int.tryParse(data['bill_id']?.toString() ?? '');
  final route = switch (channel) {
    'qr_pending' => '/qr-orders',
    'kitchen_new' || 'bar_new' || 'waiter_ready' => '/operations/queue',
    'cashier_bill' =>
      billId != null && billId > 0 ? '/bills/$billId' : '/bills',
    'operational_reminders' =>
      billId != null && billId > 0
          ? '/bills/$billId'
          : '/settings/master-data/reservations',
    _ => null,
  };
  if (route != null && access.canAccessPath(route)) return route;
  return access.canAccessPath('/notifications') ? '/notifications' : null;
}
