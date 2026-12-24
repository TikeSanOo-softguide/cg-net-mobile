import 'package:cg_net_mobile/components/language_setting/language_picker_modal.dart';
import 'package:cg_net_mobile/core/utils/api_field_error.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../components/app_button/app_button.dart';
import '../../../components/app_circle_icon_button/app_circle_icon_button.dart';
import '../../../components/app_dialog/app_dialog.dart';
import '../../../components/app_input/app_input.dart';
import '../../../components/app_logo/app_logo.dart';
import '../../../components/common_auth_card/common_auth_card.dart';
import '../../../core/auth/otp_sms_consent.dart';
import '../../../core/locale/app_locale_provider.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/api_message_modal.dart';
import '../../../core/network/auth_api/auth_api.dart';
import '../../../core/network/message_codes.dart';
import '../../../core/router/route_names/route_names.dart';
import '../../../core/theme/app_colors/app_colors.dart';
import '../../../core/theme/app_style/app_style.dart';
import '../../../core/theme/app_theme/app_theme.dart';
import '../../../core/utils/loading_helper.dart';
import '../../../core/utils/phone_number.dart';
import 'components/login_help_footer.dart';
import 'login_controller.dart';
import '../../../core/router/app_navigation.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  late final TapGestureRecognizer _termsTap;
  late final TapGestureRecognizer _privacyTap;
  bool _autovalidate = false;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _termsTap = TapGestureRecognizer()
      ..onTap = () {
        context.pushNamedSafe(RouteNames.terms);
      };
    _privacyTap = TapGestureRecognizer()
      ..onTap = () {
        context.pushNamedSafe(RouteNames.privacy);
      };
  }

  @override
  void dispose() {
    _termsTap.dispose();
    _privacyTap.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _showLanguagePicker() async {
    await showLanguagePickerModal(
      context: context,
      ref: ref,
    );
  }

  Future<void> _continueLogin() async {
    if (_submitting) return;
    setState(() => _autovalidate = true);
    if (!_formKey.currentState!.validate()) return;

    setState(() => _submitting = true);
    final controller = ref.read(loginControllerProvider.notifier);
    LoginSessionCheck? session;
    String? requestedPhone;
    OtpChallengeResult? otpRequest;
    try {
      await LoadingHelper.runWithLoading(
        () async {
          session = await controller.checkSession(_phoneController.text);
          if (session == null || session!.showAlert) return;
          await OtpSmsConsent.instance.arm();
          try {
            otpRequest = await controller.requestOtp(session!.phone);
            if (otpRequest != null) requestedPhone = session!.phone;
          } catch (_) {
            await OtpSmsConsent.instance.stop();
            rethrow;
          }
        },
        dismissAnimation: false,
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }

    if (!mounted) return;

    final checkedSession = session;
    if (checkedSession == null) {
      await _showLoginError();
      return;
    }

    if (checkedSession.showAlert) {
      await showApiMessageModal(
        context,
        ApiException(
          ApiFailure.unknown,
          code: checkedSession.code ?? MessageCodes.authAlreadySignedIn,
          level: checkedSession.level ?? 'warning',
          responseData: {'device_name': checkedSession.deviceName},
        ),
      );
      return;
    }

    if (requestedPhone != null && otpRequest?.isReviewerPasswordStep == true) {
      await OtpSmsConsent.instance.stop();
      if (!mounted) return;
      context.goNamed(
        RouteNames.passwordLogin,
        queryParameters: {
          'phone': requestedPhone!,
          'verification_token': otpRequest!.verificationToken!,
          'is_reviewer': 'true',
        },
      );
      return;
    }

    final challengeId = otpRequest?.challengeId;
    if (requestedPhone != null && challengeId != null) {
      final debugOtp = otpRequest?.debugOtp;
      if (kDebugMode && debugOtp != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('OTP $debugOtp')),
        );
      }
      context.pushNamedSafe(
        RouteNames.otpVerification,
        queryParameters: {
          'phone': requestedPhone,
          'challenge_id': challengeId,
          'resend_after': '${otpRequest!.resendAfter}',
        },
      );
      return;
    }
    await OtpSmsConsent.instance.stop();
    await _showLoginError();
  }

  Future<void> _showLoginError() async {
    final error = ref.read(loginControllerProvider).error;
    if (error == null) return;

    if (error.code == MessageCodes.authAlreadySignedIn) {
      await showApiMessageModal(context, error);
      return;
    }

    if (error.code == MessageCodes.userDeactivated ||
        error.code == MessageCodes.userSuspended) {
      await showAppFailureModal(
        context,
        title: 'common.error'.tr(),
        body: MessageCodes.locKey(error.code!).tr(),
      );
      return;
    }

    await showApiErrorModal(context, error);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(loginControllerProvider);
    final isSubmitting = state.isLoading || _submitting;
    final controller = ref.read(loginControllerProvider.notifier);
    final localeCode = ref.watch(appLocaleProvider);
    final _ = context.locale;

    // Refresh cached FormField errors into the active language.
    ref.listen<String>(appLocaleProvider, (_, __) {
      if (!_autovalidate || !mounted) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _formKey.currentState?.validate();
      });
    });

    return AuthBackgroundScaffold(
      trailing: AppCircleIconButton(
        icon: LucideIcons.languages,
        backgroundColor: Colors.white.withValues(alpha: 0.18),
        onPressed: _showLanguagePicker,
      ),
      header: const AppLogo(
        width: 84,
        height: 47,
        padding: 0,
        borderRadius: 0,
        backgroundColor: Colors.transparent,
        showShadow: false,
      ),
      headerTitle: 'login.title'.tr().toUpperCase(),
      headerTitleGap: 4,
      // Keep logo near sheet; avoid large gap that overflows small screens.
      headerBodyTopGap: 48,
      compactTop: true,
      headerTopPadding: 10,
      headerBottomPadding: 16,
      sheetRadius: 24,
      sheetMiddle: LoginHelpFooter(
        key: ValueKey('login-help-$localeCode'),
      ),
      sheetBottom: _LoginContinueNotice(
        termsTap: _termsTap,
        privacyTap: _privacyTap,
      ),
      card: CommonAuthCard(
        description: 'login.subtitle'.tr(),
        descriptionFontSize: 16,
        descriptionFontWeight: FontWeight.w500,
        descriptionHeight: 1.5,
        descriptionLetterSpacing: 0.2,
        descriptionLineCount: 1,
        childTopGap: 15,
        actionTopGap: 0,
        primaryAction: AppButton(
          label: 'login.send_otp'.tr(),
          height: 48,
          fontSize: 15,
          onPressed: isSubmitting ? null : _continueLogin,
        ),
        child: Form(
          key: _formKey,
          autovalidateMode: _autovalidate
              ? AutovalidateMode.onUserInteraction
              : AutovalidateMode.disabled,
          child: AppInput(
            controller: _phoneController,
            hint: 'login.phone_hint'.tr(),
            hintLetterSpacing: 1,
            height: 52,
            fontSize: 16,
            fontWeight: FontWeight.w600,
            keyboardType: TextInputType.phone,
            autofillHints: const [AutofillHints.telephoneNumber],
            textInputAction: TextInputAction.done,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(15),
            ],
            prefix: _CountryDialSelector(
              country: state.country,
              onChanged: (value) {
                controller.setCountry(value);
                if (_autovalidate) _formKey.currentState?.validate();
              },
            ),
            suffixIcon: LucideIcons.phone,
            validator: (value) {
              final errorKey = PhoneNumber.validationErrorKey(
                dialCode: state.country.dialCode,
                localInput: value,
              );
              if (errorKey == null) return null;
              // Bind to current locale so EN / MY / ZH messages stay correct.
              return context.tr(errorKey);
            },
          ),
        ),
      ),
    );
  }
}

