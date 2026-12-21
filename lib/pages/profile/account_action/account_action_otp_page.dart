import 'dart:async';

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
import '../../../core/router/route_names/route_names.dart';
import '../../../core/theme/app_colors/app_colors.dart';
import '../../../core/theme/app_style/app_style.dart';
import '../../../core/theme/app_theme/app_theme.dart';
import '../../../core/utils/api_field_error.dart';
import '../../../core/utils/loading_helper.dart';
import '../../../data/account_action/account_action_otp.dart';
import '../../auth/otp_verification/otp_success_drawer.dart';
import '../deactivate_account/deactivate_account_controller.dart';
import '../delete_account/delete_account_controller.dart';
import '../profile/profile_controller.dart';

class AccountActionOtpPage extends ConsumerStatefulWidget {
  const AccountActionOtpPage({
    required this.session,
    super.key,
  });

  final AccountActionOtpSession session;

  @override
  ConsumerState<AccountActionOtpPage> createState() =>
      _AccountActionOtpPageState();
}

class _AccountActionOtpPageState extends ConsumerState<AccountActionOtpPage>
    with SingleTickerProviderStateMixin {
  static const _length = 6;
  static const _gap = 12.0;
  static const _errorSlotHeight = AppStyle.errorSlotHeight;

  late AccountActionOtp _otp;
  late int _secondsLeft;
  Timer? _countdown;
  String? _inlineError;
  bool _submitting = false;
  bool _resending = false;
  bool _handlingOtpInput = false;

  final _controllers = List.generate(_length, (_) => TextEditingController());
  final _focusNodes = List.generate(_length, (_) => FocusNode());
  late final AnimationController _shake;
  late final Animation<double> _shakeX;

  bool get _isDeactivate =>
      widget.session.kind == AccountActionKind.deactivate;

  String get _code => _controllers.map((c) => c.text).join();

  bool get _isComplete => _code.length == _length;

  bool get _isBusy => _submitting || _resending;

  @override
  void initState() {
    super.initState();
    _otp = widget.session.otp;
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
    _startCountdown(_otp.resendAfter);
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
    widget.session.clearPassword();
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

  void _applyIncomingCode(String code) {
    if (!mounted || _isBusy) return;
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

  Future<AccountActionOtp> _resendOtp(String password) {
    if (_isDeactivate) {
      return ref
          .read(deactivateAccountControllerProvider.notifier)
          .requestOtp(password: password);
    }
    return ref
        .read(deleteAccountControllerProvider.notifier)
        .requestOtp(password: password);
  }

  Future<void> _completeAction(String password) {
    if (_isDeactivate) {
      return ref.read(deactivateAccountControllerProvider.notifier).deactivate(
            password: password,
            challengeId: _otp.challengeId,
            code: _code,
          );
    }
    return ref.read(deleteAccountControllerProvider.notifier).deleteAccount(
          password: password,
          challengeId: _otp.challengeId,
          code: _code,
        );
  }

  int? _retryAfterSeconds(Object error) {
    if (error is! ApiException) return null;
    if (error.failure != ApiFailure.tooManyRequests) return null;
    final seconds = int.tryParse(error.detail ?? '');
    return seconds != null && seconds > 0 ? seconds : null;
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

  Future<void> _verify() async {
    if (_isBusy) return;

    final password = widget.session.password;
    if (password == null) return;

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

    try {
      await LoadingHelper.runWithLoading(
        () => _completeAction(password),
        dismissAnimation: false,
      );
    } catch (error) {
      if (!mounted) return;
      await _showVerifyError(error);
      _focusNodes.first.requestFocus();
      return;
    }

    if (!mounted) return;

    TextInput.finishAutofillContext(shouldSave: false);
    setState(() => _submitting = false);
    widget.session.clearPassword();

    await showOtpSuccessDrawer(
      context,
      title: 'common.success'.tr(),
      body: _isDeactivate
          ? 'profile.deactivate_account_otp_success'.tr()
          : 'profile.delete_account_otp_success'.tr(),
      continueLabel: 'common.continue'.tr(),
      onContinue: () async {
        if (context.mounted) Navigator.of(context).pop();
      },
    );
    if (!mounted) return;

    await showAppSuccessModal(
      context,
      title: 'common.success'.tr(),
      body: _isDeactivate
          ? 'profile.deactivate_account_success'.tr()
          : 'profile.delete_account_success'.tr(),
      buttonLabel: 'common.done'.tr(),
    );
    if (!mounted) return;

    await LoadingHelper.runWithLoading(
      () => ref
          .read(profileControllerProvider.notifier)
          .logoutAfterAccountDeletion(),
      dismissAnimation: false,
    );
    if (!mounted) return;
    context.goNamed(RouteNames.login);
  }

  Future<void> _resend() async {
    if (_secondsLeft > 0) return;
    if (_isBusy) return;

    final password = widget.session.password;
    if (password == null) return;

    setState(() {
      _inlineError = null;
      _resending = true;
    });

    await OtpSmsConsent.instance.restart();
    if (!mounted) return;

    try {
      final next = await _resendOtp(password);
      if (!mounted) return;

      _clearDigits();
      setState(() {
        _otp = next;
        widget.session.otp = next;
        _resending = false;
      });
      _startCountdown(next.resendAfter);
      if (kDebugMode && next.debugOtp != null) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(content: Text('OTP ${next.debugOtp}')),
          );
      }
    } catch (error) {
      if (!mounted) return;
      final retryAfter = _retryAfterSeconds(error);
      if (retryAfter != null) {
        _startCountdown(retryAfter);
      }
      setState(() => _resending = false);
      await showApiErrorModal(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controllerLoading = _isDeactivate
        ? ref.watch(deactivateAccountControllerProvider)
        : ref.watch(deleteAccountControllerProvider);
    final verifying = controllerLoading || _submitting;
    final canVerify = _isComplete && !verifying && !_resending;
    final canResend = _secondsLeft <= 0 && !_isBusy && !controllerLoading;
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
          phone: widget.session.phone,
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
          canResend: canResend && widget.session.password != null,
          isResending: _resending,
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
