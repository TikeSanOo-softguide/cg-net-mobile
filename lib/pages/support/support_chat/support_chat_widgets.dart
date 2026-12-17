part of 'support_chat_page.dart';

class _JumpToLatestButton extends StatelessWidget {
  const _JumpToLatestButton({
    required this.visible,
    required this.count,
    required this.onTap,
  });

  final bool visible;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedScale(
        scale: visible ? 1 : 0.6,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        child: AnimatedOpacity(
          opacity: visible ? 1 : 0,
          duration: const Duration(milliseconds: 160),
          child: SizedBox(
            width: 52,
            height: 52,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                Material(
                  color: AppColors.surface,
                  shape: const CircleBorder(),
                  elevation: 3,
                  shadowColor: Colors.black.withValues(alpha: 0.25),
                  child: InkWell(
                    onTap: onTap,
                    customBorder: const CircleBorder(),
                    child: const SizedBox(
                      width: 40,
                      height: 40,
                      child: Icon(
                        LucideIcons.arrow_down,
                        size: 20,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ),
                if (count > 0)
                  Positioned(
                    top: 0,
                    child: IgnorePointer(
                      child: Container(
                        constraints: const BoxConstraints(
                          minWidth: 18,
                          minHeight: 18,
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          count > 99 ? '99+' : '$count',
                          style: AppTheme.english(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: AppColors.onPrimary,
                            height: 1.2,
                            letterSpacing: 0,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NewMessagesDivider extends StatelessWidget {
  const _NewMessagesDivider();

  @override
  Widget build(BuildContext context) {
    final lineColor = AppColors.primary.withValues(alpha: 0.35);

    return Row(
      children: [
        Expanded(child: Divider(color: lineColor, height: 1)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Text(
            'support.new_messages'.tr(),
            style: AppTheme.captionSm(color: AppColors.primary),
          ),
        ),
        Expanded(child: Divider(color: lineColor, height: 1)),
      ],
    );
  }
}

class _SupportRobotIcon extends StatelessWidget {
  const _SupportRobotIcon({this.size = 26});

  static const asset = 'assets/images/support/robot.png';

  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      asset,
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      errorBuilder: (_, __, ___) => Icon(
        LucideIcons.bot,
        size: size * 0.85,
        color: AppColors.primary,
      ),
    );
  }
}

class _SupportStaffIcon extends StatelessWidget {
  const _SupportStaffIcon({
    this.size = 22,
    this.color = AppColors.primary,
  });

  static const asset = 'assets/images/support/customer_service.png';

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ColorFiltered(
      colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
      child: Image.asset(
        asset,
        width: size,
        height: size,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        errorBuilder: (_, __, ___) => Icon(
          LucideIcons.headset,
          size: size * 0.85,
          color: color,
        ),
      ),
    );
  }
}

class _BotAvatar extends StatelessWidget {
  const _BotAvatar();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 32,
      height: 32,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(6),
      ),
      child: const _SupportRobotIcon(size: 22),
    );
  }
}

Widget _chatNetworkImage(String url) {
  return Image.network(
    url,
    width: 220,
    height: 220,
    fit: BoxFit.cover,
    loadingBuilder: (context, child, loadingProgress) {
      if (loadingProgress == null) return child;
      return const SizedBox(
        width: 220,
        height: 220,
        child: Center(child: CircularProgressIndicator()),
      );
    },
    errorBuilder: (context, error, stackTrace) => Container(
      width: 220,
      height: 220,
      alignment: Alignment.center,
      color: AppColors.surface,
      child: const Icon(Icons.broken_image_outlined),
    ),
  );
}

void _showImageUrlPreview(BuildContext context, String url) {
  showDialog<void>(
    context: context,
    barrierColor: Colors.black87,
    builder: (context) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(12),
      child: Stack(
        alignment: Alignment.topRight,
        children: [
          InteractiveViewer(
            minScale: 0.5,
            maxScale: 4,
            child: Image.network(
              url,
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) =>
                  const Icon(Icons.broken_image_outlined, color: Colors.white),
            ),
          ),
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close, color: Colors.white),
          ),
        ],
      ),
    ),
  );
}

class _BotMessageCard extends StatelessWidget {
  const _BotMessageCard({
    required this.text,
    required this.time,
    required this.isStaff,
    this.imageUrl,
    this.onReply,
    this.replyToMessageId,
    this.replyToText,
    this.replyToSenderType,
    this.replyToSentAt,
    this.customerName,
  });

  final String text;
  final String time;
  final bool isStaff;
  final String? imageUrl;
  final VoidCallback? onReply;
  final String? replyToMessageId;
  final String? replyToText;
  final String? replyToSenderType;
  final DateTime? replyToSentAt;
  final String? customerName;

  @override
  Widget build(BuildContext context) {
    final avatar = isStaff
        ? Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.primaryLight,
              borderRadius: BorderRadius.circular(6),
            ),
            child: const _SupportStaffIcon(size: 22),
          )
        : const _BotAvatar();

    return GestureDetector(
      onLongPress: onReply,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              avatar,
              const SizedBox(width: 8),
              Align(
                alignment: Alignment.centerLeft,
                widthFactor: 1,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.of(context).size.width * 0.78,
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.borderLight),
                      boxShadow: AppStyle.cardShadow,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (replyToMessageId != null)
                          _MessageReplyQuote(
                            senderType: replyToSenderType,
                            text: replyToText,
                            sentAt: replyToSentAt,
                            customerName: customerName,
                            isMine: false,
                          ),
                        if (imageUrl != null && imageUrl!.isNotEmpty) ...[
                          GestureDetector(
                            onTap: () =>
                                _showImageUrlPreview(context, imageUrl!),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: _chatNetworkImage(imageUrl!),
                            ),
                          ),
                          if (text.trim().isNotEmpty) const SizedBox(height: 6),
                        ],
                        if (text.trim().isNotEmpty)
                          Text(
                            text,
                            style: AppTheme.body(
                              color: AppColors.textPrimary,
                              weight: FontWeight.w400,
                            ).copyWith(fontSize: 14, height: 1.4),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 40, bottom: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(width: 8),
                Text(
                  time,
                  style: AppTheme.captionSm(color: AppColors.textMuted)
                      .copyWith(fontSize: 10),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BotFlowCard extends StatelessWidget {
  const _BotFlowCard({
    required this.text,
    required this.time,
    required this.options,
    this.localizeOptions = true,
    this.isSubmitting = false,
    this.submittingOptionId,
    this.errorMessage,
    this.onSelectOption,
  });

  final String text;
  final String time;
  final List<ChatFlowOption> options;
  final bool localizeOptions;
  final bool isSubmitting;
  final String? submittingOptionId;
  final String? errorMessage;
  final ValueChanged<String>? onSelectOption;

  String _optionLabel(BuildContext context, ChatFlowOption option) {
    final label = localizeOptions
        ? option.labelForLocale(context.locale.languageCode)
        : option.label;
    return label.trim().isEmpty ? 'support.option'.tr() : label;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _BotAvatar(),
            const SizedBox(width: 8),
            Expanded(
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      text.trim(),
                      style: AppTheme.english(
                        fontSize: 14,
                        fontWeight: FontWeight.w400,
                        color: AppColors.textPrimary,
                        height: AppStyle.lineHeightBody,
                        letterSpacing: 0,
                      ),
                    ),
                    if (options.isNotEmpty || isSubmitting) ...[
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: Divider(
                          height: 1,
                          thickness: 1,
                          color: AppColors.borderLight,
                        ),
                      ),
                      for (int i = 0; i < options.length; i++) ...[
                        if (i > 0) const SizedBox(height: 6),
                        _CGNetOptionButton(
                          label: _optionLabel(context, options[i]),
                          isLoading: isSubmitting &&
                              submittingOptionId == options[i].id,
                          onPressed: isSubmitting || onSelectOption == null
                              ? null
                              : () => onSelectOption!(options[i].id),
                        ),
                      ],
                    ],
                    if (errorMessage != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        errorMessage!,
                        style: AppTheme.bodySecondary(color: AppColors.error),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(width: 16),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(left: 40, bottom: 4),
          child: Row(
            children: [
              const SizedBox(width: 8),
              Text(
                time,
                style: AppTheme.captionSm(color: AppColors.textMuted).copyWith(
                  fontSize: 10,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _UserMessageCard extends StatelessWidget {
  const _UserMessageCard({
    required this.text,
    required this.time,
    required this.status,
    required this.showStatusIcon,
    this.onRetry,
    this.onReply,
    this.imageBytes = const [],
    this.imageUrl,
    this.fileName,
    this.isRead = false,
    this.readAt,
    this.replyToMessageId,
    this.replyToText,
    this.replyToSenderType,
    this.replyToSentAt,
    this.onQuoteTap,
    this.customerName,
  });

  final String text;
  final String time;
  final ChatMessageStatus status;
  final bool showStatusIcon;
  final VoidCallback? onRetry;
  final VoidCallback? onReply;
  final List<Uint8List> imageBytes;
  final String? imageUrl;
  final String? fileName;
  final bool isRead;
  final DateTime? readAt;
  final String? replyToMessageId;
  final String? replyToText;
  final String? replyToSenderType;
  final DateTime? replyToSentAt;
  final String? customerName;
  final VoidCallback? onQuoteTap;

  Widget _buildNetworkImage(BuildContext context) {
    final url = imageUrl;
    if (url == null || url.isEmpty) return const SizedBox.shrink();

    return GestureDetector(
      onTap: status == ChatMessageStatus.failed
          ? onRetry
          : () => _showImageUrlPreview(context, url),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: _chatNetworkImage(url),
      ),
    );
  }

  void _showImagePreview(BuildContext context, int index) {
    showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(12),
          child: Stack(
            alignment: Alignment.topRight,
            children: [
              InteractiveViewer(
                minScale: 0.5,
                maxScale: 4,
                child: Image.memory(
                  imageBytes[index],
                  fit: BoxFit.contain,
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(
                  Icons.close,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildImages(BuildContext context) {
    if (imageBytes.isEmpty) return _buildNetworkImage(context);

    // One image: normal chat image layout.
    if (imageBytes.length == 1) {
      return GestureDetector(
        onTap: status == ChatMessageStatus.failed
            ? onRetry
            : () => _showImagePreview(context, 0),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.memory(
            imageBytes.first,
            width: 220,
            height: 220,
            fit: BoxFit.cover,
          ),
        ),
      );
    }

    // Multiple images: 2-column grid.
    return SizedBox(
      width: 220,
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: imageBytes.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 4,
          mainAxisSpacing: 4,
        ),
        itemBuilder: (context, index) {
          return GestureDetector(
            onTap: status == ChatMessageStatus.failed
                ? onRetry
                : () => _showImagePreview(context, index),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(7),
              child: Image.memory(
                imageBytes[index],
                fit: BoxFit.cover,
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasImages =
        imageBytes.isNotEmpty || (imageUrl != null && imageUrl!.isNotEmpty);
    final trimmedText = text.trim();
    final imageFileName = fileName?.trim().isNotEmpty == true
        ? fileName!.trim()
        : _imageFileNameFromUrl(imageUrl);
    final hasText =
        trimmedText.isNotEmpty && !(hasImages && trimmedText == imageFileName);
    final isMultipleImages = imageBytes.length > 1;
    final Widget content;
    if (replyToMessageId != null) {
      content = Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: AppColors.primary,
          borderRadius: BorderRadius.circular(10),
          boxShadow: AppStyle.cardShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            GestureDetector(
              onTap: onQuoteTap,
              child: _MessageReplyQuote(
                senderType: replyToSenderType,
                text: replyToText,
                sentAt: replyToSentAt,
                customerName: customerName,
                isMine: true,
              ),
            ),
            if (hasImages) ...[
              const SizedBox(height: 6),
              _buildImages(context),
            ],
            if (hasText) ...[
              if (hasImages) const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 4,
                ),
                child: Text(
                  trimmedText,
                  textAlign: TextAlign.left,
                  style: AppTheme.body(
                    color: AppColors.onPrimary,
                    weight: FontWeight.w400,
                  ).copyWith(fontSize: 13, height: 1.4),
                ),
              ),
            ],
          ],
        ),
      );
    } else if (isMultipleImages) {
      content = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          _buildImages(context),
          if (hasText) ...[
            const SizedBox(height: 6),
            _buildTextBubble(),
          ],
        ],
      );
    } else if (hasImages && hasText) {
      content = Container(
        decoration: BoxDecoration(
          color: AppColors.primary,
          borderRadius: BorderRadius.circular(10),
          boxShadow: AppStyle.cardShadow,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildImages(context),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 4,
              ),
              child: Text(
                trimmedText,
                textAlign: TextAlign.left,
                style: AppTheme.body(
                  color: AppColors.onPrimary,
                  weight: FontWeight.w400,
                ).copyWith(fontSize: 13, height: 1.4),
              ),
            ),
          ],
        ),
      );
    } else if (hasImages && !hasText) {
      content = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          _buildImages(context),
        ],
      );
    } else {
      content = Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: AppColors.primary,
          borderRadius: BorderRadius.circular(10),
          boxShadow: AppStyle.cardShadow,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (hasText)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 4,
                ),
                child: Text(
                  trimmedText,
                  textAlign: TextAlign.left,
                  style: AppTheme.body(
                    color: AppColors.onPrimary,
                    weight: FontWeight.w400,
                  ).copyWith(fontSize: 13, height: 1.4),
                ),
              ),
          ],
        ),
      );
    }

    return Align(
      alignment: Alignment.centerRight,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.78,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            GestureDetector(
              onTap: status == ChatMessageStatus.failed ? onRetry : null,
              onLongPress: onReply,
              child: content,
            ),
            const SizedBox(height: 4),
            _buildTimestamp(),
          ],
        ),
      ),
    );
  }

  String? _imageFileNameFromUrl(String? url) {
    if (url == null || url.isEmpty) return null;
    final segments = Uri.tryParse(url)?.pathSegments;
    return segments == null || segments.isEmpty ? null : segments.last;
  }

  Widget _buildTextBubble() {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 10,
      ),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(10),
        boxShadow: AppStyle.cardShadow,
      ),
      child: Text(
        text.trim(),
        style: AppTheme.body(
          color: AppColors.onPrimary,
          weight: FontWeight.w400,
        ).copyWith(fontSize: 13, height: 1.4),
      ),
    );
  }

  Widget _buildTimestamp() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          time,
          style: AppTheme.captionSm(color: AppColors.textMuted)
              .copyWith(fontSize: 10),
        ),
        if (showStatusIcon) ...[
          const SizedBox(width: 4),
          _MessageStatusIcon(
            status: status,
            isRead: isRead && readAt != null,
            onRetry: onRetry,
          ),
        ],
      ],
    );
  }
}

