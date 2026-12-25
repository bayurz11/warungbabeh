import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:restopos_mobile/app/config/api_config.dart';
import 'package:restopos_mobile/app/session/session_controller.dart';

final publicDioProvider = Provider<Dio>((ref) {
  final dio = Dio(
    BaseOptions(
      baseUrl: ApiConfig.baseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 20),
      sendTimeout: const Duration(seconds: 15),
      headers: const {
        'Accept': 'application/json',
      },
    ),
  );

  dio.interceptors.add(_TransientFailureInterceptor(dio));
  return dio;
});

final authorizedDioProvider = Provider<Dio>((ref) {
  final session = ref.watch(sessionControllerProvider).session;
  final dio = Dio(
    BaseOptions(
      baseUrl: ApiConfig.baseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 20),
      sendTimeout: const Duration(seconds: 15),
      headers: {
        'Accept': 'application/json',
        if (session != null) 'Authorization': 'Bearer ${session.token}',
      },
    ),
  );

  dio.interceptors.add(_TransientFailureInterceptor(dio));
  return dio;
});

class _TransientFailureInterceptor extends Interceptor {
  _TransientFailureInterceptor(this._dio);

  final Dio _dio;

  @override
  Future<void> onError(
    DioException error,
    ErrorInterceptorHandler handler,
  ) async {
    final request = error.requestOptions;
    final retryCount = (request.extra['retry_count'] as int?) ?? 0;
    final isSafeMethod = request.method.toUpperCase() == 'GET';
    final statusCode = error.response?.statusCode;
    final isTransient = error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.connectionError ||
        statusCode == 502 ||
        statusCode == 503 ||
        statusCode == 504;

    if (!isSafeMethod || !isTransient || retryCount >= 1) {
      handler.next(error);
      return;
    }

    request.extra['retry_count'] = retryCount + 1;
    await Future<void>.delayed(const Duration(milliseconds: 700));

    try {
      handler.resolve(await _dio.fetch<dynamic>(request));
    } on DioException catch (retryError) {
      handler.next(retryError);
    }
  }
}
