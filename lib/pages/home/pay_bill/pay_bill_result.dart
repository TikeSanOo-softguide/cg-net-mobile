import '../../../core/router/route_names/route_names.dart';

enum PayBillTxnStatus { success, failure, processing, review }

class PayBillResult {
  PayBillResult({
    required this.status,
    required this.amountPoints,
    required this.account,
    required this.serviceType,
    required this.productLabel,
    required this.speed,
    required this.transactionId,
    this.orderNo = '',
    this.occurredAt,
    String? remark,
    this.accountName = '',
    this.packageType = '',
    this.monthCycle = 0,
    this.monthCycleUnit = '',
    this.endTime = '',
  }) : remark = remark ?? '';

  final PayBillTxnStatus status;
  final int amountPoints;
  final String account;
  final String serviceType;
  final String productLabel;
  final String speed;
  final String transactionId;
  final String orderNo;
  final DateTime? occurredAt;
  final String remark;
  final String accountName;
  final String packageType;
  final int monthCycle;
  final String monthCycleUnit;
  final String endTime;

  factory PayBillResult.fromPayment({
    required String status,
    required int amountPoints,
    required String account,
    required String serviceType,
    required String productLabel,
    required String speed,
    required String transactionId,
    String orderNo = '',
    DateTime? occurredAt,
    String remark = '',
    String accountName = '',
    String packageType = '',
    int monthCycle = 0,
    String monthCycleUnit = '',
    String endTime = '',
  }) {
    if (isReviewStatus(status)) {
      return PayBillResult.review(
        amountPoints: amountPoints,
        account: account,
        serviceType: serviceType,
        productLabel: productLabel,
        speed: speed,
        transactionId: transactionId,
        orderNo: orderNo,
        occurredAt: occurredAt,
        remark: remark,
        accountName: accountName,
        packageType: packageType,
        monthCycle: monthCycle,
        monthCycleUnit: monthCycleUnit,
        endTime: endTime,
      );
    }
    if (isProcessingStatus(status)) {
      return PayBillResult.processing(
        amountPoints: amountPoints,
        account: account,
        serviceType: serviceType,
        productLabel: productLabel,
        speed: speed,
        transactionId: transactionId,
        orderNo: orderNo,
        occurredAt: occurredAt,
        remark: remark,
        accountName: accountName,
        packageType: packageType,
        monthCycle: monthCycle,
        monthCycleUnit: monthCycleUnit,
        endTime: endTime,
      );
    }
    if (isFailedStatus(status)) {
      return PayBillResult.failure(
        amountPoints: amountPoints,
        account: account,
        serviceType: serviceType,
        productLabel: productLabel,
        speed: speed,
        transactionId: transactionId,
        orderNo: orderNo,
        occurredAt: occurredAt,
        remark: remark,
        accountName: accountName,
        packageType: packageType,
        monthCycle: monthCycle,
        monthCycleUnit: monthCycleUnit,
        endTime: endTime,
      );
    }
    return PayBillResult.success(
      amountPoints: amountPoints,
      account: account,
      serviceType: serviceType,
      productLabel: productLabel,
      speed: speed,
      transactionId: transactionId,
      orderNo: orderNo,
      occurredAt: occurredAt,
      remark: remark,
      accountName: accountName,
      packageType: packageType,
      monthCycle: monthCycle,
      monthCycleUnit: monthCycleUnit,
      endTime: endTime,
    );
  }

  factory PayBillResult.success({
    required int amountPoints,
    required String account,
    required String serviceType,
    required String productLabel,
    required String speed,
    required String transactionId,
    String orderNo = '',
    DateTime? occurredAt,
    String remark = '',
    String accountName = '',
    String packageType = '',
    int monthCycle = 0,
    String monthCycleUnit = '',
    String endTime = '',
  }) {
    return PayBillResult(
      status: PayBillTxnStatus.success,
      amountPoints: amountPoints,
      account: account,
      serviceType: serviceType,
      productLabel: productLabel,
      speed: speed,
      transactionId: transactionId,
      orderNo: orderNo,
      occurredAt: occurredAt,
      remark: remark,
      accountName: accountName,
      packageType: packageType,
      monthCycle: monthCycle,
      monthCycleUnit: monthCycleUnit,
      endTime: endTime,
    );
  }

  factory PayBillResult.processing({
    required int amountPoints,
    required String account,
    required String serviceType,
    required String productLabel,
    required String speed,
    required String transactionId,
    String orderNo = '',
    DateTime? occurredAt,
    String remark = '',
    String accountName = '',
    String packageType = '',
    int monthCycle = 0,
    String monthCycleUnit = '',
    String endTime = '',
  }) {
    return PayBillResult(
      status: PayBillTxnStatus.processing,
      amountPoints: amountPoints,
      account: account,
      serviceType: serviceType,
      productLabel: productLabel,
      speed: speed,
      transactionId: transactionId,
      orderNo: orderNo,
      occurredAt: occurredAt,
      remark: remark,
      accountName: accountName,
      packageType: packageType,
      monthCycle: monthCycle,
      monthCycleUnit: monthCycleUnit,
      endTime: endTime,
    );
  }

  factory PayBillResult.failure({
    required int amountPoints,
    required String account,
    required String serviceType,
    required String productLabel,
    required String speed,
    required String transactionId,
    String orderNo = '',
    DateTime? occurredAt,
    String remark = '',
    String accountName = '',
    String packageType = '',
    int monthCycle = 0,
    String monthCycleUnit = '',
    String endTime = '',
  }) {
    return PayBillResult(
      status: PayBillTxnStatus.failure,
      amountPoints: amountPoints,
      account: account,
      serviceType: serviceType,
      productLabel: productLabel,
      speed: speed,
      transactionId: transactionId,
      orderNo: orderNo,
      occurredAt: occurredAt,
      remark: remark,
      accountName: accountName,
      packageType: packageType,
      monthCycle: monthCycle,
      monthCycleUnit: monthCycleUnit,
      endTime: endTime,
    );
  }

  factory PayBillResult.review({
    required int amountPoints,
    required String account,
    required String serviceType,
    required String productLabel,
    required String speed,
    required String transactionId,
    String orderNo = '',
    DateTime? occurredAt,
    String remark = '',
    String accountName = '',
    String packageType = '',
    int monthCycle = 0,
    String monthCycleUnit = '',
    String endTime = '',
  }) {
    return PayBillResult(
      status: PayBillTxnStatus.review,
      amountPoints: amountPoints,
      account: account,
      serviceType: serviceType,
      productLabel: productLabel,
      speed: speed,
      transactionId: transactionId,
      orderNo: orderNo,
      occurredAt: occurredAt,
      remark: remark,
      accountName: accountName,
      packageType: packageType,
      monthCycle: monthCycle,
      monthCycleUnit: monthCycleUnit,
      endTime: endTime,
    );
  }

  static bool isReviewStatus(String status) =>
      status.trim().toLowerCase() == 'review';

  static bool isProcessingStatus(String status) {
    final value = status.trim().toLowerCase();
    return value.contains('process');
  }

  static bool isFailedStatus(String status) {
    final value = status.trim().toLowerCase();
    return value == 'failed' || value.contains('fail');
  }

  static bool isOpenStatus(String status) {
    return isProcessingStatus(status) || isReviewStatus(status);
  }

  String get namedRoute => switch (status) {
        PayBillTxnStatus.failure => RouteNames.payBillFailure,
        PayBillTxnStatus.processing => RouteNames.payBillProcessing,
        PayBillTxnStatus.review => RouteNames.payBillReview,
        PayBillTxnStatus.success => RouteNames.payBillSuccess,
      };
}
