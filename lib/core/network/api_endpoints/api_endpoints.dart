import 'package:flutter/foundation.dart';

import '../app_environment.dart';

class ApiEndpoints {
  ApiEndpoints._();

  static const _env = String.fromEnvironment('APP_ENV', defaultValue: 'dev');
  static const _override =
      String.fromEnvironment('API_BASE_URL', defaultValue: '');

  /// Real-phone LAN default. Emulator should override with
  /// `--dart-define=API_BASE_URL=http://10.0.2.2:8080/api`.
  /// PC localhost / USB `adb reverse` can use
  /// `--dart-define=API_BASE_URL=http://127.0.0.1:8080/api`.
  static const _devBaseUrl = String.fromEnvironment(
    'DEV_API_BASE_URL',
    // defaultValue: 'https://cg-wallet-backend.chenguangnetwork.io/api',
    defaultValue: 'http://192.168.10.148:8080/api',
  );
  static const _healthOverride =
      String.fromEnvironment('API_HEALTHCHECK_PATH', defaultValue: '');

  /// API base URL resolution policy:
  /// 1) `API_BASE_URL` always wins when provided.
  /// 2) In `APP_ENV=dev`, fallback to `DEV_API_BASE_URL`.
  /// 3) For non-dev envs, fail fast until `API_BASE_URL` is supplied.
  ///
  /// Example:
  /// `flutter run --dart-define=API_BASE_URL=https://api.example.com/api`
  static String get baseUrl {
    return AppEnvironment.resolveBaseUrl(
      isRelease: kReleaseMode,
      apiBaseUrlOverride: _override,
      appEnv: _env,
      devBaseUrl: _devBaseUrl,
    );
  }

  static const String requestOtp = '/auth/otp/request';
  static const String verifyOtp = '/auth/otp/verify';
  static const String checkSession = '/auth/session/check';
  static const String completeRegistration = '/auth/register';
  static const String login = '/auth/login';
  static const String logout = '/auth/logout';
  static const String inbox = '/inbox';
  static const String notifications = '/notifications';
  static String notificationRead(String id) => '/notifications/$id/read';
  static const String deviceTokens = '/device-tokens';
  static const String availablePlans = '/web-app/packages';

