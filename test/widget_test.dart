import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:restopos_mobile/app/resto_pos_app.dart';
import 'package:restopos_mobile/app/session/session_controller.dart';

void main() {
  testWidgets('renders login entry screen', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    const secureStorage = FlutterSecureStorage();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          secureStorageProvider.overrideWithValue(secureStorage),
          initialSessionJsonProvider.overrideWithValue(null),
        ],
        child: const RestoPosApp(),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Selamat datang kembali'), findsOneWidget);
    expect(find.text('Masuk'), findsOneWidget);
  });
}
