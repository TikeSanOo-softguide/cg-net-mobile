import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../components/app_card/app_card.dart';
import '../../../components/app_curved_scaffold/app_curved_scaffold.dart';
import '../../../components/app_logo/app_logo.dart';
import '../../../components/app_refresh_indicator/app_refresh_indicator.dart';
import '../../../components/offline_notice_bar/offline_notice_bar.dart';
import '../../../components/page_skeletons/about_skeleton.dart';
import '../../../core/locale/app_locale_provider.dart';
import '../../../core/network/api_error_text.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/offline_navigation.dart';
import '../../../core/theme/app_colors/app_colors.dart';
import '../../../core/theme/app_style/app_style.dart';
import '../../../core/theme/app_theme/app_theme.dart';
import '../../../core/utils/version_check/version_check.dart';
import 'about_app_controller.dart';

class AboutAppPage extends ConsumerWidget {
  const AboutAppPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appVersion = ref.watch(aboutAppVersionProvider);
    final installedVersion = ref.watch(packageInfoProvider);
    final languageCode = ref.watch(appLocaleProvider);

    return AppCurvedScaffold(
      title: Text('profile.about_title'.tr()),
      showBack: true,
      body: SafeArea(
        top: false,
        child: AppRefreshIndicator(
          onRefresh: () async {
            ref.invalidate(aboutAppVersionProvider);
            await ref.read(aboutAppVersionProvider.future);
          },
          child: appVersion.when(
            loading: () => _aboutList(context, const AboutVersionSkeleton()),
            error: (error, _) => _LoadError(
              error: error,
              onRetry: () => ref.invalidate(aboutAppVersionProvider),
            ),
            data: (info) => _aboutList(
              context,
              _VersionContent(
                info: info,
                installedVersion: installedVersion.valueOrNull?.version,
                appName: installedVersion.valueOrNull?.appName ?? 'Chen Guang',
                languageCode: languageCode,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _aboutList(BuildContext context, Widget child) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
      children: [child],
    );
  }
}

class _VersionContent extends StatelessWidget {
  const _VersionContent({
    required this.info,
    required this.installedVersion,
    required this.appName,
    required this.languageCode,
  });

  final AppVersionInfo info;
  final String? installedVersion;
  final String appName;
  final String languageCode;

  @override
  Widget build(BuildContext context) {
    final releaseDate = info.createdAt == null
        ? null
        : DateFormat.yMMMd(languageCode).format(info.createdAt!);
    final notes = info
        .releaseNotes(languageCode)
        .split(RegExp(r'\r?\n'))
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _OverviewCard(
          appName: appName,
          version: info.version,
          installedVersion: installedVersion,
          forceUpdate: info.forceUpdate,
          platformLabel: info.platform == 'ios'
              ? 'profile.platform_ios'.tr()
              : 'profile.platform_android'.tr(),
          minimumVersion: info.minimumVersion,
          releaseDate: releaseDate,
        ),
        const SizedBox(height: 8),
        _ReleaseNotesCard(notes: notes),
      ],
    );
  }
}

class _OverviewCard extends StatelessWidget {
  const _OverviewCard({
    required this.appName,
    required this.version,
    required this.installedVersion,
    required this.forceUpdate,
    required this.platformLabel,
    required this.minimumVersion,
    required this.releaseDate,
  });

  final String appName;
  final String version;
  final String? installedVersion;
  final bool forceUpdate;
  final String platformLabel;
  final String minimumVersion;
  final String? releaseDate;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      elevated: false,
      bordered: false,
      borderRadius: AppStyle.borderRadiusListCard,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const AppLogo(size: 42, borderRadius: 10),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      appName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.english(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                        height: AppStyle.lineHeightTitle,
                        letterSpacing: -0.1,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'profile.latest_version'.tr(),
                      style: AppTheme.english(
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                        color: AppColors.textMuted,
                        height: AppStyle.lineHeightCaption,
                        letterSpacing: 0,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                version,
                style: AppTheme.english(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                  height: 1.2,
                  letterSpacing: -0.4,
                ),
              ),
            ],
          ),
          if (installedVersion != null || forceUpdate) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (installedVersion != null)
                  _Tag(
                    icon: Icons.check_circle_outline_rounded,
                    label:
                        '${'profile.installed_version'.tr()} · $installedVersion',
                    backgroundColor: AppColors.primarySoft,
                    foregroundColor: AppColors.primary,
                  ),
                if (forceUpdate)
                  const _Tag(
                    icon: Icons.system_update_alt_rounded,
                    label: null,
                    labelKey: 'profile.force_update',
                    backgroundColor: AppColors.accent,
                    foregroundColor: AppColors.onAccent,
                  ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          const Divider(height: 1, color: AppColors.borderLight),
          _DetailRow(
            icon: Icons.phone_android_rounded,
            label: 'profile.platform'.tr(),
            value: platformLabel,
          ),
          const Divider(height: 1, color: AppColors.borderLight),
          _DetailRow(
            icon: Icons.verified_outlined,
            label: 'profile.minimum_version'.tr(),
            value: minimumVersion,
          ),
          if (releaseDate != null) ...[
            const Divider(height: 1, color: AppColors.borderLight),
            _DetailRow(
              icon: Icons.event_outlined,
              label: 'profile.release_date'.tr(),
              value: releaseDate!,
            ),
          ],
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({
    required this.icon,
    this.label,
    this.labelKey,
    required this.backgroundColor,
    required this.foregroundColor,
  }) : assert(label != null || labelKey != null);

  final IconData icon;
  final String? label;
  final String? labelKey;
  final Color backgroundColor;
  final Color foregroundColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: foregroundColor),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label ?? labelKey!.tr(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.english(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: foregroundColor,
                height: AppStyle.lineHeightCaption,
                letterSpacing: 0,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Icon(icon, size: 17, color: AppColors.textMuted),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: AppTheme.english(
                fontSize: 14.5,
                fontWeight: FontWeight.w400,
                color: AppColors.textSecondary,
                height: AppStyle.lineHeightBody,
                letterSpacing: 0,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            value,
            textAlign: TextAlign.right,
            style: AppTheme.english(
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
              height: AppStyle.lineHeightBody,
              letterSpacing: 0,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReleaseNotesCard extends StatelessWidget {
  const _ReleaseNotesCard({required this.notes});

  final List<String> notes;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      elevated: false,
      bordered: false,
      borderRadius: AppStyle.borderRadiusListCard,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (notes.isNotEmpty) ...[
            Row(
              children: [
                const Icon(
                  Icons.notes_rounded,
                  size: 17,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'profile.release_notes'.tr(),
                    style: AppTheme.english(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                      height: AppStyle.lineHeightTitle,
                      letterSpacing: 0,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            const Divider(height: 1, color: AppColors.borderLight),
            const SizedBox(height: 12),
            for (var i = 0; i < notes.length; i++)
              Padding(
                padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
                child: Text(
                  notes[i],
                  style: AppTheme.english(
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    color: AppColors.textSecondary,
                    height: 1.5,
                    letterSpacing: 0,
                  ),
                ),
              ),
            const SizedBox(height: 14),
            const Divider(height: 1, color: AppColors.borderLight),
          ],
          const _CreditsFooter(),
        ],
      ),
    );
  }
}

class _CreditsFooter extends StatelessWidget {
  const _CreditsFooter();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _CreditRow(
          labelKey: 'profile.icon_credits',
          linkLabel: 'Flaticon.com',
          url: 'https://www.flaticon.com',
        ),
        Divider(height: 1, color: AppColors.borderLight),
        _CreditRow(
          labelKey: 'profile.illustration_credits',
          linkLabel: 'Storyset.com',
          url: 'https://storyset.com',
        ),
      ],
    );
  }
}

class _CreditRow extends StatelessWidget {
  const _CreditRow({
    required this.labelKey,
    required this.linkLabel,
    required this.url,
  });

  final String labelKey;
  final String linkLabel;
  final String url;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(
              labelKey.tr(),
              style: AppTheme.english(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: AppColors.textMuted,
                height: AppStyle.lineHeightCaption,
                letterSpacing: 0,
              ),
            ),
          ),
          const SizedBox(width: 12),
          InkWell(
            onTap: () async {
              await launchUrl(
                Uri.parse(url),
                mode: LaunchMode.externalApplication,
              );
            },
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    linkLabel,
                    style: AppTheme.english(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                      height: AppStyle.lineHeightCaption,
                      letterSpacing: 0,
                    ),
                  ),
                  const SizedBox(width: 3),
                  const Icon(
                    Icons.open_in_new_rounded,
                    size: 13,
                    color: AppColors.primary,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    if (isOfflineError(error)) {
      return OfflineEmptyState(onRetry: onRetry);
    }
    if (isServerUnavailableError(error)) {
      return ServerUnavailableEmptyState(
        recoveryKey: 'about-app',
        onRetry: onRetry,
      );
    }
    final message = error is ApiException
        ? apiErrorOrFallback(error)
        : 'profile.version_load_failed'.tr();
    return Center(
      child: AppCard(
        elevated: false,
        bordered: false,
        borderRadius: AppStyle.borderRadiusLg,
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: Text('common.retry'.tr()),
            ),
          ],
        ),
      ),
    );
  }
}
