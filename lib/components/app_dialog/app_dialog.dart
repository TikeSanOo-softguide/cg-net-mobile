import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/network/api_error_text.dart';
import '../../core/theme/app_colors/app_colors.dart';
import '../../core/theme/app_style/app_style.dart';
import '../../core/theme/app_theme/app_theme.dart';
import '../offline_status_content/offline_status_content.dart';

const _cancelRed = Color(0xFFD90000);
const _alert = Color(0xFFF97A00);
const _successSoft = Color(0xFFE8F5DC); // light of #3D7A12
const _alertSoft = Color(0xFFFFF0E5); // light of #F97A00
const double _dialogRadius = 16;
const double _passwordDialogRadius = 8;
const double _modalBtnHeight = 38;
const double _modalBtnRadius = 6;
const double _modalBtnFontSize = 13;
const String _successIconAsset = 'assets/images/dialogs/success.png';
const String _confirmIconAsset = 'assets/images/dialogs/confirm.png';
const String _alertIconAsset = 'assets/images/dialogs/alert.png';
const String _failureIconAsset = 'assets/images/dialogs/failure.png';
const Color _failure = Color(0xFFD90000);
const Color _failureSoft = Color(0xFFFCE6E6); // light of #D90000
const double _dialogIconChip = 36;
const double _dialogIconSize = 23;
const double _dialogIconRadius = 8;
const EdgeInsets _dialogPadding = EdgeInsets.fromLTRB(16, 16, 16, 16);
const double _gapIconTitle = 8;
const double _gapTitleBody = 6;
const double _gapBodyButton = 14;
const EdgeInsets _dialogInset = EdgeInsets.symmetric(horizontal: 30);
const Duration _dialogDuration = Duration(milliseconds: 220);
const Color _barrier = Color(0x6B000000); // ~42% black

Widget _dialogPngIcon({
  required String asset,
  required Color background,
}) {
  return Container(
    width: _dialogIconChip,
    height: _dialogIconChip,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(_dialogIconRadius),
    ),
    child: Image.asset(
      asset,
      width: _dialogIconSize,
      height: _dialogIconSize,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
    ),
  );
}

Widget _modalPrimaryButton({
  required VoidCallback onPressed,
  required String label,
  FontWeight weight = FontWeight.w600,
}) {
  final radius = BorderRadius.circular(_modalBtnRadius);
  return Material(
    color: AppColors.primary,
    shape: RoundedRectangleBorder(borderRadius: radius),
    child: InkWell(
      onTap: onPressed,
      borderRadius: radius,
      splashColor: Colors.white.withValues(alpha: 0.12),
      highlightColor: Colors.white.withValues(alpha: 0.06),
      child: SizedBox(
        height: _modalBtnHeight,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _modalBtnText(
                color: AppColors.onPrimary,
                weight: weight,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

ButtonStyle _cancelOutlineModalBtnStyle() => OutlinedButton.styleFrom(
      foregroundColor: _cancelRed,
      backgroundColor: Colors.white,
      elevation: 0,
      minimumSize: const Size(0, _modalBtnHeight),
      maximumSize: const Size(double.infinity, _modalBtnHeight),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      side: const BorderSide(color: _cancelRed, width: 1),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(_modalBtnRadius),
      ),
    );

TextStyle _modalBtnText({
  required Color color,
  FontWeight weight = FontWeight.w600,
}) =>
    AppTheme.english(
      fontSize: _modalBtnFontSize,
      fontWeight: weight,
      color: color,
    );

TextStyle _dialogTitleStyle(Color color) => AppTheme.english(
      fontSize: 15,
      fontWeight: FontWeight.w600,
      color: color,
      height: AppTheme.lineHeightMyanmarSafe,
      letterSpacing: 0,
    );

TextStyle _dialogMessageStyle() => AppTheme.english(
      fontSize: 14,
      fontWeight: FontWeight.w400,
      color: AppColors.textMuted,
      height: AppTheme.lineHeightMyanmarSafe,
      letterSpacing: 0,
    );

/// Soft fade + scale — same on iOS and Android.
Future<T?> _showAppDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: _barrier,
    transitionDuration: _dialogDuration,
    pageBuilder: (ctx, animation, secondaryAnimation) => builder(ctx),
    transitionBuilder: (ctx, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.96, end: 1).animate(curved),
          child: child,
        ),
      );
    },
  );
}

