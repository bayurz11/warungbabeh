import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:restopos_mobile/app/network/api_client.dart';

final printRepositoryProvider = Provider<PrintRepository>((ref) {
  return PrintRepository(ref.watch(authorizedDioProvider));
});

class PrintRepository {
  const PrintRepository(this._dio);

  final Dio _dio;

  Future<List<PrinterConnectionItem>> fetchPrinters() async {
    final response = await _dio.get<Map<String, dynamic>>('/printers');
    final items = (response.data?['data'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(PrinterConnectionItem.fromJson)
        .toList();

    return items;
  }

  Future<void> sendTestPrint({required int printerId}) async {
    await _dio.post<Map<String, dynamic>>('/printers/$printerId/test');
  }

  Future<List<PrintJobItem>> fetchPrintJobs({int perPage = 10}) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/print-jobs',
      queryParameters: {'per_page': perPage},
    );
    final items = (response.data?['data'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(PrintJobItem.fromJson)
        .toList();

    return items;
  }

  Future<void> cancelPrintJob({required int printJobId}) async {
    await _dio.patch<Map<String, dynamic>>('/print-jobs/$printJobId/cancel');
  }

  Future<void> printReceipt({required int billId}) async {
    await _dio.post<Map<String, dynamic>>(
      '/print/receipt',
      data: {'bill_id': billId},
    );
  }

  Future<void> printPreBill({required int billId}) async {
    await _dio.post<Map<String, dynamic>>(
      '/print/pre-bill',
      data: {'bill_id': billId},
    );
  }

  Future<List<int>> downloadReceiptPdf({required int billId}) async {
    final response = await _dio.get<List<int>>(
      '/print/receipt/$billId/pdf',
      options: Options(responseType: ResponseType.bytes),
    );

    return response.data ?? const <int>[];
  }

  Future<List<int>> downloadPreBillPdf({required int billId}) async {
    final response = await _dio.get<List<int>>(
      '/print/pre-bill/$billId/pdf',
      options: Options(responseType: ResponseType.bytes),
    );

    return response.data ?? const <int>[];
  }
}

class PrinterConnectionItem {
  const PrinterConnectionItem({
    required this.id,
    required this.name,
    required this.printerType,
    required this.connectionType,
    required this.address,
    required this.stationType,
    required this.isActive,
    required this.statusLabel,
    this.latestJob,
  });

  final int id;
  final String name;
  final String printerType;
  final String? connectionType;
  final String? address;
  final String? stationType;
  final bool isActive;
  final String statusLabel;
  final PrinterJobSnapshot? latestJob;

  factory PrinterConnectionItem.fromJson(Map<String, dynamic> json) {
    return PrinterConnectionItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? '-',
      printerType: json['printer_type']?.toString() ?? '-',
      connectionType: json['connection_type']?.toString(),
      address: json['address']?.toString(),
      stationType: json['station_type']?.toString(),
      isActive: json['is_active'] == true,
      statusLabel: json['status_label']?.toString() ?? '-',
      latestJob: json['latest_job'] is Map<String, dynamic>
          ? PrinterJobSnapshot.fromJson(
              json['latest_job'] as Map<String, dynamic>,
            )
          : null,
    );
  }
}

class PrinterJobSnapshot {
  const PrinterJobSnapshot({
    required this.id,
    required this.jobType,
    required this.status,
    this.createdAt,
  });

  final int id;
  final String jobType;
  final String status;
  final DateTime? createdAt;

  factory PrinterJobSnapshot.fromJson(Map<String, dynamic> json) {
    return PrinterJobSnapshot(
      id: (json['id'] as num?)?.toInt() ?? 0,
      jobType: json['job_type']?.toString() ?? '-',
      status: json['status']?.toString() ?? '-',
      createdAt: _parseDateTime(json['created_at']),
    );
  }

  static DateTime? _parseDateTime(Object? value) {
    if (value == null) {
      return null;
    }

    final parsed = DateTime.tryParse(value.toString());
    if (parsed == null) {
      return null;
    }

    return parsed.isUtc ? parsed.toLocal() : parsed;
  }
}

class PrintJobItem {
  const PrintJobItem({
    required this.id,
    required this.jobType,
    required this.referenceType,
    required this.referenceId,
    required this.status,
    required this.attemptCount,
    required this.createdAt,
    this.printedAt,
    this.cancelledAt,
    this.printer,
  });

  final int id;
  final String jobType;
  final String referenceType;
  final int referenceId;
  final String status;
  final int attemptCount;
  final DateTime? createdAt;
  final DateTime? printedAt;
  final DateTime? cancelledAt;
  final PrintJobPrinter? printer;

  factory PrintJobItem.fromJson(Map<String, dynamic> json) {
    return PrintJobItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      jobType: json['job_type']?.toString() ?? '-',
      referenceType: json['reference_type']?.toString() ?? '-',
      referenceId: (json['reference_id'] as num?)?.toInt() ?? 0,
      status: json['status']?.toString() ?? '-',
      attemptCount: (json['attempt_count'] as num?)?.toInt() ?? 0,
      createdAt: PrinterJobSnapshot._parseDateTime(json['created_at']),
      printedAt: PrinterJobSnapshot._parseDateTime(json['printed_at']),
      cancelledAt: PrinterJobSnapshot._parseDateTime(json['cancelled_at']),
      printer: json['printer'] is Map<String, dynamic>
          ? PrintJobPrinter.fromJson(json['printer'] as Map<String, dynamic>)
          : null,
    );
  }
}

class PrintJobPrinter {
  const PrintJobPrinter({
    required this.id,
    required this.name,
    this.stationType,
  });

  final int id;
  final String name;
  final String? stationType;

  factory PrintJobPrinter.fromJson(Map<String, dynamic> json) {
    return PrintJobPrinter(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? '-',
      stationType: json['station_type']?.toString(),
    );
  }
}
