import 'package:cg_net_mobile/components/language_setting/language_picker_modal.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../components/app_refresh_indicator/app_refresh_indicator.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import '../../../components/app_card/app_card.dart';
import '../../../components/app_curved_scaffold/app_curved_scaffold.dart';
import '../../../components/app_dialog/app_dialog.dart';
import '../../../components/app_logo/app_logo.dart';
import '../../../components/page_skeletons/profile_header_skeleton.dart';
import '../../../core/locale/app_locale_provider.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/router/route_names/route_names.dart';
import '../../../core/theme/app_colors/app_colors.dart';
import '../../../core/theme/app_style/app_style.dart';
import '../../../core/theme/app_theme/app_theme.dart';
import '../../../core/utils/api_field_error.dart';
import '../../../core/utils/loading_helper.dart';
import '../../../core/utils/version_check/version_check.dart';
import '../../../data/profile/profile_repository.dart';
import 'profile_controller.dart';
import '../../../core/router/app_navigation.dart';

class ProfilePage extends ConsumerStatefulWidget {
  const ProfilePage({super.key});

  @override
  ConsumerState<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends ConsumerState<ProfilePage> {
  bool _loggingOut = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted) return;
      ref.read(profileControllerProvider.notifier).fetchProfile();
    });
  }

  String _languageLabel(BuildContext context) {
    switch (context.locale.languageCode) {
      case 'my':
        return context.tr('language.myanmar');
      case 'zh':
        return context.tr('language.chinese');
      default:
        return context.tr('language.english');
    }
  }

  Future<void> _shareApp() async {
    await SharePlus.instance.share(
      ShareParams(
        text: 'profile.share_message'.tr(),
        subject: 'profile.share_subject'.tr(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(profileControllerProvider);
    final cachedProfile = ref.watch(cachedUserProfileProvider);
    final headerLoading = ref.watch(profileHeaderLoadingProvider);
    final profileSettled = ref.watch(profileHeaderSettledProvider);
    final liveHasIdentity = profile.fullName.isNotEmpty ||
        profile.phone.isNotEmpty ||
        profile.accountNumber.isNotEmpty ||
        (profile.username?.trim().isNotEmpty ?? false);
    final displayProfile =
        liveHasIdentity ? profile : cachedProfile.valueOrNull;
    final showHeaderSkeleton =
        headerLoading || (!profileSettled && displayProfile == null);
    final localeCode = ref.watch(appLocaleProvider);
    final versionAsync = ref.watch(packageInfoProvider);
    final versionText = versionAsync.maybeWhen(
      data: (info) => 'v${info.version}',
      orElse: () => null,
    );

    return AppCurvedScaffold(
      title: Text(
        context.tr('profile.title'),
        style: AppTheme.topBarTitle(),
      ),
      showBack: false,
      body: AppRefreshIndicator(
        onRefresh: () =>
            ref.read(profileControllerProvider.notifier).fetchProfile(),
        child: ListView(
          key: ValueKey('profile-$localeCode'),
          padding: const EdgeInsets.fromLTRB(
            AppStyle.spaceLg,
            AppStyle.spaceLg,
            AppStyle.spaceLg,
            AppStyle.spaceXxl,
          ),
          children: [
            showHeaderSkeleton
                ? const ProfileHeaderSkeleton()
                : AppCard(
                    elevated: false,
                    bordered: false,
                    padding: const EdgeInsets.all(AppStyle.spaceMd),
                    borderRadius: AppStyle.borderRadiusListCard,
                    child: Row(
                      children: [
                        _AccountAvatar(name: displayProfile?.fullName ?? ''),
                        const SizedBox(width: AppStyle.spaceMd),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                (displayProfile?.username?.trim().isNotEmpty ??
                                        false)
                                    ? displayProfile!.username!.trim()
                                    : ((displayProfile?.fullName.isNotEmpty ??
                                            false)
                                        ? displayProfile!.fullName
                                        : ((displayProfile?.accountNumber
                                                    .isNotEmpty ??
                                                false)
                                            ? displayProfile!.accountNumber
                                            : '---')),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTheme.english(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.textMuted,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                (displayProfile?.displayPhone.isNotEmpty ??
                                        false)
                                    ? displayProfile!.displayPhone
                                    : ((displayProfile
                                                ?.accountNumber.isNotEmpty ??
                                            false)
                                        ? displayProfile!.accountNumber
                                        : '---'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTheme.english(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                  letterSpacing: 0.2,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
            const SizedBox(height: AppStyle.spaceXl),
            Text(
              'profile.general'.tr(),
              style: AppTheme.sectionTitle(color: AppColors.textSecondary)
                  .copyWith(fontSize: AppStyle.fontSectionTitle - 1),
            ),
            const SizedBox(height: AppStyle.spaceMd),
            _SettingsCard(
              asset: 'assets/images/profile/language.png',
              title: 'profile.language'.tr(),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _languageLabel(context),
                    style:
                        AppTheme.caption(color: AppColors.textMuted).copyWith(
                      fontSize: AppStyle.fontCaption,
                    ),
                  ),
                  const SizedBox(width: 2),
                  const Icon(
                    LucideIcons.chevron_down,
                    size: 16,
                    color: AppColors.textMuted,
                  ),
                ],
              ),
              onTap: () => showLanguagePickerModal(context: context, ref: ref),
            ),
            const SizedBox(height: 2),
            _SettingsCard(
              asset: 'assets/images/profile/account_settings.png',
              title: 'profile.account_settings'.tr(),
              onTap: () => context.pushNamedSafe(RouteNames.editProfile),
            ),
            const SizedBox(height: 2),
            _SettingsCard(
              asset: 'assets/images/profile/change_password.png',
              title: 'profile.change_password'.tr(),
              onTap: () => context.pushNamedSafe(RouteNames.changePassword),
            ),
            const SizedBox(height: 2),
            _SettingsCard(
              asset: 'assets/images/profile/notification.png',
              title: 'profile.notifications'.tr(),
              onTap: () =>
                  context.pushNamedSafe(RouteNames.notificationPreferences),
            ),
            const SizedBox(height: 2),
            _SettingsCard(
              asset: 'assets/images/profile/about.png',
              title: 'profile.about'.tr(),
              trailingText: versionText,
              onTap: () => context.pushNamedSafe(RouteNames.aboutApp),
            ),
            const SizedBox(height: 2),
            _SettingsCard(
              asset: 'assets/images/profile/share.png',
              title: 'profile.share_app'.tr(),
              onTap: _shareApp,
            ),
            const SizedBox(height: 2),
            _SettingsCard(
              asset: 'assets/images/profile/logout.png',
              tint: const Color(0xFFFFEBEE),
              title: 'common.logout'.tr(),
              titleColor: AppColors.error,
              chevronColor: AppColors.error,
              isLoading: _loggingOut,
              onTap: () async {
                if (_loggingOut) return;
                final confirmed = await showAppConfirmModal(
                  context,
                  title: 'common.logout_confirm_title'.tr(),
                  body: 'common.logout_confirm_message'.tr(),
                  confirmLabel: 'common.logout'.tr(),
                  cancelLabel: 'common.cancel'.tr(),
                );
                if (confirmed != true || !mounted) return;
                setState(() => _loggingOut = true);
                try {
                  await LoadingHelper.runWithLoading(
                    () async {
                      await ref
                          .read(profileControllerProvider.notifier)
                          .logout();
                      if (!context.mounted) return;
                      context.goNamed(RouteNames.login);
                      await WidgetsBinding.instance.endOfFrame;
                    },
                    dismissAnimation: false,
                  );
                } on ApiException catch (error) {
                  if (!context.mounted) return;
                  await showApiErrorModal(context, error);
                } catch (error) {
                  if (!context.mounted) return;
                  await showApiErrorModal(context, error);
                } finally {
                  if (mounted) setState(() => _loggingOut = false);
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _AccountAvatar extends StatelessWidget {
  const _AccountAvatar({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    return const AppLogo(
      size: 38,
      padding: 4,
      borderRadius: 8,
    );
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({
    required this.asset,
    required this.title,
    required this.onTap,
    this.tint = AppColors.primary,
    this.trailing,
    this.trailingText,
    this.titleColor,
    this.chevronColor,
    this.isLoading = false,
  });

  final String asset;
  final Color tint;
  final String title;
  final VoidCallback onTap;
  final Widget? trailing;
  final String? trailingText;
  final Color? titleColor;
  final Color? chevronColor;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: isLoading ? null : onTap,
      elevated: false,
      bordered: false,
      padding: EdgeInsets.zero,
      borderRadius: AppStyle.borderRadiusListCard,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
        child: Row(
          children: [
            Container(
              width: 35,
              height: 35,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color:
                    tint == AppColors.primary ? AppColors.primaryLight : tint,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Image.asset(
                asset,
                width: 18,
                height: 18,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.high,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: AppTheme.body(
                  color: titleColor ?? AppColors.textPrimary,
                  weight: FontWeight.w500,
                ).copyWith(fontSize: AppStyle.fontBody),
              ),
            ),
            if (trailing != null) ...[
              trailing!,
            ] else ...[
              if (trailingText != null) ...[
                Text(
                  trailingText!,
                  style: AppTheme.caption(color: AppColors.textMuted).copyWith(
                    fontSize: AppStyle.fontCaption - 1,
                  ),
                ),
                const SizedBox(width: AppStyle.spaceXs),
              ],
              Icon(
                LucideIcons.chevron_right,
                size: 18,
                color: chevronColor ?? AppColors.textMuted,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
