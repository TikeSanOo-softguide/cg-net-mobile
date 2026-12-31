import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../components/app_card/app_card.dart';
import '../../../components/app_curved_scaffold/app_curved_scaffold.dart';
import '../../../components/inbox_category_icon/inbox_category_icon.dart';
import '../../../components/offline_notice_bar/offline_notice_bar.dart';
import '../../../components/app_refresh_indicator/app_refresh_indicator.dart';
import '../../../components/quick_action_icon_chip/quick_action_icon_chip.dart';
import '../../../core/network/api_error_text.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/offline_navigation.dart';
import '../../../core/theme/app_colors/app_colors.dart';
import '../../../core/theme/app_style/app_style.dart';
import '../../../core/theme/app_theme/app_theme.dart';
import '../../../core/utils/api_field_error.dart';
import '../../../core/utils/loading_helper.dart';
import '../../../core/widgets/shimmer/shimmer.dart';
import '../../../models/notification_preferences_model/notification_preferences_model.dart';
import '../../../models/user_model/user_model.dart';
import 'notification_preferences_controller.dart';

class NotificationPreferencesPage extends ConsumerStatefulWidget {
  const NotificationPreferencesPage({super.key});

  @override
  ConsumerState<NotificationPreferencesPage> createState() =>
      _NotificationPreferencesPageState();
}

class _NotificationPreferencesPageState
    extends ConsumerState<NotificationPreferencesPage> {
  @override
  Widget build(BuildContext context) {
    final preferencesAsync =
        ref.watch(notificationPreferencesControllerProvider);
    final controller =
        ref.read(notificationPreferencesControllerProvider.notifier);

    return AppCurvedScaffold(
      title: Text('profile.notifications_title'.tr()),
      showBack: true,
      body: AppRefreshIndicator(
        recoveryKey: 'notification-preferences',
        onRefresh: controller.reload,
        child: preferencesAsync.when(
          data: (preferences) => _preferencesList(
            context,
            controller,
            preferences,
          ),
          loading: () => const _NotificationPreferencesSkeleton(),
          error: (error, stackTrace) {
            if (isOfflineError(error)) {
              return OfflineEmptyState(
                onRetry: () => controller.reload(),
              );
            }
            if (isServerUnavailableError(error)) {
              return ServerUnavailableEmptyState(
                recoveryKey: 'notification-preferences',
                onRetry: () => controller.reload(),
              );
            }
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    error is ApiException
                        ? apiErrorOrFallback(error)
                        : 'profile.notifications_load_failed'.tr(),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => controller.reload(),
                    child: Text('common.retry'.tr()),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _preferencesList(
    BuildContext context,
    NotificationPreferencesController controller,
    NotificationPreferencesModel preferences,
  ) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 24),
      children: [
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          borderRadius: AppStyle.borderRadiusLg,
          child: Column(
            children: [
              _NotificationPreferenceTile(
                icon: const InboxCategoryIcon(
                  category: InboxCategory.announcement,
                  size: 32,
                  iconSize: 18,
                ),
                title: 'profile.announcements_notifications'.tr(),
                value: preferences.announcements,
                onChanged: (value) => _save(
                  context,
                  () => controller.setAnnouncements(value),
                ),
              ),
              const _PreferenceDivider(),
              _NotificationPreferenceTile(
                icon: const InboxCategoryIcon(
                  category: InboxCategory.system,
                  size: 32,
                  iconSize: 18,
                ),
                title: 'profile.system_notifications'.tr(),
                value: preferences.system,
                onChanged: (value) => _save(
                  context,
                  () => controller.setSystem(value),
                ),
              ),
              const _PreferenceDivider(),
              _NotificationPreferenceTile(
                icon: const InboxCategoryIcon(
                  category: InboxCategory.promotion,
                  size: 32,
                  iconSize: 18,
                ),
                title: 'profile.promotion_notifications'.tr(),
                value: preferences.promotion,
                onChanged: (value) => _save(
                  context,
                  () => controller.setPromotion(value),
                ),
              ),
              const _PreferenceDivider(),
              _NotificationPreferenceTile(
                icon: const QuickActionIconChip(
                  asset: 'assets/images/profile/notification.png',
                  background: AppColors.primaryLight,
                  size: 32,
                  iconSize: 18,
                ),
                title: 'profile.general_notifications'.tr(),
                value: preferences.general,
                onChanged: (value) => _save(
                  context,
                  () => controller.setGeneral(value),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _save(
    BuildContext context,
    Future<void> Function() update,
  ) async {
    try {
      await LoadingHelper.runWithLoading(update);
    } on ApiException catch (error) {
      if (!context.mounted) return;
      await showApiErrorModal(context, error);
    } catch (error) {
      if (!context.mounted) return;
      await showApiErrorModal(context, error);
    }
  }
}

class _NotificationPreferencesSkeleton extends StatelessWidget {
  const _NotificationPreferencesSkeleton();

  @override
  Widget build(BuildContext context) {
    final card = ShimmerConfig.card(Theme.of(context).brightness);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 24),
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: card,
            borderRadius: AppStyle.borderRadiusLg,
          ),
          child: AppShimmer(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Column(
                children: [
                  for (var index = 0; index < 4; index++) ...[
                    const SizedBox(
                      height: 56,
                      child: Row(
                        children: [
                          ShimmerText(width: 32, height: 32, borderRadius: 16),
                          SizedBox(width: 12),
                          Expanded(
                            child: ShimmerText(
                              width: 160,
                              height: 14,
                              borderRadius: 4,
                            ),
                          ),
                          SizedBox(width: 12),
                          ShimmerText(width: 36, height: 20, borderRadius: 10),
                        ],
                      ),
                    ),
                    if (index < 3)
                      const Divider(
                        height: 1,
                        thickness: 1,
                        color: AppColors.borderLight,
                        indent: 44,
                      ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _NotificationPreferenceTile extends StatelessWidget {
  const _NotificationPreferenceTile({
    required this.icon,
    required this.title,
    required this.value,
    required this.onChanged,
  });

  final Widget icon;
  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      child: Row(
        children: [
          icon,
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              style: AppTheme.body(
                weight: FontWeight.w500,
              ),
            ),
          ),
          Transform.scale(
            scale: 0.72,
            alignment: Alignment.centerRight,
            child: Switch(
              value: value,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }
}

class _PreferenceDivider extends StatelessWidget {
  const _PreferenceDivider();

  @override
  Widget build(BuildContext context) {
    return const Divider(
      height: 1,
      thickness: 1,
      color: AppColors.borderLight,
      indent: 44,
    );
  }
}
