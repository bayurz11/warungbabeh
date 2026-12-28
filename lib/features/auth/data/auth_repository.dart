import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:restopos_mobile/app/network/api_client.dart';
import 'package:restopos_mobile/features/auth/data/models/app_session.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(ref.watch(publicDioProvider));
});

class AuthRepository {
  const AuthRepository(this._dio);

  final Dio _dio;

  Future<AppSession> login({
    required String username,
    required String password,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/auth/login',
      data: {'username': username, 'password': password},
    );

    return AppSession.fromJson(response.data!);
  }

  Future<void> logout({required String token}) async {
    try {
      await _dio.post<void>(
        '/auth/logout',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
    } catch (_) {
      // Local session should still be cleared if the remote revoke fails.
    }
  }

  Future<void> registerPushToken({
    required String accessToken,
    required String fcmToken,
  }) async {
    await _dio.put<void>(
      '/auth/push-token',
      data: {'token': fcmToken, 'platform': 'android'},
      options: Options(headers: {'Authorization': 'Bearer $accessToken'}),
    );
  }

  Future<void> unregisterPushToken({
    required String accessToken,
    required String fcmToken,
  }) async {
    await _dio.delete<void>(
      '/auth/push-token',
      data: {'token': fcmToken},
      options: Options(headers: {'Authorization': 'Bearer $accessToken'}),
    );
  }

  Future<AuthUser> fetchCurrentUser({required String token}) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/auth/me',
      options: Options(headers: {'Authorization': 'Bearer $token'}),
    );

    return AuthUser.fromJson(response.data!['user'] as Map<String, dynamic>);
  }

  Future<void> switchBranch({
    required String token,
    required int branchId,
  }) async {
    await _dio.post<void>(
      '/auth/switch-branch',
      data: {'branch_id': branchId},
      options: Options(headers: {'Authorization': 'Bearer $token'}),
    );
  }
}
