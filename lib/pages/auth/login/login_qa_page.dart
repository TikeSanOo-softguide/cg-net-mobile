import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../components/app_card/app_card.dart';
import '../../../components/app_curved_scaffold/app_curved_scaffold.dart';
import '../../../components/offline_notice_bar/offline_notice_bar.dart';
import '../../../core/locale/app_locale_provider.dart';
import '../../../core/network/offline_navigation.dart';
import '../../../core/theme/app_colors/app_colors.dart';
import '../../../core/theme/app_style/app_style.dart';
import '../../../core/theme/app_theme/app_theme.dart';
import '../../../data/settings/general_setting_repository.dart';
import 'login_controller.dart';

class LoginQaPage extends ConsumerWidget {
  const LoginQaPage({super.key});

  static const _items = [
    'login.qa_q1',
    'login.qa_a1',
    'login.qa_q2',
    'login.qa_a2',
    'login.qa_q3',
    'login.qa_a3',
    'login.qa_q4',
    'login.qa_a4',
  ];

  static TextStyle get _bodyStyle => AppTheme.english(
        fontSize: 15,
        fontWeight: FontWeight.w400,
        color: AppColors.textSecondary,
        height: AppTheme.lineHeightMyanmarSafe,
      );

  static TextStyle get _titleStyle => AppTheme.english(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: AppColors.primary,
        height: AppTheme.lineHeightMyanmarSafe,
      );

  static Widget _hotlineContent(List<SupportContactModel> items) {
    final hotlineNumbers = <(CountryDial, String)>[];

    for (final contact in items) {
      final digits = contact.phone.replaceAll(RegExp(r'\D'), '');
      final country = CountryDial.fromPhoneNumber(contact.phone) ??
          (digits.startsWith('09') ? CountryDial.myanmar : null);
      if (country == null) continue;

      final localNumber = digits.startsWith('09')
          ? digits.substring(1)
          : digits.substring(country.dialCodeDigits.length);
      hotlineNumbers.add((country, localNumber));
    }

    if (hotlineNumbers.isEmpty) return const SizedBox.shrink();

    return _HotlineSection(
      hotlines: hotlineNumbers,
      bodyStyle: _bodyStyle,
    );
  }

