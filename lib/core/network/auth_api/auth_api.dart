import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api_endpoints/api_endpoints.dart';
import '../api_exception.dart';
import '../auth_interceptor/auth_interceptor.dart';
import '../dio_client/dio_client.dart';
import '../get_retry_interceptor.dart';
import '../message_codes.dart';

class OtpChallengeResult {
  const OtpChallengeResult({
    this.challengeId,
    this.debugOtp,
    this.resendAfter = 60,
    this.isReviewer,
    this.nextStep,
    this.verificationToken,
  });

  final String? challengeId;
  final String? debugOtp;

  /// Seconds until the next OTP request is allowed.
  final int resendAfter;

  final bool? isReviewer;
  final String? nextStep;
  final String? verificationToken;

  bool get isReviewerPasswordStep =>
      isReviewer == true &&
      nextStep == 'password' &&
      verificationToken != null &&
      verificationToken!.trim().isNotEmpty;

  factory OtpChallengeResult.fromJson(Map<String, dynamic> data) {
    final reviewerValue = data['is_reviewer'];
    final isReviewer = reviewerValue is bool ? reviewerValue : null;
    final nextStep = data['next_step']?.toString().trim().toLowerCase();
    final rawVerificationToken = data['verification_token'];
    final verificationToken =
        rawVerificationToken is String && rawVerificationToken.trim().isNotEmpty
            ? rawVerificationToken
            : null;
    final rawChallengeId = data['challenge_id'];
    final challengeId =
        rawChallengeId is String && rawChallengeId.trim().isNotEmpty
            ? rawChallengeId
            : null;

    if (challengeId == null &&
        !(isReviewer == true &&
            nextStep == 'password' &&
            verificationToken != null)) {
      throw const ApiException(ApiFailure.unknown);
    }

    final debugOtp = data['debug_otp']?.toString();
    return OtpChallengeResult(
      challengeId: challengeId,
      debugOtp: debugOtp == null || debugOtp.isEmpty ? null : debugOtp,
      resendAfter: AuthApi._readPositiveInt(data['resend_after']) ?? 60,
      isReviewer: isReviewer,
      nextStep: nextStep,
      verificationToken: verificationToken,
    );
  }
}

class AccountSessionCheckResult {
  const AccountSessionCheckResult({
    required this.showAlert,
    this.deviceName,
    this.code,
    this.level,
  });

  final bool showAlert;
  final String? deviceName;
  final String? code;
  final String? level;

  factory AccountSessionCheckResult.fromJson(Map<String, dynamic> data) {
    final showAlert = data['show_alert'];
    if (showAlert is! bool) {
      throw const ApiException(ApiFailure.unknown);
    }
    final deviceName = data['device_name']?.toString().trim();
    final code = data['code']?.toString().trim().toUpperCase();
    final level = data['level']?.toString().trim().toLowerCase();
    return AccountSessionCheckResult(
      showAlert: showAlert,
      deviceName: deviceName == null || deviceName.isEmpty ? null : deviceName,
      code: code == null || code.isEmpty ? null : code,
      level: level == null || level.isEmpty ? null : level,
    );
  }
}

/// POST /auth/otp/verify — `next_step` drives the post-OTP flow.
class OtpVerifyResult {
  const OtpVerifyResult({
    required this.nextStep,
    this.verificationToken,
    this.accessToken,
    this.code,
  });

  final String nextStep;
  final String? verificationToken;
  final String? accessToken;
  final String? code;

  bool get isRegister => nextStep == 'register';
  bool get isPassword => nextStep == 'password';
  bool get isAuthenticated => nextStep == 'authenticated';

  factory OtpVerifyResult.fromJson(Map<String, dynamic> data) {
    final nextStep = data['next_step']?.toString().trim().toLowerCase() ?? '';
    if (nextStep.isEmpty) {
      throw const ApiException(ApiFailure.unknown);
    }
    final verificationToken = data['verification_token']?.toString();
    final accessToken = data['token']?.toString();
    final code = data['code']?.toString().trim();
    return OtpVerifyResult(
      nextStep: nextStep,
      verificationToken: verificationToken == null || verificationToken.isEmpty
          ? null
          : verificationToken,
      accessToken:
          accessToken == null || accessToken.isEmpty ? null : accessToken,
      code: code == null || code.isEmpty ? null : code,
    );
  }
}

class RegistrationResult {
  const RegistrationResult({required this.token, this.code});

  final String token;
  final String? code;
}

class AuthApi {
  AuthApi(this._dio, this._languageCode);

  final Dio _dio;
  final String Function() _languageCode;

  Future<AccountSessionCheckResult> checkPhoneSession(
    String phone, {
    required String deviceId,
  }) async {
    try {
      final response = await _dio.post(
        ApiEndpoints.checkSession,
        data: {'phone': phone, 'device_id': deviceId},
      );
      final raw = response.data;
      if (raw is! Map) {
        throw const ApiException(ApiFailure.unknown);
      }
      final data =
          raw is Map<String, dynamic> ? raw : Map<String, dynamic>.from(raw);
      return AccountSessionCheckResult.fromJson(data);
    } on DioException catch (error) {
      final sessionConflict = _sessionConflictFrom(error);
      if (sessionConflict != null) return sessionConflict;
      throw _otpRequestException(error);
    }
  }

