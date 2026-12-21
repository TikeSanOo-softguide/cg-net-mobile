import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_endpoints/api_endpoints.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/dio_client/dio_client.dart';
import '../account_action/account_action_otp.dart';

class DeactivateAccountRepository {
  const DeactivateAccountRepository(this._dio);

  final Dio _dio;

  Future<AccountActionOtp> requestOtp({required String password}) async {
    try {
      final response = await _dio.post<dynamic>(
        ApiEndpoints.deactivateAccountOtp,
        data: {'password': password},
      );
      return _parseOtp(response.data);
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<String?> deactivate({
    required String password,
    required String challengeId,
    required String code,
  }) async {
    try {
      final response = await _dio.post<dynamic>(
        ApiEndpoints.deactivateAccount,
        data: {
          'password': password,
          'challenge_id': challengeId,
          'code': code,
        },
      );
      final data = response.data;
      if (data is! Map) return null;

      final message = data['message']?.toString().trim();
      return message == null || message.isEmpty ? null : message;
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  AccountActionOtp _parseOtp(Object? data) {
    if (data is! Map) {
      throw const ApiException(ApiFailure.unknown);
    }
    final challengeId = data['challenge_id']?.toString() ?? '';
    if (challengeId.isEmpty) {
      throw const ApiException(ApiFailure.unknown);
    }
    return AccountActionOtp(
      challengeId: challengeId,
      resendAfter: int.tryParse('${data['resend_after'] ?? 60}') ?? 60,
      debugOtp: data['debug_otp']?.toString(),
    );
  }
}

final deactivateAccountRepositoryProvider =
    Provider<DeactivateAccountRepository>((ref) {
  return DeactivateAccountRepository(ref.watch(dioProvider));
});