class _MessageStatusIcon extends StatelessWidget {
  const _MessageStatusIcon({
    required this.status,
    this.isRead = false,
    this.onRetry,
  });

  final ChatMessageStatus status;
  final bool isRead;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final Icon icon;
    switch (status) {
      case ChatMessageStatus.sending:
        icon = const Icon(
          Icons.access_time,
          size: 13,
          color: AppColors.textMuted,
        );
      case ChatMessageStatus.sent:
        icon = Icon(
          isRead ? Icons.done_all : Icons.done,
          size: 15,
          color: AppColors.primary,
        );
      case ChatMessageStatus.failed:
        icon = const Icon(
          Icons.error_outline,
          size: 15,
          color: AppColors.error,
        );
    }

    return GestureDetector(
      onTap: status == ChatMessageStatus.failed ? onRetry : null,
      child: icon,
    );
  }
}

class _CGNetOptionButton extends StatelessWidget {
  const _CGNetOptionButton({
    required this.label,
    this.onPressed,
    this.isLoading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final labelText = Text(
      label,
      textAlign: TextAlign.center,
      style: AppTheme.english(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: onPressed == null ? AppColors.textMuted : AppColors.primary,
        height: AppStyle.lineHeightCaption,
        letterSpacing: 0,
      ),
    );

    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primaryLight,
          foregroundColor: AppColors.primary,
          disabledBackgroundColor: AppColors.primarySoft,
          disabledForegroundColor: AppColors.textMuted,
          minimumSize: const Size.fromHeight(38),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          alignment: Alignment.center,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
        child: isLoading
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.6,
                      color: onPressed == null
                          ? AppColors.textMuted
                          : AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 6),
                  labelText,
                ],
              )
            : labelText,
      ),
    );
  }
}

