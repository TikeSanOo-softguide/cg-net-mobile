enum WalletLedgerKind { refund, adjustment }

class WalletLedgerResult {
  const WalletLedgerResult({
    required this.kind,
    required this.amountPoints,
    required this.transactionId,
    this.orderNo = '',
    this.occurredAt,
    this.remark = '',
  });

  final WalletLedgerKind kind;
  final int amountPoints;
  final String transactionId;
  final String orderNo;
  final DateTime? occurredAt;
  final String remark;

  bool get isRefund => kind == WalletLedgerKind.refund;
}
