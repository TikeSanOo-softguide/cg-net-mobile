import 'package:flutter/material.dart';

import '../../../data/account_action/account_action_otp.dart';
import '../account_action/account_action_form.dart';

class DeactivateAccountPage extends StatelessWidget {
  const DeactivateAccountPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const AccountActionFormPage(
      kind: AccountActionKind.deactivate,
      titleKey: 'profile.deactivate_account_title',
      messageKey: 'profile.deactivate_account_message',
      buttonKey: 'profile.deactivate_account_confirm',
    );
  }
}
