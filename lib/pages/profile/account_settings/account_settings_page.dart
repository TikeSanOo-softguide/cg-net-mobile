import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:go_router/go_router.dart';

import '../../../components/app_card/app_card.dart';
import '../../../components/app_curved_scaffold/app_curved_scaffold.dart';
import '../../../components/quick_action_icon_chip/quick_action_icon_chip.dart';
import '../../../core/router/route_names/route_names.dart';
import '../../../core/theme/app_colors/app_colors.dart';
import '../../../core/theme/app_style/app_style.dart';
import '../../../core/theme/app_theme/app_theme.dart';

class AccountSettingsPage extends StatelessWidget {
  const AccountSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return AppCurvedScaffold(
      title: Text('profile.account_settings'.tr()),
      showBack: true,
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              borderRadius: AppStyle.borderRadiusLg,
              child: Column(
                children: [
                  _AccountSettingsRow(
                    asset: 'assets/images/profile/edit.png',
                    title: 'profile.edit'.tr(),
                    onTap: () => context.pushNamed(RouteNames.editProfile),
                  ),
                  const Divider(
                    height: 1,
                    thickness: 1,
                    color: AppColors.borderLight,
                    indent: 44,
                  ),
                  _AccountSettingsRow(
                    asset: 'assets/images/profile/deactivate_account.png',
                    tint: const Color(0xFFFFEBEE),
                    title: 'profile.deactivate_account'.tr(),
                    titleColor: AppColors.error,
                    chevronColor: AppColors.error,
                    onTap: () =>
                        context.pushNamed(RouteNames.deactivateAccount),
                  ),
                  const Divider(
                    height: 1,
                    thickness: 1,
                    color: AppColors.borderLight,
                    indent: 44,
                  ),
                  _AccountSettingsRow(
                    asset: 'assets/images/profile/delete_account.png',
                    tint: const Color(0xFFFFEBEE),
                    title: 'profile.delete_account'.tr(),
                    titleColor: AppColors.error,
                    chevronColor: AppColors.error,
                    onTap: () => context.pushNamed(RouteNames.deleteAccount),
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

class _AccountSettingsRow extends StatelessWidget {
  const _AccountSettingsRow({
    required this.asset,
    required this.title,
    required this.onTap,
    this.tint = AppColors.primary,
    this.titleColor,
    this.chevronColor,
  });

  final String asset;
  final Color tint;
  final String title;
  final VoidCallback onTap;
  final Color? titleColor;
  final Color? chevronColor;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        height: 56,
        child: Row(
          children: [
            QuickActionIconChip(
              asset: asset,
              background:
                  tint == AppColors.primary ? AppColors.primaryLight : tint,
              size: 32,
              iconSize: 18,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: AppTheme.body(
                  color: titleColor ?? AppColors.textPrimary,
                  weight: FontWeight.w500,
                ),
              ),
            ),
            Icon(
              LucideIcons.chevron_right,
              size: 18,
              color: chevronColor ?? AppColors.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}
