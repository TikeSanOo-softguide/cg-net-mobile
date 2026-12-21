/// Auth + transport message codes. Keep in sync with backend `App\Enums\MessageCode`.
///
/// Backend sends `code` (this string). Mobile shows `locKey(code).tr()`.
/// MSG-AUTH-002 is success, not an error. MSG-AUTH-003 is unused (no username).
/// MSG-USER-001 is unused on login so the API does not leak account existence.
class MessageCodes {
  MessageCodes._();

  static const authIncorrectPassword = 'MSG-AUTH-001';
  static const authAccountLocked = 'MSG-AUTH-004';
  static const authOtpFailed = 'MSG-AUTH-005';
  static const authPhoneUnsupported = 'MSG-AUTH-006';
  static const authPhoneRequired = 'MSG-AUTH-007';
  static const authOtpResendCooldown = 'MSG-AUTH-008';
  static const authOtpTooManyRequests = 'MSG-AUTH-009';
  static const authVerificationTokenInvalid = 'MSG-AUTH-010';
  static const authLoginTooManyAttempts = 'MSG-AUTH-011';
  static const authAlreadySignedIn = 'MSG-AUTH-012';
  static const authRegistrationInUse = 'MSG-AUTH-013';
  static const authAccountRestricted = 'MSG-AUTH-014';
  static const authOtpVerifyInProgress = 'MSG-AUTH-015';
  static const authRegistrationInProgress = 'MSG-AUTH-016';
  static const authSessionExpired = 'MSG-AUTH-017';
  static const authTooManyRequests = 'MSG-AUTH-018';
  static const authLoggedOut = 'MSG-AUTH-019';
  static const authRegistered = 'MSG-AUTH-020';
  static const authOtpVerified = 'MSG-AUTH-021';

  static const apiNetworkFailed = 'MSG-API-001';
  static const apiTimeout = 'MSG-API-002';
  static const apiCancelled = 'MSG-API-003';

  static const sysUnexpected = 'MSG-SYS-001';

  static const bbConnectionFailed = 'MSG-BB-001';
  static const bbNotMatch = 'MSG-BB-002';
  static const bbAlreadyConnected = 'MSG-BB-003';
  static const bbDifferentAccount = 'MSG-BB-004';
  static const bbInUse = 'MSG-BB-005';
  static const bbConnected = 'MSG-BB-006';
  static const bbDisconnected = 'MSG-BB-007';
  static const bbFound = 'MSG-BB-008';
  static const bbUpstreamFailed = 'MSG-BB-009';
  static const bbAlreadyBound = 'MSG-BB-010';

  static const topupValid = 'MSG-TOPUP-001';
  static const topupAlreadyUsed = 'MSG-TOPUP-002';
  static const topupInvalid = 'MSG-TOPUP-003';
  static const topupAccountNotFound = 'MSG-TOPUP-004';
  static const topupAccountUnavailable = 'MSG-TOPUP-005';
  static const topupWalletNotFound = 'MSG-TOPUP-006';
  static const topupWalletInactive = 'MSG-TOPUP-007';
  static const topupCardInvalid = 'MSG-TOPUP-008';
  static const topupActionIncomplete = 'MSG-TOPUP-009';
  static const topupSuccess = 'MSG-TOPUP-010';
  static const topupRequestIncomplete = 'MSG-TOPUP-011';
  static const topupTooManyUser = 'MSG-TOPUP-012';
  static const topupTooManyIp = 'MSG-TOPUP-013';
  static const topupAlreadyProcessed = 'MSG-TOPUP-014';
  static const topupSerialThrottled = 'MSG-TOPUP-015';

  static const pkgWalletNotFound = 'MSG-PKG-001';
  static const pkgWalletInactive = 'MSG-PKG-002';
  static const pkgCatalogUnavailable = 'MSG-PKG-003';
  static const pkgCompletionPending = 'MSG-PKG-004';
  static const pkgPurchased = 'MSG-PKG-005';
  static const pkgAlreadyProcessed = 'MSG-PKG-006';
  static const pkgActivationRefunded = 'MSG-PKG-007';
  static const pkgProcessing = 'MSG-PKG-008';
  static const pkgReconciliationPending = 'MSG-PKG-009';
  static const pkgInsufficientBalance = 'MSG-PKG-010';
  static const pkgKeyUsed = 'MSG-PKG-011';
  static const pkgKeyMismatch = 'MSG-PKG-012';
  static const pkgCannotReplay = 'MSG-PKG-013';
  static const pkgManualReview = 'MSG-PKG-014';

  static const pwdChanged = 'MSG-PWD-001';
  static const pwdChangeExpired = 'MSG-PWD-002';

  static const devRegistered = 'MSG-DEV-001';
  static const devRemoved = 'MSG-DEV-002';

