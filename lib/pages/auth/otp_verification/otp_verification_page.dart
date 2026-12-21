import 'dart:async';

import 'package:cg_net_mobile/core/utils/api_field_error.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../components/app_button/app_button.dart';
import '../../../components/app_dialog/app_dialog.dart';
import '../../../components/common_auth_card/common_auth_card.dart';
import '../../../core/auth/otp_sms_consent.dart';
import '../../../core/locale/app_locale_provider.dart';
import '../../../core/network/api_error_text.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/auth_api/auth_api.dart';
import '../../../core/network/message_codes.dart';
import '../../../core/push/push_notification_service.dart';
import '../../../core/router/route_names/route_names.dart';
import '../../../core/storage/secure_storage/secure_storage.dart';
import '../../../core/theme/app_colors/app_colors.dart';
import '../../../core/theme/app_style/app_style.dart';
import '../../../core/theme/app_theme/app_theme.dart';
import '../../../core/utils/loading_helper.dart';
import 'otp_success_drawer.dart';
import 'otp_verification_controller.dart';

class OtpVerificationPage extends ConsumerStatefulWidget {
  const OtpVerificationPage({
    super.key,
    required this.phone,
    required this.challengeId,
    this.resendAfter = 60,
  });

  final String phone;
  final String challengeId;
  final int resendAfter;

  @override
  ConsumerState<OtpVerificationPage> createState() =>
      _OtpVerificationPageState();
}