  /// Typed catalogs with CMS names, `displayColor`, and sort order.
  static const String cgNetProducts = '/web-app/products/cg-net';
  static const String ftthProducts = '/web-app/products/ftth';
  static const String cgRouterProducts = '/web-app/products/cg';
  static const String banners = '/web-app/banners';
  static const String appVersion = '/app-version';
  static const String changePassword = '/change-password';
  static const String verifyChangePasswordOtp = '/change-password/verify-otp';
  static const String packagesBuy = '/packages/buy';
  static const String redeemCheckSerialNo = '/redeem/check-serial-no';
  static const String redeemTopUpAccount = '/redeem/top-up-account';
  static const String internetBillCheck = '/internet-bills/check';
  static const String internetBillPay = '/internet-bills/pay';
  static const String internetBillHistory = '/internet-bills/history';
  static String internetBillHistoryDetail(String id) =>
      '/internet-bills/history/$id';
  static const String broadbandCheckAccount =
      '/broadband-account/check-account';
  static const String broadbandBind = '/broadband-account/bind';
  static const String broadbandUnbind = '/broadband-account/unbind';
  static const String transactions = '/customer/transactions';
  static const String transactionsSummary = '/customer/transactions/summary';
  static String transactionDetail(String id) => '/customer/transactions/$id';
  static const String profile = '/customer/profile';
  static const String customerPackages = '/customer/packages';
  static String packageCredentials(int id) =>
      '/customer/packages/$id/credentials';
  static const String language = '/customer/language';
  static const String deactivateAccount = '/customer/deactivate';
  static const String promotions = '/web-app/promotions';
  static String promotion(String idOrSlug) => '$promotions/$idOrSlug';
  static const String showrooms = '/offices';
  static const String socialLinks = '/web-app/social-links';
  static const String updateProfile = '/customer/profile';
  static const String notificationPreferences =
      '/customer/notification-preferences';
  static const String changeWifiPassword = '/change-password-requests/create';
  static const String changeWifiPasswordRequests = '/change-password-requests';
  static String changeWifiPasswordRequest(String requestId) =>
      '$changeWifiPasswordRequests/$requestId';
  static String cancelChangeWifiPasswordRequest(String requestId) =>
      '${changeWifiPasswordRequest(requestId)}/cancel';
  static const String states = '/states';
  static String stateRegions(int stateId) => '/states/$stateId/regions';
  static String regionAreas(int regionId) => '/regions/$regionId/areas';
  static const String faq = '/general-settings/faq';
  static const String supportContact = '/general-settings/support-contact';
  static const String changePlanRequests = '/change-plan-requests';
  static const String createChangePlanRequest = '/change-plan-requests/create';
  static String changePlanRequest(String requestId) =>
      '$changePlanRequests/$requestId';
  static String cancelChangePlanRequest(String requestId) =>
      '${changePlanRequest(requestId)}/cancel';
  static const String relocationRequests = '/relocation-requests';
  static const String createRelocationRequest = '/relocation-requests/create';
  static String relocationRequest(String requestId) =>
      '$relocationRequests/$requestId';
  static String cancelRelocationRequest(String requestId) =>
      '${relocationRequest(requestId)}/cancel';
  static const String installationApplicationRequests =
      '/installation-application';
  static const String createInstallationApplicationRequest =
      '/installation-application/create';
  static const String installationProducts =
      '/installation-application/products';
  static const String installationReverseGeocode =
      '/installation-application/reverse-geocode';
  static const String installationGeocode = '/installation-application/geocode';
  static String installationApplicationRequest(String requestId) =>
      '$installationApplicationRequests/$requestId';
  static String cancelInstallationRequest(String requestId) =>
      '${installationApplicationRequest(requestId)}/cancel';
  static const String complaintCreate = '/failure-reports/create';
  static const String complaintTypes = '/failure-reports/types';
  static const String complaints = '/failure-reports';
  static String complaintDetail(String reportId) => '$complaints/$reportId';
  static String cancelComplaint(String reportId) =>
      '${complaintDetail(reportId)}/cancel';
  static const String chatStart = '/chat/start';
  static const String chatCurrent = '/chat/current';
  static const String chatSelectOption = '/chat/select-option';
  static const String chatNavigate = '/chat/navigate';
  static const String chatSendMessage = '/chat/messages';
  static String chatRead(String conversationId) =>
      '/chat/conversations/$conversationId/read';
  static const String chatClose = '/chat/close';
  static const _reverbHostOverride = String.fromEnvironment('REVERB_HOST');
  static const _reverbPortOverride = int.fromEnvironment(
    'REVERB_PORT',
    defaultValue: 0,
  );
  static const _reverbAppKeyOverride = String.fromEnvironment('REVERB_APP_KEY');
  static const _reverbSchemeOverride = String.fromEnvironment('REVERB_SCHEME');
  // Development fallback only. Release builds must pass REVERB_APP_KEY.
  static const _defaultReverbAppKey = 'cgnet-reverb-key';

  /// Resolves and validates every environment-backed network setting.
  ///
  /// Call once during startup so a misconfigured release build fails fast
  /// instead of failing later when an API call or realtime connection starts.
  static void validate() {
    final url = baseUrl;
    final scheme = reverbScheme;
    final host = reverbHost;
    final port = reverbPort;
    final key = reverbAppKey;
    if (url.isEmpty ||
        scheme.isEmpty ||
        host.isEmpty ||
        port <= 0 ||
        key.isEmpty) {
      throw StateError('Incomplete network configuration');
    }
  }

  static String get reverbHost => AppEnvironment.resolveReverbHost(
        isRelease: kReleaseMode,
        hostOverride: _reverbHostOverride,
        apiBaseUrl: baseUrl,
      );

  static int get reverbPort => AppEnvironment.resolveReverbPort(
        isRelease: kReleaseMode,
        portOverride: _reverbPortOverride,
        apiBaseUrl: baseUrl,
      );

  static String get reverbAppKey => AppEnvironment.resolveReverbAppKey(
        isRelease: kReleaseMode,
        keyOverride: _reverbAppKeyOverride,
        defaultAppKey: _defaultReverbAppKey,
      );

  static String get reverbScheme => AppEnvironment.resolveReverbScheme(
        isRelease: kReleaseMode,
        schemeOverride: _reverbSchemeOverride,
        apiBaseUrl: baseUrl,
      );

  static bool get reverbUsesTls => reverbScheme == 'https';

  /// Override with:
  /// --dart-define=API_HEALTHCHECK_PATH=/health
  static String get healthCheckPath =>
      _healthOverride.isNotEmpty ? _healthOverride : availablePlans;
}