  static const userPasswordIncorrect = 'MSG-USER-002';
  static const userDeactivated = 'MSG-USER-003';
  static const userSuspended = 'MSG-USER-004';
  static const userDeleted = 'MSG-USER-005';
  static const userDeletionRequested = 'MSG-USER-006';

  static const ftthInsufficientBalance = 'MSG-FTTH-003';
  static const ftthAccountMissing = 'MSG-FTTH-004';
  static const ftthBillingFailed = 'MSG-FTTH-005';
  static const ftthPaid = 'MSG-FTTH-008';
  static const ftthRefunded = 'MSG-FTTH-009';
  static const ftthProcessing = 'MSG-FTTH-010';
  static const ftthManualReview = 'MSG-FTTH-015';
  static const ftthProductUnavailable = 'MSG-FTTH-016';

  static const wltRefunded = 'MSG-WLT-001';
  static const wltAdjusted = 'MSG-WLT-002';

  static const reqCancelled = 'MSG-REQ-001';
  static const reqSubmitted = 'MSG-REQ-002';
  static const reqUpdated = 'MSG-REQ-003';

  static const Set<String> known = {
    authIncorrectPassword,
    authAccountLocked,
    authOtpFailed,
    authPhoneUnsupported,
    authPhoneRequired,
    authOtpResendCooldown,
    authOtpTooManyRequests,
    authVerificationTokenInvalid,
    authLoginTooManyAttempts,
    authAlreadySignedIn,
    authRegistrationInUse,
    authAccountRestricted,
    authOtpVerifyInProgress,
    authRegistrationInProgress,
    authSessionExpired,
    authTooManyRequests,
    authLoggedOut,
    authRegistered,
    authOtpVerified,
    apiNetworkFailed,
    apiTimeout,
    apiCancelled,
    sysUnexpected,
    bbConnectionFailed,
    bbNotMatch,
    bbAlreadyConnected,
    bbDifferentAccount,
    bbInUse,
    bbConnected,
    bbDisconnected,
    bbFound,
    bbUpstreamFailed,
    bbAlreadyBound,
    topupValid,
    topupAlreadyUsed,
    topupInvalid,
    topupAccountNotFound,
    topupAccountUnavailable,
    topupWalletNotFound,
    topupWalletInactive,
    topupCardInvalid,
    topupActionIncomplete,
    topupSuccess,
    topupRequestIncomplete,
    topupTooManyUser,
    topupTooManyIp,
    topupAlreadyProcessed,
    topupSerialThrottled,
    pkgWalletNotFound,
    pkgWalletInactive,
    pkgCatalogUnavailable,
    pkgCompletionPending,
    pkgPurchased,
    pkgAlreadyProcessed,
    pkgActivationRefunded,
    pkgProcessing,
    pkgReconciliationPending,
    pkgInsufficientBalance,
    pkgKeyUsed,
    pkgKeyMismatch,
    pkgCannotReplay,
    pkgManualReview,
    pwdChanged,
    pwdChangeExpired,
    devRegistered,
    devRemoved,
    userPasswordIncorrect,
    userDeactivated,
    userSuspended,
    userDeleted,
    userDeletionRequested,
    ftthInsufficientBalance,
    ftthAccountMissing,
    ftthBillingFailed,
    ftthPaid,
    ftthRefunded,
    ftthProcessing,
    ftthManualReview,
    ftthProductUnavailable,
    wltRefunded,
    wltAdjusted,
    reqCancelled,
    reqSubmitted,
    reqUpdated,
  };

  /// `MSG-AUTH-001` → `msg.auth_001`
  static String locKey(String code) {
    final trimmed = code.trim().toUpperCase();
    if (trimmed.startsWith('MSG-')) {
      return 'msg.${trimmed.substring(4).toLowerCase().replaceAll('-', '_')}';
    }
    return 'msg.sys_001';
  }

  /// Title/body pair: `MSG-FTTH-008` → `msg.ftth_008_body`
  static String locKeyBody(String code) => '${locKey(code)}_body';

  /// Shared `MSG-REQ-*` codes mapped to a screen-specific loc key.
  static String featureReqKey({
    required String feature,
    String? code,
    required String fallbackKey,
  }) {
    switch (code?.trim().toUpperCase()) {
      case reqCancelled:
        return '$feature.req_cancelled';
      case reqSubmitted:
        return '$feature.req_submitted';
      case reqUpdated:
        return '$feature.req_updated';
      default:
        if (isKnown(code)) return locKey(code!);
        return fallbackKey;
    }
  }

  static bool isKnown(String? code) {
    if (code == null || code.trim().isEmpty) return false;
    return known.contains(code.trim().toUpperCase());
  }

  static bool isAlreadySignedIn(String? code) {
    final normalized = code?.trim().toUpperCase();
    return normalized == authAlreadySignedIn;
  }
}
