import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:restopos_mobile/app/network/api_client.dart';

final userManagementRepositoryProvider = Provider<UserManagementRepository>((
  ref,
) {
  return UserManagementRepository(ref.watch(authorizedDioProvider));
});

class UserManagementRepository {
  const UserManagementRepository(this._dio);

  final Dio _dio;

  Future<List<ManagedUser>> fetchUsers() async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/users',
      queryParameters: const {'per_page': 100},
    );
    final rows = response.data?['data'] as List<dynamic>? ?? const [];
    return rows
        .map((row) => ManagedUser.fromJson(row as Map<String, dynamic>))
        .toList();
  }

  Future<List<String>> fetchRoles() async {
    final response = await _dio.get<Map<String, dynamic>>('/users/roles');
    return (response.data?['data'] as List<dynamic>? ?? const [])
        .map((role) => role.toString())
        .toList();
  }

  Future<void> createUser({
    required String name,
    required String username,
    required String? email,
    required String password,
    required String role,
    required bool isActive,
  }) async {
    await _dio.post<Map<String, dynamic>>(
      '/users',
      data: {
        'name': name.trim(),
        'username': username.trim().toLowerCase(),
        'email': email?.trim().isEmpty ?? true ? null : email?.trim(),
        'password': password,
        'role': role,
        'is_active': isActive,
      },
    );
  }

  Future<void> updateUser({
    required int id,
    required String name,
    required String username,
    required String? email,
    required String role,
    required bool isActive,
  }) async {
    await _dio.patch<Map<String, dynamic>>(
      '/users/$id',
      data: {
        'name': name.trim(),
        'username': username.trim().toLowerCase(),
        'email': email?.trim().isEmpty ?? true ? null : email?.trim(),
        'role': role,
        'is_active': isActive,
      },
    );
  }

  Future<void> resetPassword(int id, String password) async {
    await _dio.post<Map<String, dynamic>>(
      '/users/$id/reset-password',
      data: {'password': password},
    );
  }

  Future<void> revokeSessions(int id) async {
    await _dio.post<Map<String, dynamic>>('/users/$id/revoke-sessions');
  }
}

class ManagedUser {
  const ManagedUser({
    required this.id,
    required this.name,
    required this.username,
    required this.email,
    required this.role,
    required this.isActive,
    required this.activeSessions,
  });

  final int id;
  final String name;
  final String username;
  final String? email;
  final String role;
  final bool isActive;
  final int activeSessions;

  factory ManagedUser.fromJson(Map<String, dynamic> json) {
    return ManagedUser(
      id: (json['id'] as num).toInt(),
      name: json['name']?.toString() ?? '-',
      username: json['username']?.toString() ?? '-',
      email: json['email']?.toString(),
      role: json['role']?.toString() ?? '-',
      isActive: json['is_active'] == true || json['is_active'] == 1,
      activeSessions: (json['active_sessions'] as num?)?.toInt() ?? 0,
    );
  }
}
