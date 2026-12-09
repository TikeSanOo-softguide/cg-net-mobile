import '../../../core/network/message_codes.dart';

/// Package purchase transaction result (never includes password).
enum PackageBuyTxnStatus { success, failure, processing, review }

class PackageBuyResult {
  const PackageBuyResult({
    required this.status,
    required this.packageId,
    required this.packageTitle,
    required this.pricePoints,
    required this.autoRenew,
    required this.transactionId,
    required this.occurredAt,
    this.orderNo = '',
    this.speedMbps,
    this.duration,
    this.totalData,
    this.errorTitleKey,
    this.errorBodyKey,
    this.errorTitle,
    this.errorBody,
  });

  final PackageBuyTxnStatus status;
  final String packageId;
  final String packageTitle;
  final int pricePoints;
  final bool autoRenew;
  final String transactionId;
  final String orderNo;
  final DateTime occurredAt;
  final String? speedMbps;
  final String? duration;
  final String? totalData;
  final String? errorTitleKey;
  final String? errorBodyKey;
  final String? errorTitle;
  final String? errorBody;

  factory PackageBuyResult.success({
    required String packageId,
    required String packageTitle,
    required int pricePoints,
    required bool autoRenew,
    required String transactionId,
    String orderNo = '',
    String? speedMbps,
    String? duration,
    String? totalData,
    DateTime? occurredAt,
  }) {
    return PackageBuyResult(
      status: PackageBuyTxnStatus.success,
      packageId: packageId,
      packageTitle: packageTitle,
      pricePoints: pricePoints,
      autoRenew: autoRenew,
      transactionId: transactionId,
      orderNo: orderNo,
      speedMbps: speedMbps,
      duration: duration,
      totalData: totalData,
      occurredAt: occurredAt ?? DateTime.now(),
    );
  }

  factory PackageBuyResult.failure({
    required String packageId,
    required String packageTitle,
    required int pricePoints,
    required bool autoRenew,
    required String transactionId,
    String orderNo = '',
    String? speedMbps,
    String? duration,
    String? totalData,
    DateTime? occurredAt,
    String? errorTitleKey,
    String? errorBodyKey,
    String? errorTitle,
    String? errorBody,
  }) {
    return PackageBuyResult(
      status: PackageBuyTxnStatus.failure,
      packageId: packageId,
      packageTitle: packageTitle,
      pricePoints: pricePoints,
      autoRenew: autoRenew,
      transactionId: transactionId,
      orderNo: orderNo,
      speedMbps: speedMbps,
      duration: duration,
      totalData: totalData,
      occurredAt: occurredAt ?? DateTime.now(),
      errorTitleKey: errorTitleKey,
      errorBodyKey: errorBodyKey,
      errorTitle: errorTitle,
      errorBody: errorBody,
    );
  }

  /// Browse an activity list package row on the purchase detail page.
  factory PackageBuyResult.fromActivity({
    required String packageId,
    required String packageTitle,
    required int pricePoints,
    required String transactionId,
    required DateTime occurredAt,
    required bool success,
    String speedMbps = '20',
    String? totalData,
    bool autoRenew = true,
  }) {
    if (success) {
      return PackageBuyResult.success(
        packageId: packageId,
        packageTitle: packageTitle,
        pricePoints: pricePoints,
        autoRenew: autoRenew,
        transactionId: transactionId,
        speedMbps: speedMbps,
        totalData: totalData,
        occurredAt: occurredAt,
      );
    }
    return PackageBuyResult.failure(
      packageId: packageId,
      packageTitle: packageTitle,
      pricePoints: pricePoints,
      autoRenew: autoRenew,
      transactionId: transactionId,
      speedMbps: speedMbps,
      totalData: totalData,
      occurredAt: occurredAt,
      errorTitleKey: MessageCodes.locKey(MessageCodes.pkgActivationRefunded),
      errorBodyKey: MessageCodes.locKeyBody(MessageCodes.pkgActivationRefunded),
    );
  }

  factory PackageBuyResult.processing({
    required String packageId,
    required String packageTitle,
    required int pricePoints,
    required bool autoRenew,
    required String transactionId,
    String orderNo = '',
    String? speedMbps,
    String? duration,
    String? totalData,
    DateTime? occurredAt,
  }) {
    return PackageBuyResult(
      status: PackageBuyTxnStatus.processing,
      packageId: packageId,
      packageTitle: packageTitle,
      pricePoints: pricePoints,
      autoRenew: autoRenew,
      transactionId: transactionId,
      orderNo: orderNo,
      speedMbps: speedMbps,
      duration: duration,
      totalData: totalData,
      occurredAt: occurredAt ?? DateTime.now(),
    );
  }

  factory PackageBuyResult.review({
    required String packageId,
    required String packageTitle,
    required int pricePoints,
    required bool autoRenew,
    required String transactionId,
    String orderNo = '',
    String? speedMbps,
    String? duration,
    String? totalData,
    DateTime? occurredAt,
  }) {
    return PackageBuyResult(
      status: PackageBuyTxnStatus.review,
      packageId: packageId,
      packageTitle: packageTitle,
      pricePoints: pricePoints,
      autoRenew: autoRenew,
      transactionId: transactionId,
      orderNo: orderNo,
      speedMbps: speedMbps,
      duration: duration,
      totalData: totalData,
      occurredAt: occurredAt ?? DateTime.now(),
    );
  }

  static bool isReviewStatus(String status) =>
      status.trim().toLowerCase() == 'review';

  static bool isProcessingStatus(String status) {
    final value = status.trim().toLowerCase();
    return value.contains('process');
  }
}
