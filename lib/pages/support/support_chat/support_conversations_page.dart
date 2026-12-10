import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../components/app_curved_scaffold/app_curved_scaffold.dart';
import '../../../core/locale/app_locale_provider.dart';
import '../../../core/router/route_names/route_names.dart';
import '../../../core/theme/app_colors/app_colors.dart';
import '../../../core/theme/app_theme/app_theme.dart';
import 'support_conversation_tile.dart';
import 'support_conversations_controller.dart';

class SupportConversationsPage extends ConsumerStatefulWidget {
  const SupportConversationsPage({super.key});

  @override
  ConsumerState<SupportConversationsPage> createState() =>
      _SupportConversationsPageState();
}

class _SupportConversationsPageState
    extends ConsumerState<SupportConversationsPage> {
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(
          ref
              .read(supportConversationsControllerProvider.notifier)
              .loadLastMessageTimes(),
        );
      }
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
        lastMessageAt: state.lastMessageTimes[SupportChatType.bot],
      ),
      SupportConversationItem(
        type: SupportChatType.staff,
        title: 'support.staff_chat_title',
        preview: 'support.staff_chat_description',
        lastMessageAt: state.lastMessageTimes[SupportChatType.staff],
      ),
    ];
    final filteredConversations = state.filterConversations(
      conversations,
      localizedSearchText: {
        for (final conversation in conversations)
          conversation.type:
              '${conversation.title.tr()} ${conversation.preview.tr()}',
      },
    );

    return AppCurvedScaffold(
      key: ValueKey('support-conversations-$locale'),
      title: Text('support.chat_list_title'.tr()),
      showBack: false,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: SizedBox(
              height: 44,
              child: TextField(
                controller: _searchController,
                onChanged: controller.setSearchQuery,
                decoration: InputDecoration(
                  hintText: 'common.search'.tr(),
                  prefixIcon: const Icon(LucideIcons.search, size: 18),
                  prefixIconConstraints: const BoxConstraints(
                    minWidth: 40,
                    minHeight: 40,
                  ),
                  suffixIcon: _searchController.text.isEmpty
                      ? null
                      : IconButton(
                          constraints: const BoxConstraints.tightFor(
                            width: 40,
                            height: 40,
                          ),
                          padding: EdgeInsets.zero,
                          tooltip: 'common.close'.tr(),
                          onPressed: () {
                            _searchController.clear();
                            controller.setSearchQuery('');
                          },
                          icon: const Icon(LucideIcons.x, size: 18),
                        ),
                  suffixIconConstraints: const BoxConstraints(
                    minWidth: 40,
                    minHeight: 40,
                  ),
                  isDense: true,
                  filled: true,
                  fillColor: AppColors.surface,
                  contentPadding: const EdgeInsets.symmetric(vertical: 8),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.primary),
                  ),
                ),
              ),
            ),
          ),
          SizedBox(
            height: 42,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              children: [
                _filterChip(
                  label: 'common.filter_all'.tr(),
                  filter: SupportConversationFilter.all,
                  selected: state.filter,
                  onSelected: controller.setFilter,
                ),
                _filterChip(
                  label: 'support.filter_bot'.tr(),
                  filter: SupportConversationFilter.bot,
                  selected: state.filter,
                  onSelected: controller.setFilter,
                ),
                _filterChip(
                  label: 'support.filter_staff'.tr(),
                  filter: SupportConversationFilter.staff,
                  selected: state.filter,
                  onSelected: controller.setFilter,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: filteredConversations.isEmpty
                ? _emptyState(
                    isFiltered: state.searchQuery.isNotEmpty ||
                        state.filter != SupportConversationFilter.all,
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                    itemCount: filteredConversations.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final conversation = filteredConversations[index];
                      return SupportConversationTile(
                        conversation: conversation,
                        onTap: () async {
                          await context.pushNamed(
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

  Widget _filterChip({
    required String label,
    required SupportConversationFilter filter,
    required SupportConversationFilter selected,
    required ValueChanged<SupportConversationFilter> onSelected,
  }) {
    final isSelected = filter == selected;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: isSelected,
        onSelected: (_) => onSelected(filter),
        selectedColor: AppColors.primary,
        backgroundColor: AppColors.surface,
        side: BorderSide(
          color: isSelected ? AppColors.primary : AppColors.border,
        ),
        labelStyle: AppTheme.captionSm(
          color: isSelected ? AppColors.onPrimary : AppColors.textSecondary,
        ),
        showCheckmark: false,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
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
            const Icon(
              LucideIcons.messages_square,
              size: 42,
              color: AppColors.textMuted,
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
