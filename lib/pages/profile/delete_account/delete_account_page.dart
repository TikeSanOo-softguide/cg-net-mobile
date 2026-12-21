import 'package:flutter/material.dart';

import '../../../data/account_action/account_action_otp.dart';
import '../account_action/account_action_form.dart';

class DeleteAccountPage extends StatelessWidget {
  const DeleteAccountPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const AccountActionFormPage(
      kind: AccountActionKind.delete,
      titleKey: 'profile.delete_account_title',
      messageKey: 'profile.delete_account_message',
      buttonKey: 'profile.delete_account_confirm',
    );
  }
}
