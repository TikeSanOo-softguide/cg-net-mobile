import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_endpoints/api_endpoints.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/dio_client/dio_client.dart';
import '../../models/requests/installation_application/installation_application_model.dart';

class PayBillQuote {
  const PayBillQuote({
    required this.account,
    required this.serviceType,
    required this.productId,
    required this.productName,
    this.productNameEn = '',
    this.productNameMy = '',
    this.productNameZh = '',
    required this.productLine,
    this.productLineEn = '',
    this.productLineMy = '',
    this.productLineZh = '',
    required this.productPrice,
    required this.productSpeed,
    required this.duration,
    required this.endTime,
    required this.customerName,
    required this.phone,
    required this.address,
    required this.outstandingAmount,
    this.monthCycle = 0,
    this.monthCycleUnit = '',
  });

  final String account;
  final String serviceType;
  final String productId;
  final String productName;
  final String productNameEn;
  final String productNameMy;
  final String productNameZh;
  final String productLine;
  final String productLineEn;
  final String productLineMy;
  final String productLineZh;
  final num productPrice;
  final String productSpeed;
  final String duration;
  final String endTime;
  final String customerName;
  final String phone;
  final String address;
  final num outstandingAmount;
  final int monthCycle;
  final String monthCycleUnit;

  PayBillQuote applyProduct(InstallationApplicationOption product) {
    return PayBillQuote(
      account: account,
      serviceType: serviceType,
      productId: product.productId,
      productName: product.productName.trim().isEmpty
          ? productName
          : product.productName,
      productNameEn: productNameEn,
      productNameMy: productNameMy,
      productNameZh: productNameZh,
      productLine: productLine,
      productLineEn: productLineEn,
      productLineMy: productLineMy,
      productLineZh: productLineZh,
      productPrice: product.productPrice,
      productSpeed: productSpeed,
      duration: duration,
      endTime: endTime,
      customerName: customerName,
      phone: phone,
      address: address,
      outstandingAmount: product.productPrice,
      monthCycle: product.monthCycle,
      monthCycleUnit: product.monthCycleUnit,
    );
  }

  factory PayBillQuote.fromJson(Map<String, dynamic> json) {
    final cycle = _num(json['month_cycle']).round();
    return PayBillQuote(
      account: json['account']?.toString() ?? '',
      serviceType: json['service_type']?.toString() ?? '',
      productId: json['product_id']?.toString() ?? '',
      productName:
          (json['product_name'] ?? json['productName'])?.toString() ?? '',
      productNameEn:
          (json['product_name_en'] ?? json['productNameEn'])?.toString() ?? '',
      productNameMy:
          (json['product_name_my'] ?? json['productNameMy'])?.toString() ?? '',
      productNameZh:
          (json['product_name_zh'] ?? json['productNameZh'])?.toString() ?? '',
      productLine:
          (json['product_line'] ?? json['productLine'])?.toString() ?? '',
      productLineEn:
          (json['product_line_en'] ?? json['productLineEn'])?.toString() ?? '',
      productLineMy:
          (json['product_line_my'] ?? json['productLineMy'])?.toString() ?? '',
      productLineZh:
          (json['product_line_zh'] ?? json['productLineZh'])?.toString() ?? '',
      productPrice: _num(json['product_price']),
      productSpeed: json['product_speed']?.toString() ?? '',
      duration: json['duration']?.toString() ?? '',
      endTime: json['end_time']?.toString() ?? '',
      customerName: json['customer_name']?.toString() ?? '',
      phone: json['phone']?.toString() ?? '',
      address: json['address']?.toString() ?? '',
      outstandingAmount: _num(json['outstanding_amount']),
      monthCycle:
          cycle > 0 ? cycle : _cycleFromDuration(json['duration']?.toString()),
      monthCycleUnit: json['month_cycle_unit']?.toString() ??
          _unitFromDuration(json['duration']?.toString()),
    );
  }

  String productLineFor(String locale) {
    final localized = switch (locale.trim().toLowerCase()) {
      'my' => productLineMy,
      'zh' => productLineZh,
      _ => productLineEn,
    }
        .trim();
    return localized.isNotEmpty ? localized : productLine.trim();
  }

  String productNameFor(String locale) {
    final localized = switch (locale.trim().toLowerCase()) {
      'my' => productNameMy,
      'zh' => productNameZh,
      _ => productNameEn,
    }
        .trim();
    return localized.isNotEmpty ? localized : productName.trim();
  }
}

class PayBillReceipt {
  PayBillReceipt({
    required this.transactionNo,
    this.orderNo = '',
    required this.amount,
    required this.status,
    this.account = '',
    this.serviceType = '',
    this.productName = '',
    this.productId = '',
    this.productSpeed = '',
    this.productLine = '',
    this.productLineEn = '',
    this.productLineMy = '',
    this.productLineZh = '',
    this.monthCycle = 0,
    this.monthCycleUnit = '',
    this.customerName = '',
    this.endTime = '',
    String? remark,
    this.createdAt,
  }) : remark = remark ?? '';

  final String transactionNo;
  final String orderNo;
  final String amount;
  final String status;
  final String account;
  final String serviceType;
  final String productName;
  final String productId;
  final String productSpeed;
  final String productLine;
  final String productLineEn;
  final String productLineMy;
  final String productLineZh;
  final int monthCycle;
  final String monthCycleUnit;
  final String customerName;
  final String endTime;
  final String remark;
  final DateTime? createdAt;

