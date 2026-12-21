import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../components/app_button/app_button.dart';
import '../../../components/app_card/app_card.dart';
import '../../../components/app_curved_scaffold/app_curved_scaffold.dart';
import '../../../components/app_dialog/app_dialog.dart';
import '../../../core/auth/otp_sms_consent.dart';
import '../../../core/router/route_names/route_names.dart';
import '../../../core/theme/app_colors/app_colors.dart';
import '../../../core/theme/app_style/app_style.dart';
import '../../../core/utils/api_field_error.dart';
import '../../../core/utils/loading_helper.dart';
import '../../../data/account_action/account_action_otp.dart';
import '../deactivate_account/deactivate_account_controller.dart';
import '../delete_account/delete_account_controller.dart';
import '../profile/profile_controller.dart';

class AccountActionFormPage extends ConsumerStatefulWidget {
  const AccountActionFormPage({
    super.key,
    required this.kind,
    required this.titleKey,
    required this.messageKey,
    required this.buttonKey,
  });

  final AccountActionKind kind;
  final String titleKey;
  final String messageKey;
  final String buttonKey;

  @override
  ConsumerState<AccountActionFormPage> createState() =>
      _AccountActionFormPageState();
}

class _AccountActionFormPageState extends ConsumerState<AccountActionFormPage> {
  bool _submitting = false;

  Future<AccountActionOtp> _requestOtp(String password) {
    if (widget.kind == AccountActionKind.deactivate) {
      return ref
          .read(deactivateAccountControllerProvider.notifier)
          .requestOtp(password: password);
    }
    return ref
        .read(deleteAccountControllerProvider.notifier)
        .requestOtp(password: password);
  }

  Future<void> _start() async {
    if (_submitting) return;

    String? password;
    while (mounted) {
      if (password == null) {
        final entered = await showAppPasswordModal(
          context,
          title: widget.titleKey.tr(),
          subtitle: widget.kind == AccountActionKind.deactivate
              ? 'profile.deactivate_account_password_confirm'.tr()
              : 'profile.delete_account_password_confirm'.tr(),
          body: 'profile.enter_password'.tr(),
          expanded: true,
        );
        if (!mounted || entered == null || entered.isEmpty) return;
        password = entered;
      }

      AccountActionOtp? otp;
      Object? requestError;
      setState(() => _submitting = true);
      try {
        await OtpSmsConsent.instance.arm();
        otp = await LoadingHelper.runWithLoading(
          () => _requestOtp(password!),
          dismissAnimation: false,
        );
      } catch (error) {
        await OtpSmsConsent.instance.stop();
        requestError = error;
      } finally {
        if (mounted) setState(() => _submitting = false);
      }

      if (!mounted) {
        await OtpSmsConsent.instance.stop();
        return;
      }

      if (otp != null) {
        final debugOtp = otp.debugOtp;
        if (kDebugMode && debugOtp != null && debugOtp.isNotEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('OTP $debugOtp')),
          );
        }

        final profile = ref.read(profileControllerProvider);
        await context.pushNamed(
          RouteNames.accountActionOtp,
          extra: AccountActionOtpSession(
            kind: widget.kind,
            password: password,
            phone: profile.displayPhone.isNotEmpty
                ? profile.displayPhone
                : profile.phone,
            otp: otp,
          ),
        );
        return;
      }

      final error = requestError;
      if (error == null) return;
      if (isPayPasswordError(error)) {
        password = null;
        final retry = await showAppRetryFailureModal(
          context,
          title: 'common.incorrect_password'.tr(),
          body: 'msg.user_002_body'.tr(),
        );
        if (!mounted || !retry) return;
        continue;
      }

      await showApiErrorModal(context, error);
      return;
    }
  }

  @override
  Widget build(BuildContext context) {
    final deactivateLoading = widget.kind == AccountActionKind.deactivate
        ? ref.watch(deactivateAccountControllerProvider)
        : false;
    final deleteLoading = widget.kind == AccountActionKind.delete
        ? ref.watch(deleteAccountControllerProvider)
        : false;
    final isLoading = _submitting || deactivateLoading || deleteLoading;

    return AppCurvedScaffold(
      title: Text(widget.titleKey.tr()),
      showBack: true,
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            AppCard(
              padding: const EdgeInsets.all(16),
              borderRadius: AppStyle.borderRadiusLg,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.error.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.info_outline,
                          color: AppColors.error,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            widget.messageKey.tr(),
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppStyle.spaceXxxl),
                  AppButton(
                    label: widget.buttonKey.tr(),
                    height: 44,
                    fontSize: 14,
                    backgroundColor: AppColors.error,
                    onPressed: isLoading ? null : _start,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
