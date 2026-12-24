import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../components/app_button/app_button.dart';
import '../../../components/app_input/app_input.dart';
import '../../../components/common_auth_card/common_auth_card.dart';
import '../../../core/locale/app_locale_provider.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/auth_api/auth_api.dart';
import '../../../core/network/message_codes.dart';
import '../../../core/router/route_names/route_names.dart';
import '../../../core/theme/app_colors/app_colors.dart';
import '../../../core/utils/api_field_error.dart';
import '../../../core/utils/loading_helper.dart';
import '../../../core/utils/max_length_limiter.dart';
import '../otp_verification/otp_success_drawer.dart';
import 'set_username_password_controller.dart';

String? usernameValidationErrorKey(String? value) {
  final raw = value ?? '';
  if (raw.trim().isEmpty) {
    return 'set_credentials.username_required';
  }

  final username = raw.trim();
  if (username.length > 30) {
    return 'set_credentials.username_max';
  }

  if (!RegExp(r'^[\p{L}\p{M}\p{N}_ ]+$', unicode: true).hasMatch(username)) {
    return 'set_credentials.username_chars';
  }

  return null;
}

class SetUsernamePasswordPage extends ConsumerStatefulWidget {
  const SetUsernamePasswordPage({
    super.key,
    required this.phone,
    required this.verificationToken,
  });

  final String phone;
  final String verificationToken;

  @override
  ConsumerState<SetUsernamePasswordPage> createState() =>
      _SetUsernamePasswordPageState();
}

