import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

import '../../../../components/app_card/app_card.dart';
import '../../../../core/router/route_names/route_names.dart';
import '../../../../core/theme/app_colors/app_colors.dart';
import '../../../../core/theme/app_style/app_style.dart';
import '../../../../core/theme/app_theme/app_theme.dart';
import '../../../../core/router/app_navigation.dart';

/// Home row for the active plan. Opens the subscription detail page.
class HomePlanCard extends StatelessWidget {
  const HomePlanCard({
    super.key,
    this.onTap,
  });

  final VoidCallback? onTap;

  void _openDetail(BuildContext context) {
    if (onTap != null) {
      onTap!();
      return;
    }
    context.pushNamedSafe(RouteNames.subscriptionDetail);
  }

  @override
  Widget build(BuildContext context) {
    final _ = context.locale;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _openDetail(context),
      child: AppCard(
      margin: AppStyle.pagePaddingH,
      elevated: false,
      bordered: false,
      borderRadius: AppStyle.borderRadiusSm,
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.primaryLight,
              borderRadius: AppStyle.borderRadiusInput,
            ),
            child: ColorFiltered(
              colorFilter: const ColorFilter.mode(
                AppColors.primary,
                BlendMode.srcIn,
              ),
              child: Image.asset(
                'assets/images/services/subscription.png',
                width: 18,
                height: 18,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.high,
              ),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Text(
              'home.my_subscription'.tr(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.body(
                color: AppColors.textPrimary,
                weight: FontWeight.w500,
              ).copyWith(
                fontSize: 14,
                height: AppTheme.lineHeightMyanmarSafe,
                letterSpacing: 0.2,
              ),
            ),
          ),
          const Icon(
            LucideIcons.chevron_right,
            size: 17,
            color: AppColors.textMuted,
          ),
        ],
      ),
      ),
    );
  }
}
