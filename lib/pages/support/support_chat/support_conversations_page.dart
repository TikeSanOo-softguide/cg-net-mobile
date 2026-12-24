import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../components/app_curved_scaffold/app_curved_scaffold.dart';
import '../../../components/app_input/app_input.dart';
import '../../../components/quick_action_icon_chip/quick_action_icon_chip.dart';
import '../../../core/locale/app_locale_provider.dart';
import '../../../core/router/route_names/route_names.dart';
import '../../../core/theme/app_colors/app_colors.dart';
import '../../../core/theme/app_style/app_style.dart';
import '../../../core/theme/app_theme/app_theme.dart';
import 'support_conversation_tile.dart';
import 'support_conversations_controller.dart';
import '../../../core/router/app_navigation.dart';

class SupportConversationsPage extends ConsumerStatefulWidget {
  const SupportConversationsPage({super.key});

  @override
  ConsumerState<SupportConversationsPage> createState() =>
      _SupportConversationsPageState();
}

class _SupportConversationsPageState
    extends ConsumerState<SupportConversationsPage> {
  final _searchController = TextEditingController();
  bool _isFirstLoad = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final controller =
          ref.read(supportConversationsControllerProvider.notifier);
      unawaited(
        controller.loadLastMessageTimes().whenComplete(() {
          if (mounted) setState(() => _isFirstLoad = false);
        }),
      );
      unawaited(controller.startRealtime());
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(appLocaleProvider);
    final state = ref.watch(supportConversationsControllerProvider);
    final controller =
        ref.read(supportConversationsControllerProvider.notifier);
    final conversations = [
      SupportConversationItem(
        type: SupportChatType.bot,
        title: 'support.bot_chat_title',
        preview: 'support.bot_chat_description',
        lastMessage: state.lastMessages[SupportChatType.bot],
        lastMessageAt: state.lastMessageTimes[SupportChatType.bot],
        unreadCount: state.unreadCounts[SupportChatType.bot] ?? 0,
      ),
      SupportConversationItem(
        type: SupportChatType.staff,
        title: 'support.staff_chat_title',
        preview: 'support.staff_chat_description',
        lastMessage: state.lastMessages[SupportChatType.staff],
        lastMessageAt: state.lastMessageTimes[SupportChatType.staff],
        unreadCount: state.unreadCounts[SupportChatType.staff] ?? 0,
      ),
    ];
    final filteredConversations = state.filterConversations(
      conversations,
      localizedSearchText: {
        for (final conversation in conversations)
          conversation.type:
              '${conversation.title.tr()} ${conversation.preview.tr()} '
                  '${conversation.lastMessage?.text ?? ''}',
      },
    );

    return AppCurvedScaffold(
      key: ValueKey('support-conversations-$locale'),
      title: Text('support.chat_list_title'.tr()),
      showBack: false,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            child: AppInput(
              controller: _searchController,
              label: 'common.search'.tr(),
              textInputAction: TextInputAction.search,
              reserveErrorSpace: false,
              compact: true,
              prefixIcon:
                  _searchController.text.isEmpty ? LucideIcons.search : null,
              suffix: _searchController.text.isEmpty
                  ? null
                  : AppInput.iconChip(
                      icon: LucideIcons.x,
                      onTap: () {
                        _searchController.clear();
                        controller.setSearchQuery('');
                        setState(() {});
                      },
                    ),
              onChanged: (value) {
                controller.setSearchQuery(value);
                setState(() {});
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
            child: Row(
              children: [
                Expanded(
                  child: _filterTab(
                    label: 'common.filter_all'.tr(),
                    filter: SupportConversationFilter.all,
                    selected: state.filter,
                    onSelected: controller.setFilter,
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: _filterTab(
                    label: 'support.filter_bot'.tr(),
                    filter: SupportConversationFilter.bot,
                    selected: state.filter,
                    onSelected: controller.setFilter,
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: _filterTab(
                    label: 'support.filter_staff'.tr(),
                    filter: SupportConversationFilter.staff,
                    selected: state.filter,
                    onSelected: controller.setFilter,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: filteredConversations.isEmpty
                ? _emptyState(
                    isFiltered: state.searchQuery.isNotEmpty ||
                        state.filter != SupportConversationFilter.all,
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                    itemCount: filteredConversations.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 6),
                    itemBuilder: (context, index) {
                      final conversation = filteredConversations[index];
                      return SupportConversationTile(
                        conversation: conversation,
                        isLoading: _isFirstLoad,
                        onTap: () async {
                          controller.markViewed(conversation.type);
                          await context.pushNamedSafe(
                            RouteNames.supportNewChat,
                            queryParameters: {
                              'channel': conversation.type.name,
                            },
                          );
                          if (!mounted) return;
                          unawaited(
                            controller.loadLastMessageTimes(),
                          );
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _filterTab({
    required String label,
    required SupportConversationFilter filter,
    required SupportConversationFilter selected,
    required ValueChanged<SupportConversationFilter> onSelected,
  }) {
    final isSelected = filter == selected;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onSelected(filter),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary : AppColors.surface,
          borderRadius: AppStyle.borderRadiusInput,
        ),
        alignment: Alignment.center,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            maxLines: 1,
            textAlign: TextAlign.center,
            style: AppTheme.english(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: isSelected ? AppColors.onPrimary : AppColors.textMuted,
              height: AppTheme.lineHeightMyanmarSafe,
              letterSpacing: 0,
            ),
          ),
        ),
      ),
    );
  }

  Widget _emptyState({required bool isFiltered}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const QuickActionIconChip(
              asset: QuickActionIconChip.supportStaffAsset,
              background: AppColors.primaryLight,
              tint: AppColors.primary,
              size: 35,
              iconSize: 22,
            ),
            const SizedBox(height: 12),
            Text(
              isFiltered
                  ? 'support.no_matching_conversations'.tr()
                  : 'support.empty_title'.tr(),
              textAlign: TextAlign.center,
              style: AppTheme.body(weight: FontWeight.w600),
            ),
            if (!isFiltered) ...[
              const SizedBox(height: 6),
              Text(
                'support.empty_body'.tr(),
                textAlign: TextAlign.center,
                style: AppTheme.bodySecondary(color: AppColors.textSecondary),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