  factory PayBillReceipt.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map
        ? Map<String, dynamic>.from(json['data'] as Map)
        : json;
    final package = data['package'] is Map
        ? Map<String, dynamic>.from(data['package'] as Map)
        : const <String, dynamic>{};
    return PayBillReceipt(
      transactionNo: data['transaction_no']?.toString() ?? '',
      orderNo: data['order_no']?.toString() ?? '',
      amount: data['amount']?.toString() ?? '',
      status: (data['billing_status'] ?? data['status'])?.toString() ?? '',
      account: data['account']?.toString() ?? '',
      serviceType: data['service_type']?.toString() ?? '',
      productName: package['product_name']?.toString() ?? '',
      productId: package['product_id']?.toString() ?? '',
      productSpeed: package['product_speed']?.toString() ?? '',
      productLine:
          (package['product_line'] ?? package['productLine'])?.toString() ?? '',
      productLineEn: (package['product_line_en'] ?? package['productLineEn'])
              ?.toString() ??
          '',
      productLineMy: (package['product_line_my'] ?? package['productLineMy'])
              ?.toString() ??
          '',
      productLineZh: (package['product_line_zh'] ?? package['productLineZh'])
              ?.toString() ??
          '',
      monthCycle: _num(package['month_cycle']).round(),
      monthCycleUnit: package['month_cycle_unit']?.toString() ?? '',
      customerName: _text(data['customer_name'] ?? data['account_name']),
      endTime: _text(data['end_time']),
      remark: _text(data['remark']),
      createdAt: _parseTime(data['confirmed_at'] ?? data['created_at']),
    );
  }

  String get productLabel {
    final name = productName.trim();
    final id = productId.trim();
    if (name.isEmpty) return id;
    if (id.isEmpty) return name;
    return '$name · $id';
  }

  String productLineFor(String locale) {
    final localized = switch (locale.trim().toLowerCase()) {
      'my' => productLineMy,
      'zh' => productLineZh,
      _ => productLineEn,
    }
        .trim();
    return localized.isNotEmpty ? localized : productLine.trim();
  }

  int get amountPoints {
    final parsed = num.tryParse(amount.trim());
    if (parsed == null) return 0;
    return parsed.round();
  }
}

class PayBillRepository {
  PayBillRepository(this._dio);

  final Dio _dio;

  Future<PayBillQuote> check({
    required String accountNumber,
    required String serviceType,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        ApiEndpoints.internetBillCheck,
        data: {
          'account_number': accountNumber,
          'service_type': serviceType,
        },
      );
      final body = response.data ?? {};
      final data = body['data'] is Map
          ? Map<String, dynamic>.from(body['data'] as Map)
          : <String, dynamic>{};
      return PayBillQuote.fromJson(data);
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<PayBillReceipt> pay({
    required String accountNumber,
    required String serviceType,
    required String idempotencyKey,
    required String password,
    String remark = '',
    String productId = '',
  }) async {
    try {
      final note = remark.trim();
      final selectedProductId = productId.trim();
      final response = await _dio.post<Map<String, dynamic>>(
        ApiEndpoints.internetBillPay,
        data: {
          'broadband_account_number': accountNumber,
          'service_type': serviceType,
          'idempotency_key': idempotencyKey,
          'password': password,
          if (note.isNotEmpty) 'remark': note,
          if (selectedProductId.isNotEmpty) 'product_id': selectedProductId,
        },
      );
      return PayBillReceipt.fromJson(response.data ?? {});
    } on DioException catch (error) {
      if (error.response?.statusCode == 202) {
        final payload = error.response?.data;
        if (payload is Map) {
          return PayBillReceipt.fromJson(Map<String, dynamic>.from(payload));
        }
      }
      throw ApiException.fromDio(error);
    }
  }
}

/// Linked accounts store CG Router as "CG Router". Bill APIs accept FTTH and CG.
String payBillServiceType(String? raw) {
  final value = raw?.trim() ?? '';
  if (value == 'CG' || value == 'CG Router') return 'CG';
  return value;
}

String _text(Object? value) {
  if (value == null) return '';
  final text = value.toString().trim();
  if (text.isEmpty || text.toLowerCase() == 'null') return '';
  return text;
}

num _num(Object? value) {
  if (value is num) return value;
  return num.tryParse(value?.toString() ?? '') ?? 0;
}

int _cycleFromDuration(String? raw) {
  final match = RegExp(r'\d+').firstMatch(raw ?? '');
  return int.tryParse(match?.group(0) ?? '') ?? 0;
}

String _unitFromDuration(String? raw) {
  final text = raw ?? '';
  if (text.contains('天')) return '天';
  if (text.contains('月')) return '月';
  return '';
}

DateTime? _parseTime(Object? raw) {
  final text = raw?.toString().trim() ?? '';
  if (text.isEmpty) return null;
  return DateTime.tryParse(text.replaceFirst(' ', 'T'));
}

final payBillRepositoryProvider = Provider<PayBillRepository>((ref) {
  return PayBillRepository(ref.watch(dioProvider));
});