class _SetUsernamePasswordPageState
    extends ConsumerState<SetUsernamePasswordPage> {
  final _formKey = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  String? _usernameServerError;
  bool _submitting = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  String? _validateUsername(String? value) {
    final errorKey = usernameValidationErrorKey(value);
    if (errorKey != null) {
      return errorKey.tr();
    }
    return _usernameServerError;
  }

  String? _validatePassword(String? value) {
    final password = value ?? '';
    if (password.isEmpty) {
      return 'set_credentials.password_required'.tr();
    }
    if (RegExp(r'\D').hasMatch(password)) {
      return 'set_credentials.password_numbers_only'.tr();
    }
    if (password.length != 6) {
      return 'set_credentials.password_digits'.tr();
    }
    return null;
  }

  String? _validateConfirm(String? value) {
    final confirm = value ?? '';
    if (confirm.isEmpty) {
      return 'set_credentials.confirm_required'.tr();
    }
    if (confirm != _password.text) {
      return 'set_credentials.password_mismatch'.tr();
    }
    return null;
  }

  bool _isUsernameTaken(ApiException? error) {
    if (error == null || error.failure != ApiFailure.validation) return false;
    final detail = (error.detail ?? '').toLowerCase();
    return detail.contains('taken') ||
        detail.contains('already') ||
        detail.contains('unique') ||
        (detail.contains('name') && detail.contains('exist'));
  }

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() => _usernameServerError = null);
    if (!_formKey.currentState!.validate()) return;

    setState(() => _submitting = true);
    final controller = ref.read(setUsernamePasswordControllerProvider.notifier);
    RegistrationResult? result;
    ApiException? submitError;

    try {
      await LoadingHelper.runWithLoading<void>(
        () async {
          result = await controller.submit(
            verificationToken: widget.verificationToken,
            username: _username.text.trim(),
            password: _password.text,
          );
        },
        dismissAnimation: false,
        onBeforeDismiss: () async {
          if (result == null && mounted && _submitting) {
            setState(() => _submitting = false);
            await WidgetsBinding.instance.endOfFrame;
          }
        },
      );
    } on ApiException catch (error) {
      submitError = error;
    }

    if (mounted && _submitting) {
      setState(() => _submitting = false);
    }
    if (!mounted) return;

    if (submitError != null) {
      await showApiErrorModal(context, submitError);
      return;
    }

    final registered = result;
    if (registered != null) {
      final code = registered.code;
      await showOtpSuccessDrawer(
        context,
        title: 'common.success'.tr(),
        body: MessageCodes.locKey(
          MessageCodes.isKnown(code) ? code! : MessageCodes.authRegistered,
        ).tr(),
        continueLabel: 'common.continue'.tr(),
        onContinue: () async {
          if (!mounted) return;
          await ref
              .read(setUsernamePasswordControllerProvider.notifier)
              .activateSession(registered.token);
          if (!mounted) return;
          context.goNamed(RouteNames.home);
        },
      );
      return;
    }

    final error = ref.read(setUsernamePasswordControllerProvider).error;
    if (_isUsernameTaken(error)) {
      setState(() {
        _usernameServerError = 'set_credentials.username_taken'.tr();
      });
      _formKey.currentState?.validate();
      return;
    }
    if (error != null) {
      await showApiErrorModal(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(setUsernamePasswordControllerProvider);
    final isSubmitting = state.isLoading || _submitting;
    final _ = context.locale;
    final titleSize = authTitleFontSize(context);
    final subtitleSize = authSubtitleFontSize(context);

    return AuthBackgroundScaffold(
      // showBack: true,
      compactTop: true,
      overlayKeyboard: true,
      card: CommonAuthCard(
        iconAsset: 'assets/images/auth/create_account.png',
        title: 'set_credentials.title'.tr(),
        titleColor: AppColors.primary,
        titleFontSize: titleSize,
        titleFontWeight: FontWeight.w600,
        titleLetterSpacing: 0.2,
        description: 'set_credentials.subtitle'.tr(),
        descriptionFontSize: subtitleSize,
        descriptionFontWeight: FontWeight.w500,
        descriptionLetterSpacing: 0.2,
        descriptionHeight: 1.4,
        descriptionLineCount: 2,
        lockDescriptionHeight: false,
        titleBottomGap: 10,
        childTopGap: 20,
        actionTopGap: 24,
        primaryAction: AppButton(
          label: 'set_credentials.create'.tr(),
          height: 44,
          fontSize: 14,
          onPressed: isSubmitting ? null : _submit,
        ),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppInput(
                controller: _username,
                label: '${'set_credentials.username'.tr()} *',
                hint: 'set_credentials.username'.tr(),
                suffixIcon: LucideIcons.user,
                textInputAction: TextInputAction.next,
                maxLength: 30,
                inputFormatters: [maxLengthLimiter(30)],
                onChanged: (_) {
                  if (_usernameServerError != null) {
                    setState(() => _usernameServerError = null);
                  }
                },
                validator: _validateUsername,
              ),
              const SizedBox(height: 4),
              AppInput(
                controller: _password,
                label: '${'set_credentials.password'.tr()} *',
                hint: 'set_credentials.password_hint'.tr(),
                suffixIcon: LucideIcons.lock,
                obscureText: _obscurePassword,
                keyboardType: TextInputType.number,
                maxLength: 6,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                textInputAction: TextInputAction.next,
                suffix: AppInput.iconChip(
                  icon: _obscurePassword
                      ? LucideIcons.eye_off
                      : LucideIcons.eye,
                  onTap: () => setState(
                    () => _obscurePassword = !_obscurePassword,
                  ),
                ),
                validator: _validatePassword,
              ),
              const SizedBox(height: 2),
              AppInput(
                controller: _confirm,
                label: '${'set_credentials.confirm_password'.tr()} *',
                hint: 'set_credentials.password_hint'.tr(),
                suffixIcon: LucideIcons.lock,
                obscureText: _obscureConfirmPassword,
                keyboardType: TextInputType.number,
                maxLength: 6,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
                suffix: AppInput.iconChip(
                  icon: _obscureConfirmPassword
                      ? LucideIcons.eye_off
                      : LucideIcons.eye,
                  onTap: () => setState(
                    () => _obscureConfirmPassword =
                        !_obscureConfirmPassword,
                  ),
                ),
                validator: _validateConfirm,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
