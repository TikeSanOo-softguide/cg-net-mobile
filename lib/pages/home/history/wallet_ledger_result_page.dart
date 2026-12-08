import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/route_names/route_names.dart';
import 'wallet_ledger_result.dart';
import 'wallet_ledger_result_shell.dart';

class WalletLedgerResultPage extends StatelessWidget {
  const WalletLedgerResultPage({
    super.key,
    required this.result,
    this.showPrimary = true,
  });

  final WalletLedgerResult result;
  final bool showPrimary;

  void _leave(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.goNamed(RouteNames.history);
    }
  }

  @override
  Widget build(BuildContext context) {
    return WalletLedgerResultShell(
      result: result,
      onBack: () => _leave(context),
      primaryLabel: 'common.done'.tr(),
      onPrimary: () => _leave(context),
      showPrimary: showPrimary,
    );
  }
}