class _OtpVerificationPageState extends ConsumerState<OtpVerificationPage>
    with SingleTickerProviderStateMixin {
  static const _length = 6;
  static const _gap = 12.0;
  static const _errorSlotHeight = AppStyle.errorSlotHeight;

  late String _challengeId;
  late int _secondsLeft;
  Timer? _countdown;
  String? _inlineError;
  bool _submitting = false;
  bool _handlingOtpInput = false;

  final _controllers = List.generate(_length, (_) => TextEditingController());
  final _focusNodes = List.generate(_length, (_) => FocusNode());
  late final AnimationController _shake;
  late final Animation<double> _shakeX;

  @override
  void initState() {
    super.initState();
    _challengeId = widget.challengeId;
    _shake = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _shakeX = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0, end: -7), weight: 1),
      TweenSequenceItem(tween: Tween(begin: -7, end: 7), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 7, end: -5), weight: 2),
      TweenSequenceItem(tween: Tween(begin: -5, end: 5), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 5, end: -3), weight: 2),
      TweenSequenceItem(tween: Tween(begin: -3, end: 0), weight: 1),
    ]).animate(CurvedAnimation(parent: _shake, curve: Curves.easeOut));
    _startCountdown(widget.resendAfter);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _focusNodes.first.requestFocus();
      OtpSmsConsent.instance.bind(_applyIncomingCode);
    });
  }

  @override
  void dispose() {
    unawaited(OtpSmsConsent.instance.stop());
    _countdown?.cancel();
    _shake.dispose();
    for (final c in _controllers) {
      c.dispose();
    }
    for (final f in _focusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  void _playErrorFeedback() {
    HapticFeedback.mediumImpact();
    HapticFeedback.vibrate();
    _shake.forward(from: 0);
  }

  void _clearInlineError() {
    if (!mounted) return;
    setState(() => _inlineError = null);
  }

  String get _code => _controllers.map((c) => c.text).join();

  bool get _isComplete => _code.length == _length;

  void _startCountdown(int seconds) {
    _countdown?.cancel();
    final safe = seconds < 1 ? 60 : seconds;
    setState(() => _secondsLeft = safe);
    _countdown = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_secondsLeft <= 1) {
        timer.cancel();
        setState(() => _secondsLeft = 0);
        return;
      }
      setState(() => _secondsLeft -= 1);
    });
  }

  void _clearDigits() {
    for (final c in _controllers) {
      c.clear();
    }
    _focusNodes.first.requestFocus();
  }

  void _writeBox(int index, String digit) {
    final value = TextEditingValue(
      text: digit,
      selection: TextSelection.collapsed(offset: digit.length),
    );
    if (_controllers[index].value != value) {
      _controllers[index].value = value;
    }
  }

  void _focusBox(int index) {
    final node = _focusNodes[index];
    if (!node.hasFocus) node.requestFocus();
    final text = _controllers[index].text;
    _controllers[index].selection =
        TextSelection.collapsed(offset: text.length);
  }

  /// Keyboard autofill, SMS consent, or paste. Fills the boxes. Verify stays manual.
  void _applyIncomingCode(String code) {
    if (!mounted || _submitting) return;
    _applyDigits(code);
  }

  void _applyDigits(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return;

    final alreadyHandling = _handlingOtpInput;
    _handlingOtpInput = true;
    try {
      for (var i = 0; i < _length; i++) {
        _writeBox(i, i < digits.length ? digits[i] : '');
      }

      final focusIndex = (digits.length.clamp(1, _length) - 1);
      _focusBox(focusIndex);
      setState(() => _inlineError = null);
    } finally {
      if (!alreadyHandling) _handlingOtpInput = false;
    }
  }

  void _onDigitChanged(int index, String value) {
    if (_handlingOtpInput) return;
    final digits = value.replaceAll(RegExp(r'\D'), '');

    _handlingOtpInput = true;
    try {
      if (digits.isEmpty) {
        final hadText = _controllers[index].text.isNotEmpty;
        if (hadText) {
          _writeBox(index, '');
        }
        if (index > 0) _focusBox(index - 1);
        if (hadText) _clearInlineError();
        return;
      }

      if (digits.length == 1) {
        _writeBox(index, digits);
        if (index < _length - 1) _focusBox(index + 1);
        _clearInlineError();
        return;
      }

      // Extra digit in the current box, or a short paste: fill forward.
      if (digits.length < _length) {
        var last = index;
        for (var i = 0; i < digits.length && index + i < _length; i++) {
          last = index + i;
          _writeBox(last, digits[i]);
        }
        _focusBox(last);
        _clearInlineError();
        return;
      }

      _applyDigits(digits);
    } finally {
      _handlingOtpInput = false;
    }
  }

  KeyEventResult _onKey(int index, KeyEvent event) {
    if (_handlingOtpInput) return KeyEventResult.ignored;
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (event.logicalKey != LogicalKeyboardKey.backspace) {
      return KeyEventResult.ignored;
    }
    if (_controllers[index].text.isEmpty && index > 0) {
      _handlingOtpInput = true;
      _writeBox(index - 1, '');
      _focusBox(index - 1);
      _handlingOtpInput = false;
      setState(() => _inlineError = null);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Future<void> _verify() async {
    if (_submitting) return;

    final state = ref.read(otpVerificationControllerProvider);
    if (state.isBusy) return;

    if (!_isComplete) {
      setState(() => _inlineError = 'otp.incomplete'.tr());
      _playErrorFeedback();
      _focusNodes.first.requestFocus();
      return;
    }

    setState(() {
      _submitting = true;
      _inlineError = null;
    });

    final controller = ref.read(otpVerificationControllerProvider.notifier);
    OtpVerifyResult? verifyResult;
    try {
      verifyResult = await LoadingHelper.runWithLoading(
        () => controller.verify(
          challengeId: _challengeId,
          code: _code,
        ),
        dismissAnimation: false,
      );
    } catch (error) {
      if (!mounted) return;
      await _showVerifyError(error);
      return;
    }

    if (!mounted) return;

    final result = verifyResult;
    if (result == null) {
      final error = ref.read(otpVerificationControllerProvider).error;
      if (error != null) {
        await _showVerifyError(error);
      } else if (mounted) {
        setState(() => _submitting = false);
      }
      return;
    }

    TextInput.finishAutofillContext(shouldSave: false);
    setState(() => _submitting = false);

    final code = result.code;
    await showOtpSuccessDrawer(
      context,
      title: 'common.success'.tr(),
      body: MessageCodes.locKey(
        MessageCodes.isKnown(code) ? code! : MessageCodes.authOtpVerified,
      ).tr(),
      continueLabel: 'otp.continue_setup'.tr(),
      onContinue: () => _continueAfterOtpSuccess(result),
    );
  }

  Future<void> _showVerifyError(Object error) async {
    if (isAuthInputError(error)) {
      setState(() {
        _submitting = false;
        _inlineError = apiErrorText(error);
      });
      _playErrorFeedback();
      return;
    }
    setState(() => _submitting = false);
    await showApiErrorModal(context, error);
  }

  Future<void> _continueAfterOtpSuccess(OtpVerifyResult result) async {
    if (!mounted) return;

    // Existing session shortcut (password step disabled on server).
    if (result.isAuthenticated) {
      final token = result.accessToken;
      if (token == null || token.isEmpty) {
        if (kDebugMode) {
          debugPrint('[otp] authenticated without token — abort');
        }
        await _showOtpContinuationError();
        return;
      }
      await ref.read(secureStorageProvider).writeToken(token);
      ref.read(pushNotificationServiceProvider).activateAuthenticatedSession();
      try {
        await ref.read(authApiProvider).syncCurrentLanguage();
      } on ApiException catch (error) {
        if (!mounted) return;
        await showApiErrorModal(context, error);
      }
      if (!mounted) return;
      context.goNamed(RouteNames.home);
      return;
    }

    final verificationToken = result.verificationToken;
    if (verificationToken == null || verificationToken.isEmpty) {
      if (kDebugMode) {
        debugPrint(
          '[otp] next_step=${result.nextStep} missing verification_token',
        );
      }
      await _showOtpContinuationError();
      return;
    }

    // New account → create username/password, then home.
    if (result.isRegister) {
      context.goNamed(
        RouteNames.setUsernamePassword,
        queryParameters: {
          'phone': widget.phone,
          'verification_token': verificationToken,
        },
      );
      return;
    }

    // Existing account → enter password, then home.
    if (result.isPassword) {
      context.goNamed(
        RouteNames.passwordLogin,
        queryParameters: {
          'phone': widget.phone,
          'verification_token': verificationToken,
        },
      );
      return;
    }

    if (kDebugMode) {
      debugPrint('[otp] unhandled next_step=${result.nextStep}');
    }
    await _showOtpContinuationError();
  }

  Future<void> _showOtpContinuationError() async {
    if (!mounted) return;
    await showAppFailureModal(
      context,
      title: 'common.error'.tr(),
      body: 'otp.continuation_error'.tr(),
      buttonLabel: 'otp.restart_login'.tr(),
    );
    if (!mounted) return;
    context.goNamed(RouteNames.login);
  }

  Future<void> _resend() async {
    if (_secondsLeft > 0) return;

    final state = ref.read(otpVerificationControllerProvider);
    if (state.isBusy || _submitting) return;

    setState(() => _inlineError = null);

    await OtpSmsConsent.instance.restart();
    if (!mounted) return;

    final controller = ref.read(otpVerificationControllerProvider.notifier);
    final next = await controller.resend(widget.phone);
    if (!mounted) return;

    if (next != null) {
      if (next.isReviewerPasswordStep) {
        await OtpSmsConsent.instance.stop();
        if (!mounted) return;
        context.goNamed(
          RouteNames.passwordLogin,
          queryParameters: {
            'phone': widget.phone,
            'verification_token': next.verificationToken!,
            'is_reviewer': 'true',
          },
        );
        return;
      }

      final challengeId = next.challengeId;
      if (challengeId == null) {
        await OtpSmsConsent.instance.stop();
        await _showOtpContinuationError();
        return;
      }

      _clearDigits();
      setState(() => _challengeId = challengeId);
      _startCountdown(next.resendAfter);
      if (kDebugMode && next.debugOtp != null) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(content: Text('OTP ${next.debugOtp}')),
          );
      }
      return;
    }

    final error = ref.read(otpVerificationControllerProvider).error;
    final retryAfter = OtpVerificationController.retryAfterSeconds(error);
    if (retryAfter != null) {
      _startCountdown(retryAfter);
    }
    if (error != null) {
      await showApiErrorModal(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(otpVerificationControllerProvider);
    final verifying = state.isVerifying || _submitting;
    final canVerify = _isComplete && !verifying && !state.isBusy;
    final canResend = _secondsLeft <= 0 && !state.isBusy && !_submitting;
    final hasError = _inlineError != null;
    final _ = context.locale;
    final titleSize = authTitleFontSize(context);
    final subtitleSize = authSubtitleFontSize(context);

    return AuthBackgroundScaffold(
      showBack: true,
      compactTop: true,
      overlayKeyboard: true,
      card: CommonAuthCard(
        iconAsset: 'assets/images/auth/otp.png',
        title: 'otp.title'.tr(),
        titleColor: AppColors.primary,
        titleFontSize: titleSize,
        titleFontWeight: FontWeight.w600,
        titleLetterSpacing: 0.2,
        description: 'otp.subtitle'.tr(),
        descriptionWidget: _OtpSubtitle(
          phone: widget.phone,
          fontSize: subtitleSize,
        ),
        lockDescriptionHeight: false,
        titleBottomGap: 10,
        childTopGap: 20,
        actionTopGap: 24,
        primaryAction: AppButton(
          label: 'otp.verify'.tr(),
          height: 44,
          fontSize: 14,
          isLoading: verifying,
          onPressed: canVerify ? _verify : null,
        ),
        secondaryAction: _OtpResendRow(
          canResend: canResend,
          isResending: state.isResending,
          secondsLeft: _secondsLeft,
          onResend: _resend,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AutofillGroup(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final available =
                      constraints.maxWidth - (_gap * (_length - 1));
                  final size = (available / _length).clamp(40.0, 52.0);
                  return AnimatedBuilder(
                    animation: _shakeX,
                    builder: (context, child) => Transform.translate(
                      offset: Offset(_shakeX.value, 0),
                      child: child,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var index = 0; index < _length; index++) ...[
                          if (index > 0) const SizedBox(width: _gap),
                          _OtpSquare(
                            size: size,
                            controller: _controllers[index],
                            focusNode: _focusNodes[index],
                            enabled: !verifying,
                            autofill: index == 0,
                            hasError: hasError,
                            onKeyEvent: (event) => _onKey(index, event),
                            onChanged: (value) => _onDigitChanged(index, value),
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ),
            SizedBox(
              height: _errorSlotHeight,
              width: double.infinity,
              child: hasError
                  ? Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        _inlineError!,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.fieldError(),
                      ),
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _OtpSubtitle extends StatelessWidget {
  const _OtpSubtitle({
    required this.phone,
    required this.fontSize,
  });

  final String phone;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final lineStyle = AppTheme.english(
      fontSize: fontSize,
      fontWeight: FontWeight.w500,
      color: AppColors.textMuted,
      letterSpacing: 0.2,
      height: 1.4,
    );
    final phoneStyle = AppTheme.english(
      fontSize: fontSize,
      fontWeight: FontWeight.w700,
      color: AppColors.primary,
      letterSpacing: 0.2,
      height: 1.4,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'otp.subtitle'.tr(),
          textAlign: TextAlign.center,
          style: lineStyle,
        ),
        if (phone.trim().isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            phone,
            textAlign: TextAlign.center,
            style: phoneStyle,
          ),
        ],
      ],
    );
  }
}

class _OtpResendRow extends StatelessWidget {
  const _OtpResendRow({
    required this.canResend,
    required this.isResending,
    required this.secondsLeft,
    required this.onResend,
  });

  final bool canResend;
  final bool isResending;
  final int secondsLeft;
  final VoidCallback onResend;

  @override
  Widget build(BuildContext context) {
    final _ = context.locale;
    final actionLabel = secondsLeft > 0
        ? 'otp.resend_in'.tr(namedArgs: {'seconds': '$secondsLeft'})
        : 'otp.resend'.tr();
    final resendSize = otpResendFontSize(context);
    final promptSize = usesCompactAuthType(context) ? 13.0 : 14.0;

    final promptStyle = AppTheme.english(
      fontSize: promptSize,
      fontWeight: FontWeight.w400,
      color: AppColors.textMuted,
      letterSpacing: 0.2,
      height: 1.3,
    );

    final actionStyle = AppTheme.english(
      fontSize: resendSize,
      fontWeight: FontWeight.w500,
      color: canResend ? AppColors.primary : AppColors.textMuted,
      letterSpacing: 0.2,
      height: 1.3,
    );

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(
          child: Text(
            'otp.dont_receive'.tr(),
            textAlign: TextAlign.end,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: promptStyle,
          ),
        ),
        const SizedBox(width: 6),
        if (isResending)
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: AppColors.primary.withValues(alpha: 0.7),
            ),
          )
        else
          TextButton(
            onPressed: canResend ? onResend : null,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              foregroundColor: AppColors.primary,
            ),
            child: Text(
              actionLabel,
              maxLines: 1,
              style: actionStyle,
            ),
          ),
      ],
    );
  }
}

