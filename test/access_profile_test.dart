import 'package:flutter_test/flutter_test.dart';
import 'package:restopos_mobile/app/session/access_profile.dart';
import 'package:restopos_mobile/features/auth/data/models/app_session.dart';

void main() {
  test('QR approval requires its dedicated permission', () {
    final profile = AppAccessProfile(
      session: _sessionWithPermissions(const ['orders.create']),
    );

    expect(profile.canApproveQrOrders, isFalse);
    expect(profile.canAccessPath('/qr-orders'), isFalse);
  });

  test('QR approval is available with the dedicated permission', () {
    final profile = AppAccessProfile(
      session: _sessionWithPermissions(const ['qr-orders.approve']),
    );

    expect(profile.canApproveQrOrders, isTrue);
    expect(profile.canAccessPath('/qr-orders'), isTrue);
  });
}

AppSession _sessionWithPermissions(List<String> permissions) {
  return AppSession(
    token: 'test-token',
    user: AuthUser(
      id: 1,
      name: 'Kasir',
      username: 'kasir',
      roles: const ['Kasir'],
      permissions: permissions,
    ),
  );
}