  static AccountSessionCheckResult? _sessionConflictFrom(
    DioException error,
  ) {
    if (error.response?.statusCode != 403) return null;
    final raw = error.response?.data;
    if (raw is! Map) return null;

    final nested = raw['data'];
    final nestedData = nested is Map ? nested : null;
    final codes =
        [raw['code'], nestedData?['code']].map((code) => code?.toString());
    if (!codes.any(MessageCodes.isAlreadySignedIn)) {
      return null;
    }

    final rawDeviceName = nestedData?['device_name'] ?? raw['device_name'];
    final deviceName = rawDeviceName?.toString().trim();
    return AccountSessionCheckResult(
      showAlert: true,
      deviceName: deviceName == null || deviceName.isEmpty ? null : deviceName,
      code: MessageCodes.authAlreadySignedIn,
      level: 'warning',
    );
  }

  Future<OtpChallengeResult> requestOtp(String phone) async {
    try {
      final response = await _dio.post(
        ApiEndpoints.requestOtp,
        data: {'phone': phone},
      );
      final raw = response.data;
      if (raw is! Map) {
        throw const ApiException(ApiFailure.unknown);
      }
      final data =
          raw is Map<String, dynamic> ? raw : Map<String, dynamic>.from(raw);
      return OtpChallengeResult.fromJson(data);
    } on DioException catch (error) {
      throw _otpRequestException(error);
    }
  }

  static int? _readPositiveInt(Object? value) {
    if (value is int && value > 0) return value;
    if (value is num && value > 0) return value.toInt();
    if (value is String) {
      final parsed = int.tryParse(value);
      if (parsed != null && parsed > 0) return parsed;
    }
    return null;
  }

  static ApiException _otpRequestException(DioException error) {
    final mapped = ApiException.fromDio(error);
    if (mapped.failure != ApiFailure.tooManyRequests) {
      return mapped;
    }
    final data = error.response?.data;
    final retryAfter = _readPositiveInt(
          data is Map ? data['retry_after'] : null,
        ) ??
        _readPositiveInt(error.response?.headers.value('retry-after'));
    return ApiException(
      ApiFailure.tooManyRequests,
      detail: retryAfter?.toString() ?? mapped.detail,
      statusCode: mapped.statusCode,
      responseData: mapped.responseData,
      code: mapped.code,
      level: mapped.level,
    );
  }

  Future<OtpVerifyResult> verifyOtp({
    required String challengeId,
    required String code,
  }) async {
    final response = await _send(
      () => _dio.post(
        ApiEndpoints.verifyOtp,
        data: {'challenge_id': challengeId, 'code': code},
      ),
    );
    final raw = response.data;
    if (raw is! Map) {
      throw const ApiException(ApiFailure.unknown);
    }
    final data =
        raw is Map<String, dynamic> ? raw : Map<String, dynamic>.from(raw);
    return OtpVerifyResult.fromJson(data);
  }

  Future<String> loginWithPassword({
    required String verificationToken,
    required String password,
    required String deviceId,
  }) async {
    final response = await _send(
      () => _dio.post(
        ApiEndpoints.login,
        data: {
          'verification_token': verificationToken,
          'password': password,
          'device_id': deviceId,
          'lang': _languageCode(),
          'platform':
              defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android',
        },
      ),
    );
    final raw = response.data;
    final token = raw is Map ? raw['token']?.toString() : null;
    if (token == null || token.isEmpty) {
      throw const ApiException(ApiFailure.unknown);
    }
    return token;
  }

  Future<RegistrationResult> completeRegistration({
    required String verificationToken,
    required String name,
    required String password,
    required String deviceId,
  }) async {
    final response = await _send(
      () => _dio.post(
        ApiEndpoints.completeRegistration,
        data: {
          'verification_token': verificationToken,
          'name': name,
          'password': password,
          'device_id': deviceId,
          'password_confirmation': password,
          'lang': _languageCode(),
          'platform':
              defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android',
        },
      ),
    );
    final raw = response.data;
    if (raw is! Map) {
      throw const ApiException(ApiFailure.unknown);
    }
    final token = raw['token']?.toString();
    if (token == null || token.isEmpty) {
      throw const ApiException(ApiFailure.unknown);
    }
    final code = raw['code']?.toString().trim();
    return RegistrationResult(
      token: token,
      code: code == null || code.isEmpty ? null : code,
    );
  }

  Future<void> updateLanguage({required String lang}) async {
    await _send(
      () => _dio.patch(
        ApiEndpoints.language,
        data: {'lang': lang},
      ),
    );
  }

  Future<void> syncCurrentLanguage() => updateLanguage(lang: _languageCode());

  Future<void> logout() async {
    await _send(
      () => _dio.post(
        ApiEndpoints.logout,
      ),
    );
  }

  /// Throws [ApiException]; `unauthorized` means the stored token is no
  /// longer valid (the interceptor has already cleared it).
  Future<void> checkSession() async {
    await _send(
      () => _dio.get(
        ApiEndpoints.profile,
        options: Options(
          receiveTimeout: const Duration(seconds: 5),
          extra: {
            GetRetryInterceptor.skipKey: true,
            // This request validates the stored token during cold start,
            // before SessionClock is marked authenticated.
            AuthInterceptor.publicKey: true,
          },
        ),
      ),
    );
  }

  Future<Response<dynamic>> _send(
    Future<Response<dynamic>> Function() request,
  ) async {
    try {
      return await request();
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }
}

final authApiProvider = Provider<AuthApi>((ref) {
  return AuthApi(
    ref.watch(dioProvider),
    ref.watch(languageCodeProvider),
  );
});