class _CountryDialSelector extends StatelessWidget {
  const _CountryDialSelector({
    required this.country,
    required this.onChanged,
  });

  static const double _chipHeight = 40;
  static const double _menuWidth = 168;

  final CountryDial country;
  final ValueChanged<CountryDial> onChanged;

  Future<void> _openMenu(BuildContext chipContext) async {
    final chipBox = chipContext.findRenderObject() as RenderBox?;
    final overlayBox =
        Overlay.of(chipContext).context.findRenderObject() as RenderBox?;
    if (chipBox == null || overlayBox == null) return;

    final topLeft = chipBox.localToGlobal(
      Offset(0, chipBox.size.height + 6),
      ancestor: overlayBox,
    );
    final bottomRight = chipBox.localToGlobal(
      chipBox.size.bottomRight(const Offset(0, 6)),
      ancestor: overlayBox,
    );

    final selected = await showMenu<CountryDial>(
      context: chipContext,
      position: RelativeRect.fromRect(
        Rect.fromPoints(topLeft, bottomRight),
        Offset.zero & overlayBox.size,
      ),
      color: AppColors.surface,
      elevation: 10,
      shadowColor: AppColors.primary.withValues(alpha: 0.12),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      constraints: const BoxConstraints.tightFor(width: _menuWidth),
      items: [
        for (final option in CountryDial.values)
          PopupMenuItem<CountryDial>(
            value: option,
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Text(option.flag, style: const TextStyle(fontSize: 16)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    chipContext.tr(option.labelKey),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.english(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                Text(
                  option.dialCode,
                  style: AppTheme.english(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: option == country
                        ? AppColors.primary
                        : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
      ],
    );

    if (selected != null) onChanged(selected);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 10, right: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Tooltip(
            message: context.tr('login.select_country'),
            child: Builder(
              builder: (chipContext) {
                return Material(
                  color: Colors.transparent,
                  child: InkWell(
                    key: const Key('login_country_dropdown'),
                    onTap: () => _openMenu(chipContext),
                    borderRadius: AppStyle.borderRadiusInput,
                    child: Ink(
                      height: _chipHeight,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: AppColors.primarySoft,
                        borderRadius: AppStyle.borderRadiusInput,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _CountryDialValue(country: country),
                          const SizedBox(width: 4),
                          const Icon(
                            LucideIcons.chevron_down,
                            size: 15,
                            color: AppColors.primary,
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 1,
            height: 24,
            color: AppColors.borderLight,
          ),
        ],
      ),
    );
  }
}

class _CountryDialValue extends StatelessWidget {
  const _CountryDialValue({required this.country});

  final CountryDial country;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(country.flag, style: const TextStyle(fontSize: 18)),
        const SizedBox(width: 7),
        Text(
          country.dialCode,
          style: AppTheme.english(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppColors.primary,
          ),
        ),
      ],
    );
  }
}

/// Compact legal notice pinned near the bottom of the login sheet.
class _LoginContinueNotice extends StatelessWidget {
  const _LoginContinueNotice({
    required this.termsTap,
    required this.privacyTap,
  });

  final TapGestureRecognizer termsTap;
  final TapGestureRecognizer privacyTap;

  TextStyle get _bodyStyle => AppTheme.english(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: AppColors.textMuted,
        height: 1.5,
        letterSpacing: 0.3,
      );

  TextStyle get _linkStyle => AppTheme.english(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: AppColors.primary,
        height: 1.5,
        letterSpacing: 0.3,
      );

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 14,
                height: 14,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(3),
                ),
                child: const Icon(
                  LucideIcons.check,
                  size: 9,
                  color: AppColors.onPrimary,
                ),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  'login.continue_prefix'.tr().trim(),
                  textAlign: TextAlign.center,
                  style: _bodyStyle,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: 'login.continue_terms'.tr(),
                  style: _linkStyle,
                  recognizer: termsTap,
                ),
                TextSpan(
                  text: 'login.continue_and'.tr(),
                  style: _bodyStyle,
                ),
                TextSpan(
                  text: 'login.continue_privacy'.tr(),
                  style: _linkStyle,
                  recognizer: privacyTap,
                ),
                TextSpan(
                  text: 'login.continue_suffix'.tr(),
                  style: _bodyStyle,
                ),
              ],
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
