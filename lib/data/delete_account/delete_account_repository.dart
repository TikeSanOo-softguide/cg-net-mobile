import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_endpoints/api_endpoints.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/dio_client/dio_client.dart';
import '../account_action/account_action_otp.dart';

class DeleteAccountRepository {
  const DeleteAccountRepository(this._dio);

  final Dio _dio;

  Future<AccountActionOtp> requestOtp({required String password}) async {
    try {
      final response = await _dio.post<dynamic>(
        ApiEndpoints.deleteAccountOtp,
        data: {'password': password},
      );
      final data = response.data;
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
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<String?> deleteAccount({
    required String password,
    required String challengeId,
    required String code,
  }) async {
    try {
      final response = await _dio.post<dynamic>(
        ApiEndpoints.deleteAccount,
        data: {
          'password': password,
          'challenge_id': challengeId,
          'code': code,
          'confirm': true,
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
}

final deleteAccountRepositoryProvider = Provider<DeleteAccountRepository>((ref) {
  return DeleteAccountRepository(ref.watch(dioProvider));
});