class _TypingIndicator extends StatefulWidget {
  const _TypingIndicator();

  @override
  State<_TypingIndicator> createState() => _TypingIndicatorState();
}

class _TypingIndicatorState extends State<_TypingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'support.typing'.tr(),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: AppColors.primaryLight,
              shape: BoxShape.circle,
            ),
            child: const _SupportStaffIcon(size: 18),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
            ),
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                final activeDot = (_controller.value * 3).floor() % 3;

                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(
                    3,
                    (index) => Container(
                      width: 7,
                      height: 7,
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.textMuted.withValues(
                          alpha: index == activeDot ? 1 : 0.35,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ReplyComposerBanner extends StatelessWidget {
  const _ReplyComposerBanner({
    required this.text,
    required this.onCancel,
  });

  final String text;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Row(
        children: [
          const Icon(Icons.reply, size: 16, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'support.replying_to'.tr(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.captionSm(color: AppColors.textPrimary),
                ),
                Text(
                  text.isEmpty ? 'support.reply_message'.tr() : text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.captionSm(color: AppColors.textPrimary),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'support.cancel_reply'.tr(),
            onPressed: onCancel,
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.close, size: 18),
          ),
        ],
      ),
    );
  }
}

class _MessageSenderTime extends StatelessWidget {
  const _MessageSenderTime({
    required this.sender,
    required this.time,
    required this.color,
    this.trailing,
  });

  final String sender;
  final String time;
  final Color color;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            sender,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTheme.captionSm(color: color).copyWith(
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          time,
          style: AppTheme.captionSm(color: color).copyWith(fontSize: 10),
        ),
        if (trailing != null) ...[
          const SizedBox(width: 4),
          trailing!,
        ],
      ],
    );
  }
}

