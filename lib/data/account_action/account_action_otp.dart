class AccountActionOtp {
  const AccountActionOtp({
    required this.challengeId,
    required this.resendAfter,
    this.debugOtp,
  });

  final String challengeId;
  final int resendAfter;
  final String? debugOtp;
}

enum AccountActionKind { deactivate, delete }

class AccountActionOtpSession {
  AccountActionOtpSession({
    required this.kind,
    required this.password,
    required this.phone,
    required this.otp,
  });

  final AccountActionKind kind;
  String? password;
  final String phone;
  AccountActionOtp otp;

  void clearPassword() {
    password = null;
  }
}
