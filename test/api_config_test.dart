import 'package:flutter_test/flutter_test.dart';
import 'package:restopos_mobile/app/config/api_config.dart';

void main() {
  group('ApiConfig.publicMenuUrl', () {
    test('menyertakan kode cabang agar kode meja tidak bentrok', () {
      expect(
        ApiConfig.publicMenuUrl('t01', branchCode: 'batu-10'),
        '${ApiConfig.publicBaseUrl}/menu/BATU-10/T01',
      );
    });

    test('tetap mendukung tautan lama untuk instalasi satu cabang', () {
      expect(
        ApiConfig.publicMenuUrl('t01'),
        '${ApiConfig.publicBaseUrl}/menu/T01',
      );
    });
  });
}
