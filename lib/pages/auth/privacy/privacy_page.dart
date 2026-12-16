import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../components/common_auth_card/common_auth_card.dart';
import '../../../core/theme/app_colors/app_colors.dart';
import '../../../core/theme/app_style/app_style.dart';
import '../../../core/theme/app_theme/app_theme.dart';
import 'privacy_copy.dart';

class PrivacyPage extends StatelessWidget {
  const PrivacyPage({super.key});

  static const _iconAsset = 'assets/images/settings/privacy.png';

  static const double _iconBoxSize = 45;
  static const double _iconSize = 26;
  static const double _iconRadius = 10;
  static const double _cardRadius = 8;
  static const double _contentPadding = 12;

  @override
  Widget build(BuildContext context) {
    return AuthBackgroundScaffold(
      showBack: true,
      compactTop: true,
      topBarTitle: 'privacy.title'.tr(),
      card: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: _iconBoxSize,
              height: _iconBoxSize,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(_iconRadius),
              ),
              child: ColorFiltered(
                colorFilter: const ColorFilter.mode(
                  AppColors.primary,
                  BlendMode.srcIn,
                ),
                child: Image.asset(
                  _iconAsset,
                  width: _iconSize,
                  height: _iconSize,
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.high,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppStyle.spaceLg),
          Text(
            'privacy.title'.tr(),
            textAlign: TextAlign.center,
            style: AppTheme.english(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.primary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: AppStyle.spaceXl),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(_contentPadding),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(_cardRadius),
            ),
            child: Text(
              PrivacyCopy.bodyFor(context.locale.languageCode),
              textAlign: TextAlign.start,
              style: AppTheme.english(
                fontSize: 14,
                fontWeight: FontWeight.w400,
                color: AppColors.textMuted,
                height: 1.5,
                letterSpacing: 0.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
