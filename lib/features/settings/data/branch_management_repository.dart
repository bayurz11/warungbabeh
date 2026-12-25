import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:restopos_mobile/app/network/api_client.dart';

final branchManagementRepositoryProvider = Provider<BranchManagementRepository>(
  (ref) => BranchManagementRepository(ref.watch(authorizedDioProvider)),
);

class BranchManagementRepository {
  const BranchManagementRepository(this._dio);

  final Dio _dio;

  static String normalizeCode(String value) {
    return value
        .trim()
        .toUpperCase()
        .replaceAll(RegExp(r'[^A-Z0-9_-]+'), '-')
        .replaceAll(RegExp(r'-+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
  }

  Future<BranchManagementData> fetch() async {
    final response = await _dio.get<Map<String, dynamic>>('/branches/manage');
    final json = response.data ?? const <String, dynamic>{};
    return BranchManagementData.fromJson(json);
  }

  Future<void> create({
    required String code,
    required String name,
    required String address,
    required String phone,
    required bool copyMenuSettings,
    required bool copyRestaurantSettings,
  }) async {
    await _dio.post<Map<String, dynamic>>(
      '/branches',
      data: {
        'code': normalizeCode(code),
        'name': name.trim(),
        'address': address.trim().isEmpty ? null : address.trim(),
        'phone': phone.trim().isEmpty ? null : phone.trim(),
        'timezone': 'Asia/Jakarta',
        'copy_menu_settings': copyMenuSettings,
        'copy_restaurant_settings': copyRestaurantSettings,
      },
    );
  }

  Future<void> update({
    required int id,
    required String code,
    required String name,
    required String address,
    required String phone,
    required bool isActive,
  }) async {
    await _dio.patch<Map<String, dynamic>>(
      '/branches/$id',
      data: {
        'code': normalizeCode(code),
        'name': name.trim(),
        'address': address.trim().isEmpty ? null : address.trim(),
        'phone': phone.trim().isEmpty ? null : phone.trim(),
        'timezone': 'Asia/Jakarta',
        'is_active': isActive,
      },
    );
  }

  Future<void> assignUser({
    required int branchId,
    required int userId,
    required String role,
  }) async {
    await _dio.put<Map<String, dynamic>>(
      '/branches/$branchId/users/$userId',
      data: {'is_default': false, 'role': role},
    );
  }

  Future<void> removeUser({required int branchId, required int userId}) async {
    await _dio.delete<Map<String, dynamic>>(
      '/branches/$branchId/users/$userId',
    );
  }
}

class BranchManagementData {
  const BranchManagementData({
    required this.branches,
    required this.availableUsers,
    required this.availableRoles,
  });

  final List<ManagedBranch> branches;
  final List<BranchAvailableUser> availableUsers;
  final List<String> availableRoles;

  factory BranchManagementData.fromJson(Map<String, dynamic> json) {
    return BranchManagementData(
      branches: (json['data'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(ManagedBranch.fromJson)
          .toList(),
      availableUsers: (json['available_users'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(BranchAvailableUser.fromJson)
          .toList(),
      availableRoles: (json['available_roles'] as List<dynamic>? ?? const [])
          .map((role) => role.toString())
          .where((role) => role.isNotEmpty)
          .toList(),
    );
  }
}

class ManagedBranch {
  const ManagedBranch({
    required this.id,
    required this.code,
    required this.name,
    required this.address,
    required this.phone,
    required this.timezone,
    required this.isActive,
    required this.activeUsersCount,
    required this.activeMenusCount,
    required this.users,
  });

  final int id;
  final String code;
  final String name;
  final String? address;
  final String? phone;
  final String timezone;
  final bool isActive;
  final int activeUsersCount;
  final int activeMenusCount;
  final List<ManagedBranchMember> users;

  factory ManagedBranch.fromJson(Map<String, dynamic> json) {
    return ManagedBranch(
      id: (json['id'] as num).toInt(),
      code: json['code']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      address: json['address']?.toString(),
      phone: json['phone']?.toString(),
      timezone: json['timezone']?.toString() ?? 'Asia/Jakarta',
      isActive: json['is_active'] == true || json['is_active'] == 1,
      activeUsersCount: (json['active_users_count'] as num?)?.toInt() ?? 0,
      activeMenusCount: (json['active_menus_count'] as num?)?.toInt() ?? 0,
      users: (json['users'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(ManagedBranchMember.fromJson)
          .toList(),
    );
  }
}

class ManagedBranchMember {
  const ManagedBranchMember({
    required this.id,
    required this.name,
    required this.username,
    required this.role,
    required this.isDefault,
    required this.isActive,
  });

  final int id;
  final String name;
  final String username;
  final String? role;
  final bool isDefault;
  final bool isActive;

  factory ManagedBranchMember.fromJson(Map<String, dynamic> json) {
    return ManagedBranchMember(
      id: (json['id'] as num).toInt(),
      name: json['name']?.toString() ?? '-',
      username: json['username']?.toString() ?? '-',
      role: json['role']?.toString(),
      isDefault: json['is_default'] == true || json['is_default'] == 1,
      isActive: json['is_active'] == true || json['is_active'] == 1,
    );
  }
}

class BranchAvailableUser {
  const BranchAvailableUser({
    required this.id,
    required this.name,
    required this.username,
    required this.role,
    required this.isActive,
  });

  final int id;
  final String name;
  final String username;
  final String? role;
  final bool isActive;

  factory BranchAvailableUser.fromJson(Map<String, dynamic> json) {
    return BranchAvailableUser(
      id: (json['id'] as num).toInt(),
      name: json['name']?.toString() ?? '-',
      username: json['username']?.toString() ?? '-',
      role: json['role']?.toString(),
      isActive: json['is_active'] == true || json['is_active'] == 1,
    );
  }
}
