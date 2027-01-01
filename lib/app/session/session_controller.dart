import 'dart:convert';
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:restopos_mobile/features/auth/data/auth_repository.dart';
import 'package:restopos_mobile/features/auth/data/models/app_session.dart';
import 'package:restopos_mobile/app/notifications/push_notification_service.dart';

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('SharedPreferences must be overridden in main().');
});
final secureStorageProvider = Provider<FlutterSecureStorage>((ref) {
  throw UnimplementedError(
    'FlutterSecureStorage must be overridden in main().',
  );
});
final initialSessionJsonProvider = Provider<String?>((ref) => null);

final sessionControllerProvider =
    NotifierProvider<SessionController, SessionState>(SessionController.new);

class SessionController extends Notifier<SessionState> {
  static const _sessionKey = 'app_session';
  static const _lastUsernameKey = 'last_login_username';

  @override
  SessionState build() {
    final secureStorage = ref.watch(secureStorageProvider);
    final rawSession = ref.watch(initialSessionJsonProvider);

    if (rawSession == null || rawSession.isEmpty) {
      return const SessionState();
    }

    try {
      final session = AppSession.fromJson(
        jsonDecode(rawSession) as Map<String, dynamic>,
      );

      unawaited(
        Future<void>.microtask(
          () => ref
              .read(pushNotificationServiceProvider)
              .syncToken(session.token),
        ),
      );

      return SessionState(session: session);
    } catch (_) {
      secureStorage.delete(key: _sessionKey);

      return const SessionState();
    }
  }

  Future<bool> signIn({
    required String username,
    required String password,
  }) async {
    state = state.copyWith(isLoading: true, errorMessage: null);

    try {
      final session = await ref
          .read(authRepositoryProvider)
          .login(username: username, password: password);
      final prefs = ref.read(sharedPreferencesProvider);
      final secureStorage = ref.read(secureStorageProvider);

      await secureStorage.write(
        key: _sessionKey,
        value: jsonEncode(session.toJson()),
      );
      await prefs.setString(_lastUsernameKey, username);

      state = SessionState(session: session);
      unawaited(
        ref.read(pushNotificationServiceProvider).syncToken(session.token),
      );
      return true;
    } catch (error) {
      state = state.copyWith(isLoading: false, errorMessage: _mapError(error));
      return false;
    }
  }

  Future<void> logout() async {
    final session = state.session;

    if (session != null) {
      await ref
          .read(pushNotificationServiceProvider)
          .unregisterToken(session.token);
      await ref.read(authRepositoryProvider).logout(token: session.token);
    }

    final secureStorage = ref.read(secureStorageProvider);
    await secureStorage.delete(key: _sessionKey);

    state = const SessionState();
  }

  Future<void> refreshCurrentUser() async {
    final session = state.session;
    if (session == null) {
      return;
    }

    try {
      final user = await ref
          .read(authRepositoryProvider)
          .fetchCurrentUser(token: session.token);
      final refreshedSession = AppSession(token: session.token, user: user);
      final secureStorage = ref.read(secureStorageProvider);

      await secureStorage.write(
        key: _sessionKey,
        value: jsonEncode(refreshedSession.toJson()),
      );
      state = SessionState(session: refreshedSession);
    } on DioException catch (error) {
      if (error.response?.statusCode != 401) {
        return;
      }

      final secureStorage = ref.read(secureStorageProvider);
      await secureStorage.delete(key: _sessionKey);
      state = const SessionState();
    } catch (_) {
      // Keep the cached session available while the device is offline.
    }
  }

  Future<bool> switchBranch(int branchId) async {
    final session = state.session;
    if (session == null || session.user.activeBranch?.id == branchId) {
      return session != null;
    }

    state = state.copyWith(isLoading: true, errorMessage: null);

    try {
      final repository = ref.read(authRepositoryProvider);
      await repository.switchBranch(token: session.token, branchId: branchId);
      final user = await repository.fetchCurrentUser(token: session.token);
      final refreshedSession = AppSession(token: session.token, user: user);

      await ref
          .read(secureStorageProvider)
          .write(
            key: _sessionKey,
            value: jsonEncode(refreshedSession.toJson()),
          );
      state = SessionState(session: refreshedSession);
      unawaited(
        ref.read(pushNotificationServiceProvider).syncToken(session.token),
      );
      return true;
    } catch (error) {
      state = state.copyWith(isLoading: false, errorMessage: _mapError(error));
      return false;
    }
  }

  void clearError() {
    if (state.errorMessage == null) {
      return;
    }

    state = state.copyWith(errorMessage: null);
  }

  String getLastLoginUsername() {
    final prefs = ref.read(sharedPreferencesProvider);
    return prefs.getString(_lastUsernameKey) ?? '';
  }

  String _mapError(Object error) {
    if (error is DioException) {
      final statusCode = error.response?.statusCode;
      final responseData = error.response?.data;
      final responseMessage = switch (responseData) {
        Map<String, dynamic> map => map['message']?.toString() ?? '',
        _ => '',
      };

      if (statusCode == 401 || statusCode == 422) {
        return 'Username/email atau password salah.';
      }

      if (responseMessage.contains('Username atau password tidak valid') ||
          responseMessage.contains('Invalid credentials')) {
        return 'Username/email atau password salah.';
      }
    }

    final message = error.toString();

    if (message.contains('Username atau password tidak valid')) {
      return 'Username/email atau password salah.';
    }

    if (message.contains('Failed host lookup') ||
        message.contains('Connection refused')) {
      return 'Aplikasi belum dapat terhubung. Periksa koneksi lalu coba lagi.';
    }

    return 'Masuk belum berhasil. Coba lagi beberapa saat lagi.';
  }
}

class SessionState {
  const SessionState({this.session, this.isLoading = false, this.errorMessage});

  final AppSession? session;
  final bool isLoading;
  final String? errorMessage;

  bool get isAuthenticated => session != null;

  SessionState copyWith({
    AppSession? session,
    bool? isLoading,
    String? errorMessage,
    bool clearSession = false,
  }) {
    return SessionState(
      session: clearSession ? null : (session ?? this.session),
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
    );
  }
}
