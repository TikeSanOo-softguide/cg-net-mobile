import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

import '../../../core/theme/app_colors/app_colors.dart';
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
    final preview = context.tr(conversation.preview);

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isBot ? LucideIcons.bot : LucideIcons.headset,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 10),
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
                            style: AppTheme.body(weight: FontWeight.w600)
                                .copyWith(fontSize: 14, height: 1.2),
                          ),
                        ),
                        if (conversation.lastMessageAt != null) ...[
                          const SizedBox(width: 8),
                          Text(
                            _formatMessageTime(conversation.lastMessageAt!),
                            maxLines: 1,
                            style:
                                AppTheme.captionSm(color: AppColors.textMuted)
                                    .copyWith(fontSize: 11),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      preview,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          AppTheme.bodySecondary(color: AppColors.textSecondary)
                              .copyWith(fontSize: 12, height: 1.2),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatMessageTime(DateTime time) {
    final myanmarTime = time.toUtc().add(
          const Duration(hours: 6, minutes: 30),
        );
    return DateFormat('h:mm a').format(myanmarTime);
  }
}
