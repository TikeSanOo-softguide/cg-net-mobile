import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/account_action/account_action_otp.dart';
import '../../../data/deactivate_account/deactivate_account_repository.dart';

class DeactivateAccountController extends StateNotifier<bool> {
  DeactivateAccountController(this._repository) : super(false);

  final DeactivateAccountRepository _repository;

  Future<AccountActionOtp> requestOtp({required String password}) async {
    state = true;
    try {
      return await _repository.requestOtp(password: password);
    } finally {
      state = false;
    }
  }

  Future<String?> deactivate({
    required String password,
    required String challengeId,
    required String code,
  }) async {
    state = true;
    try {
      return await _repository.deactivate(
        password: password,
        challengeId: challengeId,
        code: code,
      );
    } finally {
      state = false;
    }
  }
}

final deactivateAccountControllerProvider =
    StateNotifierProvider<DeactivateAccountController, bool>((ref) {
  return DeactivateAccountController(
    ref.watch(deactivateAccountRepositoryProvider),
  );
});