class _OtpSquare extends StatefulWidget {
  const _OtpSquare({
    required this.size,
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    required this.onKeyEvent,
    this.autofill = false,
    this.enabled = true,
    this.hasError = false,
  });

  final double size;
  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;
  final KeyEventResult Function(KeyEvent event) onKeyEvent;
  final bool autofill;
  final bool enabled;
  final bool hasError;

  @override
  State<_OtpSquare> createState() => _OtpSquareState();
}

class _OtpSquareState extends State<_OtpSquare> {
  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_onFocusChange);
    widget.controller.addListener(_onTextChange);
  }

  @override
  void didUpdateWidget(covariant _OtpSquare oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      oldWidget.focusNode.removeListener(_onFocusChange);
      widget.focusNode.addListener(_onFocusChange);
    }
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onTextChange);
      widget.controller.addListener(_onTextChange);
    }
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_onFocusChange);
    widget.controller.removeListener(_onTextChange);
    super.dispose();
  }

  void _onFocusChange() {
    if (mounted) setState(() {});
  }

  void _onTextChange() {
    if (mounted) setState(() {});
  }

  void _selectAll() {
    final text = widget.controller.text;
    widget.controller.selection = TextSelection(
      baseOffset: 0,
      extentOffset: text.length,
    );
  }

  @override
  Widget build(BuildContext context) {
    final focused = widget.focusNode.hasFocus;
    final filled = widget.controller.text.isNotEmpty;
    final size = widget.size;
    final fontSize = size >= 48 ? 22.0 : 20.0;

    final borderColor = widget.hasError
        ? AppColors.error
        : focused
            ? AppColors.primary
            : filled
                ? AppColors.primary.withValues(alpha: 0.4)
                : AppColors.border;

    return SizedBox(
      width: size,
      height: size,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: AppStyle.borderRadiusInput,
          border: Border.all(
            color: borderColor,
            width: focused || widget.hasError ? 1.5 : 1.2,
          ),
        ),
        child: SizedBox(
          width: size,
          height: size,
          child: Center(
            child: Focus(
              canRequestFocus: false,
              skipTraversal: true,
              onKeyEvent: (node, event) => widget.onKeyEvent(event),
              child: TextField(
                controller: widget.controller,
                focusNode: widget.focusNode,
                enabled: widget.enabled,
                textAlign: TextAlign.center,
                textAlignVertical: TextAlignVertical.center,
                keyboardType: TextInputType.number,
                textInputAction: widget.autofill
                    ? TextInputAction.done
                    : TextInputAction.next,
                autocorrect: false,
                enableIMEPersonalizedLearning: false,
                maxLength: 6,
                showCursor: true,
                cursorColor: AppColors.primary,
                cursorWidth: 2,
                cursorHeight: fontSize,
                enableInteractiveSelection: true,
                autofillHints:
                    widget.autofill ? const [AutofillHints.oneTimeCode] : null,
                style: AppTheme.english(
                  fontSize: fontSize,
                  fontWeight: FontWeight.w700,
                  color: filled ? AppColors.textPrimary : AppColors.textMuted,
                  height: 1.2,
                ),
                strutStyle: StrutStyle(
                  fontSize: fontSize,
                  height: 1.2,
                  forceStrutHeight: true,
                ),
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  isCollapsed: true,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  counterText: '',
                  contentPadding: EdgeInsets.zero,
                ),
                onTap: widget.enabled ? _selectAll : null,
                onChanged: (value) {
                  final digits = value.replaceAll(RegExp(r'\D'), '');
                  if (digits.length > 1) {
                    widget.onChanged(digits);
                    return;
                  }
                  final digit = digits.isEmpty ? '' : digits;
                  if (widget.controller.text != digit) {
                    widget.controller.value = TextEditingValue(
                      text: digit,
                      selection: TextSelection.collapsed(offset: digit.length),
                    );
                  }
                  widget.onChanged(digit);
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
