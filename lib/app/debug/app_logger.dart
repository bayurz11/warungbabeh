import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

class AppLogger {
  AppLogger._();

  static const int _maxLogBytes = 2 * 1024 * 1024;
  static const int _maxArchivedFiles = 3;
  static File? _logFile;
  static final List<String> _buffer = <String>[];
  static bool _initialized = false;
  static bool _flushing = false;

  static Future<void> init() async {
    if (_initialized) {
      return;
    }

    try {
      final directory = await getApplicationSupportDirectory();
      final logDirectory = Directory(
        '${directory.path}${Platform.pathSeparator}logs',
      );
      if (!await logDirectory.exists()) {
        await logDirectory.create(recursive: true);
      }
      _logFile = File(
        '${logDirectory.path}${Platform.pathSeparator}restopos_mobile.log',
      );
      if (!await _logFile!.exists()) {
        await _logFile!.create(recursive: true);
      }
      await _rotateIfNeeded(0);
      _initialized = true;
      log('LOGGER', 'Logger initialized at ${_logFile!.path}');
    } catch (error, stackTrace) {
      debugPrint('LOGGER init failed: $error\n$stackTrace');
    }
  }

  static String? get logFilePath => _logFile?.path;

  static void log(String tag, String message) {
    final line =
        '[${DateTime.now().toIso8601String()}] [$tag] ${_sanitize(message)}';
    debugPrint(line);
    _buffer.add(line);
    unawaited(_flush());
  }

  static void logError(
    String tag,
    Object error, {
    StackTrace? stackTrace,
    String? message,
  }) {
    final detail = StringBuffer();
    if (message != null && message.trim().isNotEmpty) {
      detail.write('$message | ');
    }
    detail.write(error.toString());
    log(tag, detail.toString());
    if (stackTrace != null) {
      final stackLines = stackTrace.toString().trimRight().split('\n').take(40);
      for (final stackLine in stackLines) {
        log(tag, stackLine);
      }
    }
  }

  static Future<void> _flush() async {
    if (_flushing || _logFile == null || _buffer.isEmpty) {
      return;
    }

    _flushing = true;
    try {
      final lines = List<String>.from(_buffer);
      _buffer.clear();
      final payload = '${lines.join('\n')}\n';
      await _rotateIfNeeded(payload.length);
      await _logFile!.writeAsString(
        payload,
        mode: FileMode.append,
        flush: true,
      );
    } catch (error, stackTrace) {
      debugPrint('LOGGER flush failed: $error\n$stackTrace');
    } finally {
      _flushing = false;
      if (_buffer.isNotEmpty) {
        unawaited(_flush());
      }
    }
  }

  static Future<void> _rotateIfNeeded(int incomingBytes) async {
    final file = _logFile;
    if (file == null || !await file.exists()) {
      return;
    }

    if (await file.length() + incomingBytes < _maxLogBytes) {
      return;
    }

    final oldest = File('${file.path}.$_maxArchivedFiles');
    if (await oldest.exists()) {
      await oldest.delete();
    }

    for (var index = _maxArchivedFiles - 1; index >= 1; index--) {
      final source = File('${file.path}.$index');
      if (await source.exists()) {
        await source.rename('${file.path}.${index + 1}');
      }
    }

    if (await file.length() > 0) {
      await file.rename('${file.path}.1');
      _logFile = File(file.path);
      await _logFile!.create(recursive: true);
    }
  }

  static String _sanitize(String message) {
    var value = message.length > 8000
        ? '${message.substring(0, 8000)} [TRUNCATED]'
        : message;
    value = value.replaceAll(
      RegExp(r'Bearer\s+[A-Za-z0-9._~+/=-]+', caseSensitive: false),
      'Bearer [REDACTED]',
    );
    value = value.replaceAll(
      RegExp(
        r'"(?:token|guest_token|password)"\s*:\s*"[^"]*"',
        caseSensitive: false,
      ),
      '"credential":"[REDACTED]"',
    );
    value = value.replaceAll(
      RegExp(r'[A-Z0-9._%+\-]+@[A-Z0-9.\-]+\.[A-Z]{2,}', caseSensitive: false),
      '[EMAIL]',
    );
    return value.replaceAll(
      RegExp(r'(?<!\d)(?:\+62|62|0)8\d{7,12}(?!\d)'),
      '[PHONE]',
    );
  }
}

class AppNavigationObserver extends NavigatorObserver {
  void _logRoute(
    String action,
    Route<dynamic>? route,
    Route<dynamic>? previousRoute,
  ) {
    AppLogger.log(
      'NAV',
      '$action | route=${route?.settings.name ?? route.runtimeType} '
          '| previous=${previousRoute?.settings.name ?? previousRoute.runtimeType}',
    );
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _logRoute('push', route, previousRoute);
    super.didPush(route, previousRoute);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _logRoute('pop', route, previousRoute);
    super.didPop(route, previousRoute);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _logRoute('remove', route, previousRoute);
    super.didRemove(route, previousRoute);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    AppLogger.log(
      'NAV',
      'replace | new=${newRoute?.settings.name ?? newRoute.runtimeType} '
          '| old=${oldRoute?.settings.name ?? oldRoute.runtimeType}',
    );
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
  }
}
