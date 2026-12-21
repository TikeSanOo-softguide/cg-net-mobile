import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/account_action/account_action_otp.dart';
import '../../../data/delete_account/delete_account_repository.dart';

class DeleteAccountController extends StateNotifier<bool> {
  DeleteAccountController(this._repository) : super(false);

  final DeleteAccountRepository _repository;

  Future<AccountActionOtp> requestOtp({required String password}) async {
    state = true;
    try {
      return await _repository.requestOtp(password: password);
    } finally {
      state = false;
    }
  }

  Future<String?> deleteAccount({
    required String password,
    required String challengeId,
    required String code,
  }) async {
    state = true;
    try {
      return await _repository.deleteAccount(
        password: password,
        challengeId: challengeId,
        code: code,
      );
    } finally {
      state = false;
    }
  }
}

final deleteAccountControllerProvider =
    StateNotifierProvider<DeleteAccountController, bool>((ref) {
  return DeleteAccountController(
    ref.watch(deleteAccountRepositoryProvider),
  );
});
