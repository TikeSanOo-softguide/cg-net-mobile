import 'package:flutter/material.dart';

import '../../core/theme/app_colors/app_colors.dart';
import '../../core/theme/app_style/app_style.dart';

/// Soft chip + PNG — home top-up / history / account card.
class QuickActionIconChip extends StatelessWidget {
  const QuickActionIconChip({
    super.key,
    required this.asset,
    required this.background,
    this.size = 32,
    this.iconSize = 18,
    this.tint,
  });

  final String asset;
  final Color background;
  final double size;
  final double iconSize;
  final Color? tint;

  static const topUpAsset = 'assets/images/quick_actions/top_up.png';
  static const topUpHistoryAsset =
      'assets/images/quick_actions/save_money.png';
  static const historyAsset = 'assets/images/quick_actions/history.png';
  static const paymentAsset = 'assets/images/quick_actions/payment.png';
  static const bindAsset = 'assets/images/quick_actions/bind.png';
  static const packageAsset = 'assets/images/quick_actions/package.png';
  static const billAsset = 'assets/images/quick_actions/transfer.png';
  static const refundAsset = 'assets/images/quick_actions/refund.png';
  static const reviewAsset = 'assets/images/quick_actions/review.png';
  static const processingAsset = 'assets/images/quick_actions/processing.png';
  static const failAsset = 'assets/images/dialogs/failure.png';

  static const topUpSoft = AppColors.primaryLight;
  static const historySoft = Color(0xFFF3E8FF);
  static const paymentSoft = Color(0xFFFFF8DB);

  /// Light wash of [AppColors.success].
  static const bindSoft = Color(0xFFE3F2EA);

  /// Soft wash of package accent `#DA3D20`.
  static const packageSoft = Color(0xFFFBECE9);
  static const packageAccent = Color(0xFFDA3D20);

  /// Bill activity transfer icon `#0E9F8A` on a light teal chip.
  static const billSoft = Color(0xFFE6F5F2);

  /// Success `#1B7A4E` on a light green chip.
  static const successAccent = AppColors.success;
  static const successSoft = Color(0xFFE5F4EC);

  /// Refund / adjustment cash-back `#FFD51E` on a light yellow chip.
  static const refundAccent = Color(0xFFFFD51E);
  static const refundSoft = Color(0xFFFFF8DB);

  /// Package under review — warning `#F57C00` on a light orange chip.
  static const reviewAccent = AppColors.warning;
  static const reviewSoft = Color(0xFFFFF1E0);

  /// Processing — primary on a light primary chip.
  static const processingAccent = AppColors.primary;
  static const processingSoft = AppColors.primaryLight;

  /// Fail / cancel `#D90000` on a soft red chip.
  static const failAccent = Color(0xFFD90000);
  static const failSoft = Color(0xFFFCE6E6);

  @override
  Widget build(BuildContext context) {
    Widget icon = Image.asset(
      asset,
      width: iconSize,
      height: iconSize,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      errorBuilder: (_, __, ___) => Icon(
        Icons.broken_image_outlined,
        size: iconSize,
        color: tint ?? AppColors.primary,
      ),
    );

    if (tint != null) {
      icon = ColorFiltered(
        colorFilter: ColorFilter.mode(tint!, BlendMode.srcIn),
        child: icon,
      );
    }

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: background,
        borderRadius: AppStyle.borderRadiusInput,
      ),
      child: icon,
    );
  }
}
