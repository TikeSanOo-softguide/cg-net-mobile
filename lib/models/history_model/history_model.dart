import '../../core/network/message_codes.dart';

class HistoryModel {
  const HistoryModel({
    required this.id,
    required this.type,
    required this.description,
    required this.amount,
    required this.transactionNo,
    required this.createdAt,
    this.status = '',
    this.direction = '',
    this.titleCode = '',
    this.descriptionCode = '',
    this.account = '',
    this.accountName = '',
    this.serviceType = '',
    this.orderNo = '',
    this.remark = '',
    this.productName = '',
    this.productLine = '',
    this.productSpeed = '',
    this.endTime = '',
    this.totalData = '',
    this.monthCycle = '',
    this.monthCycleUnit = '',
    this.productId = '',
    this.serialMasked = '',
  });

  final String id;
  final String type;
  final String description;
  final num? amount;
  final String? transactionNo;
  final DateTime createdAt;
  final String status;
  final String direction;
  final String titleCode;
  final String descriptionCode;
  final String account;
  final String accountName;
  final String serviceType;
  final String orderNo;
  final String remark;
  final String productName;
  final String productLine;
  final String productSpeed;
  final String endTime;
  final String totalData;
  final String monthCycle;
  final String monthCycleUnit;
  final String productId;
  final String serialMasked;

  bool get isCredit => direction.toLowerCase() == 'credit';
  bool get isDebit => direction.toLowerCase() == 'debit';

  factory HistoryModel.fromJson(Map<String, dynamic> json) {
    final package = json['package'];
    final packageMap = package is Map ? package : const {};
    final packageName = packageMap['product_name']?.toString().trim() ?? '';
    final productSpeed = packageMap['product_speed']?.toString().trim() ?? '';
    final totalData = packageMap['total_data']?.toString().trim() ??
        packageMap['totalData']?.toString().trim() ??
        '';
    final remark = json['remark']?.toString().trim() ?? '';
    final note = (remark.isNotEmpty
                ? remark
                : (json['note'] ?? json['description']))
            ?.toString()
            .trim() ??
        '';
    final isBillHistory = json['order_no'] != null ||
        json['account'] != null ||
        json['service_type'] != null ||
        json['package'] != null;
    final type = json['type']?.toString().trim() ?? '';
    final status = json['status']?.toString() ?? '';
    final statusCode =
        isBillHistory ? _messageCodeForStatus(status) : null;
    final titleCode = json['title_code']?.toString().trim() ?? '';
    final descriptionCode = json['description_code']?.toString().trim() ?? '';

    return HistoryModel(
      id: json['id']?.toString() ?? '',
      type: type.isNotEmpty ? type : (isBillHistory ? 'ftth_bill' : ''),
      description: note.isNotEmpty ? note : packageName,
      amount: _toNum(json['amount']),
      transactionNo: json['transaction_no']?.toString(),
      createdAt: _parseTime(
        json['confirmed_at'] ?? json['posted_at'] ?? json['created_at'],
      ),
      status: status,
      direction: json['direction']?.toString().trim().isNotEmpty == true
          ? json['direction'].toString()
          : (isBillHistory ? 'debit' : ''),
      titleCode: titleCode.isNotEmpty ? titleCode : (statusCode ?? ''),
      descriptionCode:
          descriptionCode.isNotEmpty ? descriptionCode : (statusCode ?? ''),
      account: json['account']?.toString() ?? '',
      accountName: (json['account_name'] ?? json['customer_name'])
              ?.toString()
              .trim() ??
          '',
      serviceType: json['service_type']?.toString() ?? '',
      orderNo: json['order_no']?.toString() ?? '',
      remark: remark,
      productName: packageName,
      productLine: packageMap['product_line']?.toString().trim() ?? '',
      productSpeed: productSpeed,
      endTime: json['end_time']?.toString().trim() ?? '',
      totalData: totalData,
      monthCycle: packageMap['month_cycle']?.toString().trim() ?? '',
      monthCycleUnit: packageMap['month_cycle_unit']?.toString().trim() ?? '',
      productId: packageMap['product_id']?.toString().trim() ?? '',
      serialMasked: json['serial_masked']?.toString().trim() ?? '',
    );
  }

  static String? _messageCodeForStatus(String status) {
    return switch (status.toLowerCase()) {
      'completed' => MessageCodes.ftthPaid,
      'processing' || 'review' => MessageCodes.ftthProcessing,
      _ => null,
    };
  }

  static num? _toNum(Object? value) {
    if (value is num) return value;
    if (value is String) return num.tryParse(value);
    return null;
  }

  static DateTime _parseTime(Object? raw) {
    final text = raw?.toString().trim() ?? '';
    if (text.isEmpty) return DateTime.fromMillisecondsSinceEpoch(0);
    return DateTime.tryParse(text.replaceFirst(' ', 'T')) ??
        DateTime.fromMillisecondsSinceEpoch(0);
  }
}
