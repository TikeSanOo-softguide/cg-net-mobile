import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_endpoints/api_endpoints.dart';
import '../../core/network/message_codes.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/dio_client/dio_client.dart';

class PackageBuyApiResult {
  const PackageBuyApiResult({
    required this.isSuccess,
    this.message,
    this.transactionNo,
    this.orderNo,
    this.status = '',
    this.totalData,
  });

  final bool isSuccess;
  final String? message;
  final String? transactionNo;
  final String? orderNo;
  final String status;
  final String? totalData;
}

class PackageBuyRepository {
  PackageBuyRepository(this._dio);

  final Dio _dio;

  Future<PackageBuyApiResult> buyPackage({
    required String productId,
    required String password,
    required String idempotencyKey,
  }) async {
    try {
      final response = await _dio.post<dynamic>(
        ApiEndpoints.packagesBuy,
        data: {
          'product_id': productId,
          'password': password,
        },
        options: Options(
          headers: {'Idempotency-Key': idempotencyKey},
        ),
      );
      return _resultFrom(response.data, response.statusCode);
    } on DioException catch (error) {
      if (error.response?.statusCode == 202) {
        return _resultFrom(error.response?.data, 202);
      }
      throw ApiException.fromDio(error);
    }
  }

  static PackageBuyApiResult _resultFrom(Object? payload, int? statusCode) {
    final root = _asMap(payload);
    final data = _asMap(root['data']);
    final package = _asMap(data['package']);
    final totalData = package['total_data']?.toString().trim() ??
        package['totalData']?.toString().trim();
    return PackageBuyApiResult(
      isSuccess: _resolveSuccess(statusCode, root),
      message: _message(root),
      transactionNo: root['transaction_no']?.toString() ??
          data['transaction_no']?.toString() ??
          data['id']?.toString(),
      orderNo: root['order_no']?.toString() ?? data['order_no']?.toString(),
      status: data['status']?.toString() ?? root['status']?.toString() ?? '',
      totalData: (totalData == null || totalData.isEmpty) ? null : totalData,
    );
  }

  static String? _message(Map<String, dynamic> root) {
    final code = root['code']?.toString().trim().toUpperCase();
    if (MessageCodes.isKnown(code)) return code;
    final message = root['message']?.toString().trim();
    if (message == null || message.isEmpty) return null;
    return message;
  }

  static bool _resolveSuccess(int? statusCode, Map<String, dynamic> data) {
    final explicit = data['success'];
    if (explicit is bool) return explicit;
    if (explicit is num) return explicit != 0;
    if (explicit is String) {
      final lower = explicit.toLowerCase();
      if (lower == 'true' || lower == 'ok' || lower == 'success') return true;
      if (lower == 'false' || lower == 'error' || lower == 'failed') {
        return false;
      }
    }
    if (statusCode == 202) return false;
    return (statusCode ?? 500) >= 200 && (statusCode ?? 500) < 300;
  }

  static Map<String, dynamic> _asMap(Object? value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) {
      return value.map(
        (key, mapValue) => MapEntry(key.toString(), mapValue),
      );
    }
    return const {};
  }
}

final packageBuyRepositoryProvider = Provider<PackageBuyRepository>((ref) {
  return PackageBuyRepository(ref.watch(dioProvider));
});
