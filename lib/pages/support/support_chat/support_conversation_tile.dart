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
  });

  final SupportConversationItem conversation;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isBot = conversation.type == SupportChatType.bot;
    final title = context.tr(conversation.title);
    final preview =
        context.tr(conversation.preview).replaceAll(RegExp(r'\s+'), ' ').trim();

    return AppCard(
      onTap: onTap,
      elevated: false,
      bordered: false,
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 16),
      borderRadius: AppStyle.borderRadiusListCard,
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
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
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _formatCurrentTime(),
                      maxLines: 1,
                      style: AppTheme.english(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textMuted,
                        height: AppTheme.lineHeightMyanmarSafe,
                        letterSpacing: 0,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  preview,
                  maxLines: 2,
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
        ],
      ),
    );
  }

  String _formatCurrentTime() {
    final myanmarTime = DateTime.now().toUtc().add(
          const Duration(hours: 6, minutes: 30),
        );
    return DateFormat('h:mm a').format(myanmarTime);
  }
}
