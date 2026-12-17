import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../components/app_card/app_card.dart';
import '../../../components/quick_action_icon_chip/quick_action_icon_chip.dart';
import '../../../core/theme/app_colors/app_colors.dart';
import '../../../core/theme/app_style/app_style.dart';
import '../../../core/theme/app_theme/app_theme.dart';
import 'support_conversations_controller.dart';

class SupportConversationTile extends StatelessWidget {
  const SupportConversationTile({
    super.key,
    required this.conversation,
    required this.onTap,
    this.isLoading = false,
  });

  final SupportConversationItem conversation;
  final VoidCallback onTap;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final isBot = conversation.type == SupportChatType.bot;
    final title = context.tr(conversation.title);
    final fallbackPreview =
        context.tr(conversation.preview).replaceAll(RegExp(r'\s+'), ' ').trim();
    final lastMessage = conversation.lastMessage;
    final messageText =
        lastMessage?.text.replaceAll(RegExp(r'\s+'), ' ').trim();
    final hasAttachment =
        lastMessage?.attachmentUrl?.trim().isNotEmpty == true;
    final messagePreview = messageText?.isNotEmpty == true
        ? _truncatePreview(messageText ?? '')
        : hasAttachment
            ? context.tr('support.sent_a_file')
            : null;
    final preview = lastMessage == null || messagePreview == null
        ? fallbackPreview
        : '${_senderLabel(context, lastMessage.role, isBot)}: $messagePreview';
    final messageTime = _formatMessageTime(conversation.lastMessageAt, context);
    final showSkeleton = isLoading && conversation.lastMessage == null;

    return AppCard(
      onTap: onTap,
      elevated: false,
      bordered: false,
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 16),
      borderRadius: AppStyle.borderRadiusListCard,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 45),
        child: Row(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                QuickActionIconChip(
                  asset: isBot
                      ? QuickActionIconChip.supportBotAsset
                      : QuickActionIconChip.supportStaffAsset,
                  background: AppColors.primaryLight,
                  tint: AppColors.primary,
                  size: 35,
                  iconSize: 22,
                ),
                Positioned(
                  right: -1,
                  bottom: -1,
                  child: Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      color: AppColors.success,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppColors.surface,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.english(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                            height: AppTheme.lineHeightMyanmarSafe,
                            letterSpacing: 0,
                          ),
                        ),
                        const SizedBox(height: 2),
                        if (showSkeleton)
                          Container(
                            width: 160,
                            height: 12,
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.borderLight,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          )
                        else
                          Text(
                            preview,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.english(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: AppColors.textSecondary,
                              height: AppTheme.lineHeightMyanmarSafe,
                              letterSpacing: 0,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (messageTime.isNotEmpty)
                        Text(
                          messageTime,
                          maxLines: 1,
                          style: AppTheme.english(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textMuted,
                            height: AppTheme.lineHeightMyanmarSafe,
                            letterSpacing: 0,
                          ),
                        ),
                      if (conversation.unreadCount > 0) ...[
                        if (messageTime.isNotEmpty) const SizedBox(height: 4),
                        Container(
                          height: 20,
                          constraints: const BoxConstraints(minWidth: 22),
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Center(
                            widthFactor: 1,
                            child: Text(
                              conversation.unreadCount > 99
                                  ? '99+'
                                  : '${conversation.unreadCount}',
                              textScaler: TextScaler.noScaling,
                              style: AppTheme.english(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.onPrimary,
                                height: 1,
                                letterSpacing: 0,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _senderLabel(BuildContext context, String role, bool isBot) {
    final normalizedRole = role.toLowerCase();
    if (normalizedRole == 'user' || normalizedRole == 'customer') {
      return context.tr('support.you');
    }
    return isBot
        ? context.tr('support.filter_bot')
        : context.tr('support.staff_sender');
  }

  String _truncatePreview(String text) {
    const maxLength = 60;
    final characters = text.runes.toList();
    if (characters.length <= maxLength) return text;
    return '${String.fromCharCodes(characters.take(maxLength)).trimRight()}...';
  }

  String _formatMessageTime(DateTime? dateTime, BuildContext context) {
    if (dateTime == null) return '';

    const myanmarOffset = Duration(hours: 6, minutes: 30);
    final myanmarTime = dateTime.toUtc().add(myanmarOffset);
    final myanmarNow = DateTime.now().toUtc().add(myanmarOffset);

    final messageDay =
        DateTime.utc(myanmarTime.year, myanmarTime.month, myanmarTime.day);
    final today =
        DateTime.utc(myanmarNow.year, myanmarNow.month, myanmarNow.day);
    final dayDifference = today.difference(messageDay).inDays;

    if (dayDifference <= 0) {
      return DateFormat('h:mm a').format(myanmarTime);
    } else if (dayDifference == 1) {
      return context.tr('history.yesterday');
    } else if (myanmarTime.year == myanmarNow.year) {
      return DateFormat('M/d').format(myanmarTime);
    } else {
      return DateFormat('M/d/yy').format(myanmarTime);
    }
  }
}
