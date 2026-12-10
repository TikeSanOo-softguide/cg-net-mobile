/// Server-confirmed top-up transaction result (never includes PIN).
enum TopUpTxnStatus { success }

class TopUpResult {
  const TopUpResult({
    required this.status,
    required this.amountPoints,
    required this.serialMasked,
    required this.transactionId,
    required this.occurredAt,
    this.orderNo = '',
  });

  final TopUpTxnStatus status;
  final int amountPoints;
  final String serialMasked;
  final String transactionId;
  final String orderNo;
  final DateTime occurredAt;

  static String maskSerial(String serial) {
    final s = serial.trim();
    if (s.length < 8) return '****';
    return '${s.substring(0, 4)}****${s.substring(s.length - 4)}';
  }

  factory TopUpResult.success({
    required int amountPoints,
    required String serialRaw,
    required String transactionId,
    String orderNo = '',
    DateTime? occurredAt,
  }) {
    return TopUpResult(
      status: TopUpTxnStatus.success,
      amountPoints: amountPoints,
      serialMasked: maskSerial(serialRaw),
      transactionId: transactionId,
      orderNo: orderNo,
      occurredAt: occurredAt ?? DateTime.now(),
    );
  }
}
