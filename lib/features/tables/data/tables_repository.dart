import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:restopos_mobile/app/network/api_client.dart';

final tablesRepositoryProvider = Provider<TablesRepository>((ref) {
  return TablesRepository(ref.watch(authorizedDioProvider));
});

final tablesListProvider = FutureProvider<List<TableSummary>>((ref) async {
  return ref.watch(tablesRepositoryProvider).fetchTables();
});

class TablesRepository {
  const TablesRepository(this._dio);

  final Dio _dio;

  Future<List<TableSummary>> fetchTables() async {
    final response = await _dio.get<Map<String, dynamic>>('/tables');
    final data = (response.data?['data'] as List<dynamic>? ?? const []);

    return data
        .map((item) => TableSummary.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<void> markTableReady(int tableId) async {
    try {
      await _dio.post<Map<String, dynamic>>('/tables/$tableId/mark-ready');
      return;
    } on DioException catch (error) {
      if (!_isMissingRouteError(error)) {
        rethrow;
      }
    }

    try {
      await _dio.patch<Map<String, dynamic>>(
        '/tables/$tableId',
        data: const {'status': 'AVAILABLE'},
      );
    } on DioException catch (error) {
      if (_isMissingRouteError(error)) {
        throw const TableActionException(
          'Status meja belum dapat diperbarui saat ini.',
        );
      }

      rethrow;
    }
  }

  bool _isMissingRouteError(DioException error) {
    if (error.response?.statusCode != 404) {
      return false;
    }

    final data = error.response?.data;
    final message = data is Map<String, dynamic> ? data['message'] : null;

    return message is String &&
        message.toLowerCase().contains('could not be found');
  }
}

class TableActionException implements Exception {
  const TableActionException(this.message);

  final String message;

  @override
  String toString() => message;
}

class TableSummary {
  const TableSummary({
    required this.id,
    required this.code,
    required this.name,
    required this.capacity,
    required this.area,
    required this.status,
    required this.isActive,
    required this.updatedAt,
    required this.cleaningStartedAt,
  });

  final int id;
  final String code;
  final String name;
  final int capacity;
  final String? area;
  final String status;
  final bool isActive;
  final DateTime? updatedAt;
  final DateTime? cleaningStartedAt;

  factory TableSummary.fromJson(Map<String, dynamic> json) {
    return TableSummary(
      id: (json['id'] as num).toInt(),
      code: json['code'] as String? ?? '-',
      name: json['name'] as String? ?? '-',
      capacity: (json['capacity'] as num?)?.toInt() ?? 0,
      area: json['area'] as String?,
      status: json['status'] as String? ?? 'AVAILABLE',
      isActive: json['is_active'] as bool? ?? true,
      updatedAt: DateTime.tryParse(json['updated_at'] as String? ?? ''),
      cleaningStartedAt: DateTime.tryParse(
        json['cleaning_started_at'] as String? ?? '',
      ),
    );
  }
}