class _MessageReplyQuote extends StatelessWidget {
  const _MessageReplyQuote({
    required this.senderType,
    required this.text,
    required this.sentAt,
    required this.customerName,
    required this.isMine,
  });

  final String? senderType;
  final String? text;
  final DateTime? sentAt;
  final String? customerName;
  final bool isMine;

  @override
  Widget build(BuildContext context) {
    final normalizedSender = senderType?.toLowerCase();
    final senderLabel =
        normalizedSender == 'customer' || normalizedSender == 'user'
            ? (customerName?.trim().isNotEmpty == true
                ? customerName!.trim()
                : 'support.you'.tr())
            : 'support.support_team'.tr();
    final foreground = isMine ? AppColors.onPrimary : AppColors.textPrimary;

    return Container(
      constraints: const BoxConstraints(maxWidth: 220),
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: isMine
            ? AppColors.onPrimary.withValues(alpha: 0.14)
            : AppColors.primaryLight,
        borderRadius: BorderRadius.circular(6),
        border: Border(
          left: BorderSide(
            color: isMine ? AppColors.onPrimary : AppColors.primary,
            width: 2,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _MessageSenderTime(
            sender: senderLabel,
            time: sentAt == null
                ? ''
                : DateFormat('h:mm a').format(sentAt!.toLocal()),
            color: foreground,
          ),
          Text(
            text?.trim().isNotEmpty == true
                ? text!.trim()
                : 'support.reply_message'.tr(),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTheme.captionSm(color: foreground),
          ),
        ],
      ),
    );
  }
}