Widget _appDialogShell({
  required Widget child,
}) {
  return Dialog(
    backgroundColor: AppColors.surface,
    elevation: 0,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(_dialogRadius),
    ),
    insetPadding: _dialogInset,
    child: Padding(
      padding: _dialogPadding,
      child: child,
    ),
  );
}

/// Shared success dialog — Flaticon success badge + success title.
Future<void> showAppSuccessModal(
  BuildContext context, {
  required String title,
  required String body,
  String? buttonLabel,
}) {
  return _showAppDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      return _appDialogShell(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _dialogPngIcon(
              asset: _successIconAsset,
              background: _successSoft,
            ),
            const SizedBox(height: _gapIconTitle),
            Text(
              title,
              textAlign: TextAlign.center,
              style: _dialogTitleStyle(AppColors.success),
            ),
            const SizedBox(height: _gapTitleBody),
            Text(
              body,
              textAlign: TextAlign.center,
              style: _dialogMessageStyle(),
            ),
            const SizedBox(height: _gapBodyButton),
            Align(
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 108),
                child: _modalPrimaryButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  label: buttonLabel ?? 'common.done'.tr(),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

/// Shared failure dialog — Flaticon error badge + error title.
Future<void> showAppFailureModal(
  BuildContext context, {
  required String title,
  required String body,
  String? buttonLabel,
  int? retryAfterSeconds,
}) {
  return _showAppDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      return _appDialogShell(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _dialogPngIcon(
              asset: _failureIconAsset,
              background: _failureSoft,
            ),
            const SizedBox(height: _gapIconTitle),
            Text(
              title,
              textAlign: TextAlign.center,
              style: _dialogTitleStyle(_failure),
            ),
            if (body.trim().isNotEmpty) ...[
              const SizedBox(height: _gapTitleBody),
              Text(
                body,
                textAlign: TextAlign.center,
                style: _dialogMessageStyle(),
              ),
            ],
            if (retryAfterSeconds != null && retryAfterSeconds > 0) ...[
              const SizedBox(height: _gapTitleBody),
              _FailureRetryCountdown(seconds: retryAfterSeconds),
            ],
            const SizedBox(height: _gapBodyButton),
            Align(
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 108),
                child: _modalPrimaryButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  label: buttonLabel ?? 'common.ok'.tr(),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

/// Failure dialog with Cancel + Try again. Returns true when retry is pressed.
Future<bool> showAppRetryFailureModal(
  BuildContext context, {
  required String title,
  required String body,
  String? cancelLabel,
  String? retryLabel,
}) async {
  final result = await _showAppDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (dialogContext) {
      return _appDialogShell(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _dialogPngIcon(
              asset: _failureIconAsset,
              background: _failureSoft,
            ),
            const SizedBox(height: _gapIconTitle),
            Text(
              title,
              textAlign: TextAlign.center,
              style: _dialogTitleStyle(_failure),
            ),
            const SizedBox(height: _gapTitleBody),
            Text(
              body,
              textAlign: TextAlign.center,
              style: _dialogMessageStyle(),
            ),
            const SizedBox(height: _gapBodyButton),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: _modalBtnHeight,
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(dialogContext).pop(false),
                      style: _cancelOutlineModalBtnStyle(),
                      child: Text(
                        cancelLabel ?? 'common.cancel'.tr(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _modalBtnText(
                          color: _cancelRed,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SizedBox(
                    height: _modalBtnHeight,
                    child: _modalPrimaryButton(
                      onPressed: () => Navigator.of(dialogContext).pop(true),
                      label: retryLabel ?? 'common.try_again'.tr(),
                      weight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );
  return result == true;
}

class _FailureRetryCountdown extends StatefulWidget {
  const _FailureRetryCountdown({required this.seconds});

  final int seconds;

  @override
  State<_FailureRetryCountdown> createState() => _FailureRetryCountdownState();
}

class _FailureRetryCountdownState extends State<_FailureRetryCountdown> {
  late int _left;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _left = widget.seconds;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_left <= 1) {
        timer.cancel();
        setState(() => _left = 0);
        return;
      }
      setState(() => _left -= 1);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = _left > 0
        ? 'common.retry_in'.tr(namedArgs: {'seconds': '$_left'})
        : 'common.retry_ready'.tr();
    return Text(
      text,
      textAlign: TextAlign.center,
      style: _dialogMessageStyle(),
    );
  }
}

/// Simple alert — Flaticon warning badge + alert title.
Future<void> showAppAlertModal(
  BuildContext context, {
  required String message,
  String? buttonLabel,
  String? title,
}) {
  return _showAppDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (dialogContext) {
      return _appDialogShell(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _dialogPngIcon(
              asset: _alertIconAsset,
              background: _alertSoft,
            ),
            if (title != null) ...[
              const SizedBox(height: _gapIconTitle),
              Text(
                title,
                textAlign: TextAlign.center,
                style: _dialogTitleStyle(_alert),
              ),
              const SizedBox(height: _gapTitleBody),
            ] else
              const SizedBox(height: _gapIconTitle),
            Text(
              message,
              textAlign: TextAlign.center,
              style: _dialogMessageStyle(),
            ),
            const SizedBox(height: _gapBodyButton),
            Align(
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 108),
                child: _modalPrimaryButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  label: buttonLabel ?? 'common.ok'.tr(),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

/// Shared confirm dialog — primary title + Flaticon info badge.
Future<bool> showAppConfirmModal(
  BuildContext context, {
  required String title,
  required String body,
  String? confirmLabel,
  String? cancelLabel,
}) async {
  final result = await _showAppDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (dialogContext) {
      return _appDialogShell(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _dialogPngIcon(
              asset: _confirmIconAsset,
              background: AppColors.primaryLight,
            ),
            const SizedBox(height: _gapIconTitle),
            Text(
              title,
              textAlign: TextAlign.center,
              style: _dialogTitleStyle(AppColors.primary),
            ),
            const SizedBox(height: _gapTitleBody),
            Text(
              body,
              textAlign: TextAlign.center,
              style: _dialogMessageStyle(),
            ),
            const SizedBox(height: _gapBodyButton),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: _modalBtnHeight,
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(dialogContext).pop(false),
                      style: _cancelOutlineModalBtnStyle(),
                      child: Text(
                        cancelLabel ?? 'common.cancel'.tr(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _modalBtnText(
                          color: _cancelRed,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SizedBox(
                    height: _modalBtnHeight,
                    child: _modalPrimaryButton(
                      onPressed: () => Navigator.of(dialogContext).pop(true),
                      label: confirmLabel ?? 'common.confirm'.tr(),
                      weight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );
  return result == true;
}

/// Shared password dialog — amount + close + 6-digit boxes.
///
/// When [onSubmit] is set, filling 6 digits keeps the dialog open and runs
/// [onSubmit] with a loading state. The dialog pops after [onSubmit] returns.
Future<String?> showAppPasswordModal(
  BuildContext context, {
  required String title,
  required String body,
  int? amountPoints,
  Future<void> Function(String password)? onSubmit,
}) {
  return _showAppDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      return _AppPasswordDialog(
        title: title,
        body: body,
        amountPoints: amountPoints,
        onSubmit: onSubmit,
      );
    },
  );
}

/// One offline decision dialog. Internet status itself stays on the snackbar.
class OfflineModalHub {
  OfflineModalHub._();

  static bool isOpen = false;
  static bool _dismissRequested = false;
  static BuildContext? _dialogContext;
  static void Function()? onChanged;

  static void dismiss() {
    if (!isOpen) return;
    final dialogContext = _dialogContext;
    if (dialogContext == null || !dialogContext.mounted) {
      _dismissRequested = true;
      return;
    }
    Navigator.of(dialogContext).pop(false);
  }

  static void _changed() => onChanged?.call();
}

/// Offline Network Modal. A second caller does not open another dialog.
Future<bool> showOfflineModal(BuildContext context) async {
  if (OfflineModalHub.isOpen) return false;
  OfflineModalHub.isOpen = true;
  OfflineModalHub._changed();
  try {
    final result = await _showAppDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        OfflineModalHub._dialogContext = dialogContext;
        if (OfflineModalHub._dismissRequested) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (dialogContext.mounted) {
              Navigator.of(dialogContext).pop(false);
            }
          });
        }
        return _appDialogShell(
          child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const OfflineStatusContent(),
            const SizedBox(height: _gapBodyButton),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: _modalBtnHeight,
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(dialogContext).pop(false),
                      style: _cancelOutlineModalBtnStyle(),
                      child: Text(
                        'common.cancel'.tr(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _modalBtnText(
                          color: _cancelRed,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SizedBox(
                    height: _modalBtnHeight,
                    child: _modalPrimaryButton(
                      onPressed: () => Navigator.of(dialogContext).pop(true),
                      label: 'common.retry'.tr(),
                      weight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ],
          ),
        );
      },
    );
    return result == true;
  } finally {
    OfflineModalHub.isOpen = false;
    OfflineModalHub._dismissRequested = false;
    OfflineModalHub._dialogContext = null;
    OfflineModalHub._changed();
  }
}

bool _serverModalOpen = false;

/// Server-unavailable dialog. Same actions as the offline modal.
Future<bool> showServerUnavailableModal(BuildContext context) async {
  if (_serverModalOpen) return false;
  _serverModalOpen = true;
  try {
    final result = await _showAppDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return _appDialogShell(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const ServerUnavailableContent(),
              const SizedBox(height: _gapBodyButton),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: _modalBtnHeight,
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(dialogContext).pop(false),
                        style: _cancelOutlineModalBtnStyle(),
                        child: Text(
                          'common.cancel'.tr(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _modalBtnText(
                            color: _cancelRed,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SizedBox(
                      height: _modalBtnHeight,
                      child: _modalPrimaryButton(
                        onPressed: () => Navigator.of(dialogContext).pop(true),
                        label: 'common.retry'.tr(),
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
    return result == true;
  } finally {
    _serverModalOpen = false;
  }
}

class _AppPasswordDialog extends StatefulWidget {
  const _AppPasswordDialog({
    required this.title,
    required this.body,
    this.amountPoints,
    this.onSubmit,
  });

  final String title;
  final String body;
  final int? amountPoints;
  final Future<void> Function(String password)? onSubmit;

  @override
  State<_AppPasswordDialog> createState() => _AppPasswordDialogState();
}

class _AppPasswordDialogState extends State<_AppPasswordDialog>
    with SingleTickerProviderStateMixin {
  static const _pinLength = 6;

  late final List<TextEditingController> _controllers;
  late final List<FocusNode> _focusNodes;
  late final AnimationController _shake;
  late final Animation<double> _shakeX;
  var _busy = false;
  String? _inlineError;

  @override
  void initState() {
    super.initState();
    _controllers = List.generate(_pinLength, (_) => TextEditingController());
    _focusNodes = List.generate(_pinLength, (_) => FocusNode());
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNodes.first.requestFocus();
    });
  }

  @override
  void dispose() {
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
    if (_inlineError == null) return;
    setState(() => _inlineError = null);
  }

  String get _pin => _controllers.map((c) => c.text).join();

  void _onDigitChanged(int index, String value) {
    final digits = value.replaceAll(RegExp(r'\D'), '');
    _clearInlineError();
    if (digits.length > 1) {
      for (var i = 0; i < _pinLength; i++) {
        _controllers[i].text = i < digits.length ? digits[i] : '';
      }
      final focusIndex = digits.length.clamp(0, _pinLength) - 1;
      if (focusIndex >= 0) {
        _focusNodes[focusIndex.clamp(0, _pinLength - 1)].requestFocus();
      }
      if (digits.length >= _pinLength) _submit();
      return;
    }

    if (digits.isNotEmpty && index < _pinLength - 1) {
      _focusNodes[index + 1].requestFocus();
    }
    if (digits.isEmpty && index > 0) {
      _focusNodes[index - 1].requestFocus();
    }
    if (_pin.length == _pinLength) _submit();
  }

  Future<void> _submit() async {
    final pin = _pin;
    if (pin.length != _pinLength || _busy) return;
    final onSubmit = widget.onSubmit;
    if (onSubmit == null) {
      Navigator.of(context).pop(pin);
      return;
    }

    setState(() {
      _busy = true;
      _inlineError = null;
    });
    FocusManager.instance.primaryFocus?.unfocus();
    try {
      await onSubmit(pin);
      if (mounted) Navigator.of(context).pop(pin);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _inlineError = apiErrorText(error);
      });
      _playErrorFeedback();
    }
  }

  @override
  Widget build(BuildContext context) {
    final amount = widget.amountPoints;

    return PopScope(
      canPop: false,
      child: Dialog(
        backgroundColor: AppColors.surface,
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(_passwordDialogRadius),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: 32,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: Text(
                        widget.title,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.english(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          height: 1.4,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                    if (!_busy)
                      Align(
                        alignment: Alignment.centerRight,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => Navigator.of(context).pop(),
                          child: const SizedBox(
                            width: 32,
                            height: 32,
                            child: Icon(
                              Icons.close_rounded,
                              size: 20,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (amount != null) ...[
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      NumberFormat('#,##0.0', 'en').format(amount),
                      style: AppTheme.amount(color: AppColors.primary),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'topup.pts'.tr(),
                      style: AppTheme.english(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              IgnorePointer(
                ignoring: _busy,
                child: AnimatedBuilder(
                  animation: _shakeX,
                  builder: (context, child) {
                    return Transform.translate(
                      offset: Offset(_shakeX.value, 0),
                      child: child,
                    );
                  },
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      const gap = 8.0;
                      final box =
                          ((constraints.maxWidth - gap * (_pinLength - 1)) /
                                  _pinLength)
                              .clamp(0.0, 56.0);
                      return Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var i = 0; i < _pinLength; i++) ...[
                            if (i > 0) const SizedBox(width: gap),
                            _AppPinBox(
                              size: box,
                              hasError: _inlineError != null,
                              controller: _controllers[i],
                              focusNode: _focusNodes[i],
                              onChanged: (v) => _onDigitChanged(i, v),
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                ),
              ),
              SizedBox(
                height: AppStyle.errorSlotHeight,
                child: _inlineError == null
                    ? null
                    : Align(
                        alignment: Alignment.center,
                        child: Text(
                          _inlineError!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: AppTheme.english(
                            fontSize: AppStyle.fontError,
                            fontWeight: FontWeight.w500,
                            color: AppColors.error,
                            height: 1.2,
                          ),
                        ),
                      ),
              ),
              Text(
                widget.body,
                textAlign: TextAlign.center,
                style: AppTheme.english(
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                  height: 1.4,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AppPinBox extends StatefulWidget {
  const _AppPinBox({
    required this.size,
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    this.hasError = false,
  });

  final double size;
  final bool hasError;
  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;

  @override
  State<_AppPinBox> createState() => _AppPinBoxState();
}

class _AppPinBoxState extends State<_AppPinBox> {
  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_onFocus);
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_onFocus);
    super.dispose();
  }

  void _onFocus() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final focused = widget.focusNode.hasFocus;
    final fontSize = widget.size >= 48 ? 22.0 : 18.0;
    final borderColor = widget.hasError
        ? AppColors.error
        : focused
            ? AppColors.primary
            : AppColors.paperBorder;

    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: borderColor,
            width: widget.hasError || focused ? 1.5 : 1,
          ),
        ),
        child: TextField(
          controller: widget.controller,
          focusNode: widget.focusNode,
          textAlign: TextAlign.center,
          textAlignVertical: TextAlignVertical.center,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.next,
          obscureText: true,
          obscuringCharacter: '•',
          maxLength: 1,
          showCursor: true,
          cursorColor: AppColors.primary,
          cursorWidth: 2,
          cursorHeight: fontSize,
          style: AppTheme.english(
            fontSize: fontSize,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
            height: 1.2,
          ),
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(
            isCollapsed: true,
            filled: true,
            fillColor: AppColors.surface,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            counterText: '',
            contentPadding: EdgeInsets.zero,
          ),
          onChanged: (value) {
            final digits = value.replaceAll(RegExp(r'\D'), '');
            final digit = digits.isEmpty ? '' : digits[digits.length - 1];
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
    );
  }
}