  static Widget _remoteErrorState(
    Object error, {
    required VoidCallback onRetry,
    required String recoveryKey,
  }) {
    if (isUnreachableError(error)) {
      return OfflineEmptyState(scrollable: false, onRetry: onRetry);
    }
    if (isServerUnavailableError(error)) {
      return ServerUnavailableEmptyState(
        scrollable: false,
        recoveryKey: recoveryKey,
        onRetry: onRetry,
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('common.error'.tr(), style: _bodyStyle),
          TextButton(
            onPressed: onRetry,
            child: Text('common.retry'.tr()),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final localeCode = ref.watch(appLocaleProvider);
    final faqAsync = ref.watch(faqProvider);
    final supportContactsAsync = ref.watch(supportContactProvider);
    final _ = context.locale;

    Object? faqError;
    final faqItems = faqAsync.when(
      data: (items) {
        if (items.isEmpty) {
          return <_QaItemData>[];
        }

        return items
            .map(
              (item) => _QaItemData(
                question: item.titleFor(localeCode),
                answer: item.descriptionFor(localeCode),
              ),
            )
            .toList();
      },
      loading: () => <_QaItemData>[],
      error: (error, __) {
        faqError = error;
        return <_QaItemData>[];
      },
    );

    final cachedContacts = supportContactsAsync.valueOrNull;
    Object? contactsError;
    final hotlineContent = cachedContacts != null
        ? _hotlineContent(cachedContacts)
        : supportContactsAsync.when(
            data: _hotlineContent,
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, __) {
              contactsError = error;
              return _remoteErrorState(
                error,
                recoveryKey: 'login-qa-contacts',
                onRetry: () => ref.invalidate(supportContactProvider),
              );
            },
          );

    final combinedError =
        faqError != null && contactsError != null ? faqError : null;

    final qaWidgets = faqError != null
        ? [
            _remoteErrorState(
              faqError!,
              recoveryKey: 'login-qa-faq',
              onRetry: () => ref.invalidate(faqProvider),
            ),
          ]
        : faqItems.isNotEmpty
            ? faqItems
                .map(
                  (item) => _QaItem(
                    question: item.question,
                    answer: item.answer,
                    titleStyle: _titleStyle,
                    bodyStyle: _bodyStyle,
                  ),
                )
                .toList()
            : [
                for (var i = 0; i < _items.length; i += 2)
                  _QaItem(
                    question: _items[i].tr(),
                    answer: _items[i + 1].tr(),
                    titleStyle: _titleStyle,
                    bodyStyle: _bodyStyle,
                  ),
              ];

    return AppCurvedScaffold(
      key: ValueKey('login-qa-$localeCode'),
      title: Text(
        'login.qa_title'.tr(),
        style: AppTheme.english(
          fontSize: AppStyle.fontTopBarTitle - 1,
          fontWeight: FontWeight.w600,
          color: AppColors.primary,
          height: AppTheme.lineHeightMyanmarSafe,
        ),
      ),
      showBack: true,
      onBack: () => context.pop(),
      body: combinedError != null
          ? LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Center(
                    child: _remoteErrorState(
                      combinedError,
                      recoveryKey: 'login-qa',
                      onRetry: () {
                        ref.invalidate(faqProvider);
                        ref.invalidate(supportContactProvider);
                      },
                    ),
                  ),
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                AppCard(
                  elevated: false,
                  bordered: false,
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(8),
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _QaSectionHeading(
                        icon: Icons.help_outline,
                        title: 'login.qa_title'.tr(),
                        subtitle: 'login.qa_subtitle'.tr(),
                      ),
                      const SizedBox(height: 10),
                      for (var i = 0; i < qaWidgets.length; i++) ...[
                        qaWidgets[i],
                        if (i != qaWidgets.length - 1)
                          const Divider(
                              height: 1, color: AppColors.borderLight),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 2),
                AppCard(
                  elevated: false,
                  bordered: false,
                  borderRadius: BorderRadius.circular(8),
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _QaSectionHeading(
                        icon: LucideIcons.headset,
                        title: 'login.hotline_title'.tr(),
                      ),
                      const SizedBox(height: 10),
                      hotlineContent,
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

class _QaItemData {
  const _QaItemData({
    required this.question,
    required this.answer,
  });

  final String question;
  final String answer;
}

class _QaItem extends StatefulWidget {
  const _QaItem({
    required this.question,
    required this.answer,
    required this.titleStyle,
    required this.bodyStyle,
  });

  final String question;
  final String answer;
  final TextStyle titleStyle;
  final TextStyle bodyStyle;

  @override
  State<_QaItem> createState() => _QaItemState();
}

class _QaItemState extends State<_QaItem> {
  bool _isExpanded = false;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => setState(() => _isExpanded = !_isExpanded),
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.help_outline,
                    size: 17,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    widget.question,
                    style: widget.titleStyle.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Icon(
                  _isExpanded
                      ? LucideIcons.chevron_up
                      : LucideIcons.chevron_down,
                  size: 18,
                  color: AppColors.textMuted,
                ),
              ],
            ),
            if (_isExpanded) ...[
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  widget.answer,
                  style: widget.bodyStyle.copyWith(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _QaSectionHeading extends StatelessWidget {
  const _QaSectionHeading({
    required this.icon,
    required this.title,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36,
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.accent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 20, color: AppColors.primary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: AppTheme.english(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                  height: AppTheme.lineHeightMyanmarSafe,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 3),
                Text(subtitle!, style: _QaHeadingStyles.subtitle),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _QaHeadingStyles {
  static final subtitle = AppTheme.english(
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
    height: AppTheme.lineHeightMyanmarSafe,
  );
}

class _HotlineSection extends StatelessWidget {
  const _HotlineSection({
    required this.hotlines,
    required this.bodyStyle,
  });
  static const _viberIconAsset = 'assets/images/settings/viber.png';
  static const _telegramIconAsset = 'assets/images/settings/telegram.png';
  static const _phoneIconAsset = 'assets/images/settings/phone.png';

  final List<(CountryDial, String)> hotlines;
  final TextStyle bodyStyle;

  Future<void> _openContactDialog(
    BuildContext context, {
    required CountryDial country,
    required String localNumber,
  }) async {
    final displayNumber = '${country.dialCode} $localNumber';
    final digits = displayNumber.replaceAll(
      RegExp(r'[^\d+]'),
      '',
    );
    final telDigits = digits.replaceAll('+', '');

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: AppColors.surface,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          insetPadding: const EdgeInsets.symmetric(horizontal: 44),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'login.contact_via'.tr(),
                  textAlign: TextAlign.center,
                  style: AppTheme.english(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                    height: 1.3,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  displayNumber,
                  textAlign: TextAlign.center,
                  style: AppTheme.english(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textMuted,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    Expanded(
                      child: _ContactOption(
                        imageAsset: _phoneIconAsset,
                        label: 'login.contact_phone'.tr(),
                        onTap: () async {
                          Navigator.pop(dialogContext);

                          await _launchUri(
                            context,
                            Uri(
                              scheme: 'tel',
                              path: digits,
                            ),
                          );
                        },
                      ),
                    ),
                    Expanded(
                      child: _ContactOption(
                        imageAsset: _viberIconAsset,
                        label: 'login.contact_viber'.tr(),
                        onTap: () async {
                          Navigator.pop(dialogContext);

                          await _launchUri(
                            context,
                            Uri.parse('viber://chat?number=$telDigits'),
                            fallbackUrl: 'https://www.viber.com/',
                          );
                        },
                      ),
                    ),
                    Expanded(
                      child: _ContactOption(
                        imageAsset: _telegramIconAsset,
                        label: 'login.contact_telegram'.tr(),
                        onTap: () async {
                          Navigator.pop(dialogContext);

                          await _launchUri(
                            context,
                            Uri.parse(
                              'https://t.me/+$telDigits',
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<bool> _tryLaunch(Uri uri) async {
    try {
      return await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      return false;
    }
  }

  Future<void> _launchUri(
    BuildContext context,
    Uri uri, {
    String? fallbackUrl,
  }) async {
    var launched = await _tryLaunch(uri);

    if (!launched && fallbackUrl != null) {
      launched = await _tryLaunch(
        Uri.parse(fallbackUrl),
      );
    }

    if (!launched && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'login.contact_error'.tr(),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final entry in hotlines)
          Padding(
            padding: const EdgeInsets.symmetric(
              vertical: AppStyle.spaceXs,
            ),
            child: InkWell(
              onTap: () => _openContactDialog(
                context,
                country: entry.$1,
                localNumber: entry.$2,
              ),
              borderRadius: AppStyle.borderRadiusInput,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppStyle.spaceSm,
                  vertical: AppStyle.spaceXs,
                ),
                child: Row(
                  children: [
                    Text(
                      entry.$1.flag,
                      style: AppTheme.english(
                        fontSize: AppStyle.fontBodyLg,
                        height: AppTheme.lineHeightMyanmarSafe,
                      ),
                    ),
                    const SizedBox(width: AppStyle.spaceSm),
                    Text(
                      entry.$1.dialCode,
                      style: bodyStyle.copyWith(
                        fontWeight: FontWeight.w500,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(width: AppStyle.spaceSm),
                    Expanded(
                      child: Text(
                        entry.$2,
                        style: bodyStyle.copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const Icon(
                      LucideIcons.chevron_right,
                      size: 16,
                      color: AppColors.textMuted,
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _ContactOption extends StatelessWidget {
  const _ContactOption({
    required this.imageAsset,
    required this.label,
    required this.onTap,
  });

  final String imageAsset;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: AppStyle.borderRadiusInput,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppStyle.spaceXs,
          vertical: AppStyle.spaceXs,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: AppStyle.iconBox,
              height: AppStyle.iconBox,
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: AppStyle.borderRadiusInput,
              ),
              child: Center(
                child: Image.asset(
                  imageAsset,
                  width: AppStyle.iconSize,
                  height: AppStyle.iconSize,
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.high,
                ),
              ),
            ),
            const SizedBox(height: AppStyle.spaceXs),
            Text(
              label,
              textAlign: TextAlign.center,
              style: AppTheme.caption(
                color: AppColors.textPrimary,
              ).copyWith(fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ),
    );
  }
}
