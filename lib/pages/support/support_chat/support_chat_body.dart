part of 'support_chat_page.dart';

extension _SupportChatPageView on _SupportChatPageState {
  DateTime _mmTime(DateTime time) =>
      time.toUtc().add(const Duration(hours: 6, minutes: 30));

  bool _needsTimeDivider(DateTime current, DateTime? previous) {
    if (previous == null) return true;
    final a = _mmTime(current);
    final b = _mmTime(previous);
    if (a.year != b.year || a.month != b.month || a.day != b.day) return true;
    return a.difference(b) >= const Duration(hours: 1);
  }

  String _timeDividerLabel(DateTime time) {
    final t = _mmTime(time);
    final now = _mmTime(DateTime.now());
    final yesterday = now.subtract(const Duration(days: 1));
    bool sameDay(DateTime x, DateTime y) =>
        x.year == y.year && x.month == y.month && x.day == y.day;

    final locale = context.locale.languageCode;
    final label =
        '${DateFormat('yyyy/MM/dd (EEE)', locale).format(t)} ${DateFormat('h:mm a', locale).format(t)}';
    if (sameDay(t, now)) return '${'history.today'.tr()}, $label';
    if (sameDay(t, yesterday)) return '${'history.yesterday'.tr()}, $label';
    return label;
  }

  String get _currentCustomerLabel {
    final profile = ref.watch(profileControllerProvider);
    final username = profile.username?.trim().isNotEmpty == true
        ? profile.username!.trim()
        : profile.fullName.trim();
    return username.isNotEmpty ? username : 'support.you'.tr();
  }

  Widget _buildStaffBody(SupportChatState state, bool inputFocused) {
    if ((state.canStartNewConversation &&
            !state.canSendMessage &&
            !state.isClosed) ||
        state.isStartingChat) {
      final hasHistory = state.messages.isNotEmpty || state.flowMessage != null;
      return Column(
        children: [
          Expanded(
            child: _buildHistoryList(
              hasHistory
                  ? state
                  : state.copyWith(
                      messages: [
                        ChatMessage(
                          id: 'staff-introduction',
                          senderType: 'system',
                          text: 'support.staff_introduction'.tr(),
                          isMine: false,
                          sentAt: _staffIntroductionTime,
                        ),
                      ],
                    ),
              showFlowHistoryOptions: false,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Column(
              children: [
                if (state.errorMessage != null) ...[
                  Text(
                    state.errorMessage!.tr(),
                    textAlign: TextAlign.center,
                    style: AppTheme.bodySecondary(color: AppColors.error),
                  ),
                  const SizedBox(height: 8),
                ],
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: state.isLoading ||
                            state.isStartingChat ||
                            state.isSubmittingOption ||
                            (!state.canStartNewConversation &&
                                _staffConversationStarted)
                        ? null
                        : _startStaffConversation,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.onPrimary,
                      disabledBackgroundColor:
                          AppColors.primary.withValues(alpha: 0.45),
                      minimumSize: const Size.fromHeight(38),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(
                      state.isStartingChat
                          ? 'support.starting_conversation'.tr()
                          : 'support.start_new_conversation'.tr(),
                      textAlign: TextAlign.center,
                      style: AppTheme.english(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppColors.onPrimary,
                        height: AppStyle.lineHeightCaption,
                        letterSpacing: 0,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return _buildBody(
      state,
      inputFocused,
      hideFlowHistoryOptions: true,
      allowFlowSelection: false,
    );
  }

  Widget _buildBody(
    SupportChatState state,
    bool inputFocused, {
    bool hideFlowHistoryOptions = false,
    bool allowFlowSelection = true,
  }) {
    final keyboardVisible =
        inputFocused && MediaQuery.viewInsetsOf(context).bottom > 0;

    if (allowFlowSelection && state.canSelectOption) {
      return Column(
        children: [
          Expanded(
            child: _buildHistoryList(state, showCurrentOptions: true),
          ),
        ],
      );
    }

    if (state.isWaiting && !state.canSendMessage) {
      final staffIntroductionOnly = widget.chatType == SupportChatType.staff &&
          state.messages.isNotEmpty &&
          state.messages.every(
            (message) => message.id == 'staff-introduction',
          );
      return Column(
        children: [
          Expanded(
            child: widget.chatType == SupportChatType.staff &&
                    state.messages.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'support.staff_waiting_message'.tr(),
                        textAlign: TextAlign.center,
                        style: AppTheme.bodySecondary(),
                      ),
                    ),
                  )
                : staffIntroductionOnly
                    ? Column(
                        children: [
                          Expanded(
                            child: _buildHistoryList(
                              state,
                              showFlowHistoryOptions: false,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                            child: Text(
                              'support.staff_waiting_message'.tr(),
                              textAlign: TextAlign.center,
                              style: AppTheme.bodySecondary(),
                            ),
                          ),
                        ],
                      )
                    : _buildHistoryList(
                        state,
                        showFlowHistoryOptions: !hideFlowHistoryOptions,
                      ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const _SupportStaffIcon(size: 16),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'support.waiting_for_admin'.tr(),
                    textAlign: TextAlign.center,
                    style: AppTheme.english(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textSecondary,
                      height: AppTheme.lineHeightMyanmarSafe,
                      letterSpacing: 0,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_shownChatError(state.errorMessage) != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                _shownChatError(state.errorMessage)!,
                style: AppTheme.bodySecondary(color: AppColors.error),
              ),
            ),
        ],
      );
    }

    if (state.isClosed) {
      return Column(
        children: [
          Expanded(
            child: _buildHistoryList(
              state,
              showFlowHistoryOptions: !hideFlowHistoryOptions,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Column(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.borderLight.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        LucideIcons.lock,
                        size: 14,
                        color: AppColors.textMuted,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'support.conversation_closed'.tr(),
                        style: AppTheme.captionSm(color: AppColors.textMuted),
                      ),
                    ],
                  ),
                ),
                if (_shownChatError(state.errorMessage) != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _shownChatError(state.errorMessage)!,
                    textAlign: TextAlign.center,
                    style: AppTheme.bodySecondary(color: AppColors.error),
                  ),
                ],
                if (state.canStartNewConversation) ...[
                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: state.isStartingChat
                            ? null
                            : () async {
                                await ref
                                    .read(_chatProvider.notifier)
                                    .startConversation(
                                      language: context.locale.languageCode,
                                    );
                                if (mounted) {
                                  _scrollToBottom(animated: false);
                                }
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: AppColors.onPrimary,
                          disabledBackgroundColor:
                              AppColors.primary.withValues(alpha: 0.45),
                          disabledForegroundColor: AppColors.onPrimary,
                          minimumSize: const Size.fromHeight(38),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: Text(
                          state.isStartingChat
                              ? 'support.starting_conversation'.tr()
                              : 'support.start_new_conversation'.tr(),
                          textAlign: TextAlign.center,
                          style: AppTheme.english(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: AppColors.onPrimary,
                            height: AppStyle.lineHeightCaption,
                            letterSpacing: 0,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      );
    }

    if (state.canSendMessage) {
      return Column(
        children: [
          Expanded(
            child: _buildHistoryList(
              state,
              showFlowHistoryOptions: !hideFlowHistoryOptions,
            ),
          ),
          if (_shownChatError(state.errorMessage) != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Text(
                _shownChatError(state.errorMessage)!,
                style: AppTheme.bodySecondary(color: AppColors.error),
              ),
            ),
          SafeArea(
            top: false,
            child: AnimatedPadding(
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOut,
              padding: EdgeInsets.fromLTRB(
                16,
                8,
                16,
                keyboardVisible ? 8 : 30,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_replyingTo case final replyTo?)
                    _ReplyComposerBanner(
                      text: replyTo.text,
                      onCancel: () => _clearReply(replyTo),
                    ),
                  if (_showFileLimitNotice) ...[
                    _buildFileLimitBanner(),
                    const SizedBox(height: 8),
                  ],
                  if (_pendingImages.isNotEmpty) ...[
                    _buildImagePreviews(),
                  ],
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          curve: Curves.easeOut,
                          constraints: const BoxConstraints(
                            minHeight: 44,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: AppStyle.borderRadiusInput,
                            border: Border.all(
                              color: inputFocused
                                  ? AppColors.primary
                                  : AppColors.paperBorder,
                              width: inputFocused ? 1.4 : 1,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: inputFocused
                                    ? AppColors.primary.withValues(alpha: 0.10)
                                    : Colors.black.withValues(alpha: 0.04),
                                blurRadius: inputFocused ? 10 : 6,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          padding: const EdgeInsets.only(left: 12, right: 10),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              GestureDetector(
                                onTap: state.isSendingMessage ||
                                        _isSendingPendingImages
                                    ? null
                                    : _onAttachFile,
                                child: SizedBox(
                                  width: 32,
                                  height: 44,
                                  child: Center(
                                    child: Icon(
                                      LucideIcons.paperclip,
                                      size: 18,
                                      color: state.isSendingMessage ||
                                              _isSendingPendingImages
                                          ? AppColors.textMuted
                                          : AppColors.textMuted,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: TextField(
                                  enabled: true,
                                  controller: _input,
                                  focusNode: _inputFocus,
                                  autofocus: false,
                                  minLines: 1,
                                  maxLines: 4,
                                  maxLength: 2000,
                                  buildCounter: (
                                    context, {
                                    required currentLength,
                                    required isFocused,
                                    maxLength,
                                  }) =>
                                      null,
                                  textAlignVertical: TextAlignVertical.center,
                                  textInputAction: TextInputAction.send,
                                  onChanged: _onInputChanged,
                                  onTapOutside: (_) => _inputFocus.unfocus(),
                                  onSubmitted: (_) => _onSendText(),
                                  cursorColor: AppColors.primary,
                                  style: AppTheme.english(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w400,
                                    color: AppColors.textPrimary,
                                    height: AppStyle.lineHeightBody,
                                    letterSpacing: 0,
                                  ),
                                  decoration: InputDecoration(
                                    hintText: 'support.type_message'.tr(),
                                    hintStyle: AppTheme.english(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w400,
                                      color: AppColors.textMuted,
                                      height: AppStyle.lineHeightBody,
                                      letterSpacing: 0,
                                    ),
                                    isDense: true,
                                    border: InputBorder.none,
                                    enabledBorder: InputBorder.none,
                                    focusedBorder: InputBorder.none,
                                    contentPadding:
                                        const EdgeInsets.symmetric(vertical: 8),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: state.composerEnabled && !_isSendingPendingImages
                            ? _onSendText
                            : null,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          curve: Curves.easeOut,
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            borderRadius: AppStyle.borderRadiusSm,
                            color: state.composerEnabled
                                ? AppColors.primary
                                : AppColors.textMuted,
                            boxShadow: [
                              BoxShadow(
                                color:
                                    AppColors.primary.withValues(alpha: 0.22),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            LucideIcons.send,
                            size: 14,
                            color: AppColors.onPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    if (isUnreachableMessage(state.errorMessage)) {
      return OfflineEmptyState(
        onRetry: () {
          armOfflineRetry(
            recovery: ref.read(networkRecoveryControllerProvider),
            key: 'support-chat-reload',
            reload: _loadChat,
            stillOffline: () => isUnreachableMessage(
              ref.read(_chatProvider).errorMessage,
            ),
          );
        },
      );
    }
    if (isServerUnavailableMessage(state.errorMessage)) {
      return ServerUnavailableEmptyState(
        recoveryKey: 'support-chat',
        onRetry: _loadChat,
      );
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (state.errorMessage != null) ...[
              const Icon(Icons.error_outline, color: AppColors.error, size: 48),
              const SizedBox(height: 12),
              Text(
                state.errorMessage!.tr(),
                textAlign: TextAlign.center,
                style: AppTheme.bodySecondary(color: AppColors.error),
              ),
              const SizedBox(height: 16),
            ],
            ElevatedButton(
              onPressed: _loadChat,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                'common.retry'.tr(),
                style: AppTheme.body(color: AppColors.onPrimary),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImagePreviews() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (var index = 0; index < _pendingImages.length; index++)
            _buildImagePreview(_pendingImages[index], index),
        ],
      ),
    );
  }

  Widget _buildImagePreview(PlatformFile image, int index) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: AppColors.paperBorder,
            ),
            boxShadow: AppStyle.cardShadow,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(11),
            child: Image.memory(
              image.bytes!,
              width: 50,
              height: 50,
              fit: BoxFit.cover,
            ),
          ),
        ),
        Positioned(
          top: -7,
          right: -7,
          child: Material(
            color: AppColors.textPrimary,
            shape: const CircleBorder(),
            child: InkWell(
              onTap: () {
                _update(() {
                  _pendingImages.removeAt(index);
                  if (_pendingImages.length < 4) {
                    _showFileLimitNotice = false;
                  }
                });
              },
              customBorder: const CircleBorder(),
              child: const SizedBox(
                width: 24,
                height: 24,
                child: Icon(
                  LucideIcons.x,
                  size: 14,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHistoryList(
    SupportChatState state, {
    bool showCurrentOptions = false,
    bool showFlowHistoryOptions = true,
  }) {
    final customerLabel = _currentCustomerLabel;
    final activeOptions =
        showCurrentOptions ? state.options : const <ChatFlowOption>[];
    final hasActiveOptions = activeOptions.isNotEmpty ||
        (showCurrentOptions &&
            (state.isSubmittingOption || state.errorMessage != null));

    final lastMsg = state.messages.isNotEmpty ? state.messages.last : null;
    final lastIsBot = lastMsg != null && !lastMsg.isMine;
    final lastMatchesFlowPrompt = lastIsBot &&
        state.flowMessage != null &&
        state.flowMessage!.trim() == lastMsg.text.trim();

    final attachOptionsToLastMsg = hasActiveOptions &&
        lastIsBot &&
        (lastMatchesFlowPrompt || state.flowMessage == null);

    final dividerIndex = _newMessageDividerIndex != null &&
            _newMessageDividerIndex! < state.messages.length
        ? _newMessageDividerIndex
        : null;
    final hasNewMessageDivider = dividerIndex != null;
    final lastReadMessageIndex = state.messages.lastIndexWhere(
      (message) => message.isMine && message.isRead && message.readAt != null,
    );
    final lastReadDividerIndex = lastReadMessageIndex >= 0 &&
            lastReadMessageIndex + 1 < state.messages.length
        ? lastReadMessageIndex + 1
        : null;
    final itemCount = state.messages.length +
        (hasActiveOptions && !attachOptionsToLastMsg ? 1 : 0) +
        (hasNewMessageDivider ? 1 : 0) +
        (state.isOtherTyping ? 1 : 0);

    if (itemCount == 0) {
      return AppRefreshIndicator(
        onRefresh: _refreshCurrentChat,
        recoveryKey: 'support-chat',
        child: LayoutBuilder(
          builder: (context, constraints) {
            return ListView(
              controller: _scroll,
              reverse: true,
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                SizedBox(
                  height: constraints.maxHeight.isFinite
                      ? constraints.maxHeight + 1
                      : null,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'support.empty_chat'.tr(),
                        textAlign: TextAlign.center,
                        style: AppTheme.bodySecondary(),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      );
    }
    return AppRefreshIndicator(
      onRefresh: _refreshCurrentChat,
      recoveryKey: 'support-chat',
      child: Stack(
        children: [
          ListView.builder(
            controller: _scroll,
            reverse: true,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            itemCount: itemCount,
            itemBuilder: (context, rawIndex) {
              final index = itemCount - 1 - rawIndex;
              if (dividerIndex != null && index == dividerIndex) {
                return const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: _NewMessagesDivider(),
                );
              }

              if (state.isOtherTyping && index == itemCount - 1) {
                return const Padding(
                  padding: EdgeInsets.only(bottom: 14),
                  child: _TypingIndicator(),
                );
              }

              final messageIndex = dividerIndex != null && index > dividerIndex
                  ? index - 1
                  : index;
              if (messageIndex < state.messages.length) {
                final message = state.messages[messageIndex];
                final replyTarget = _replyTargetFor(message, state.messages);
                final onReply = widget.chatType == SupportChatType.staff &&
                        message.conversationId == state.conversationId &&
                        int.tryParse(message.id ?? '') != null
                    ? () => _selectReply(message)
                    : null;
                final time = _formatTime(message.sentAt);
                final isLast = messageIndex == state.messages.length - 1;

                if (isLast && attachOptionsToLastMsg) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: _BotFlowCard(
                      text: message.text,
                      time: time,
                      options: activeOptions,
                      isSubmitting: state.isSubmittingOption,
                      submittingOptionId: _submittingOptionId,
                      errorMessage: _shownChatError(state.errorMessage),
                      onSelectOption: (id) => unawaited(_onSelectOption(id)),
                    ),
                  );
                }

                if (showFlowHistoryOptions &&
                    !message.isMine &&
                    message.flowOptions.isNotEmpty) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: _BotFlowCard(
                      text: message.text,
                      time: time,
                      options: message.flowOptions,
                      localizeOptions: false,
                      isSubmitting: false,
                      onSelectOption: null,
                    ),
                  );
                }

                final previousMessage =
                    messageIndex > 0 ? state.messages[messageIndex - 1] : null;
                final showTimeDivider =
                    _needsTimeDivider(message.sentAt, previousMessage?.sentAt);
                final showLastReadDivider =
                    messageIndex == lastReadDividerIndex;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (showTimeDivider)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _TimeDivider(
                            label: _timeDividerLabel(message.sentAt)),
                      ),
                    if (showLastReadDivider)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _TimeDivider(label: 'support.last_read'.tr()),
                      ),
                    KeyedSubtree(
                      key: message.id == null ? null : _keyFor(message.id!),
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: message.isMine
                            ? _UserMessageCard(
                                text: message.text,
                                time: time,
                                imageBytes: message.imageBytes,
                                imageUrl: message.imageUrl,
                                status: message.status,
                                fileName: message.fileName,
                                isRead: message.isRead,
                                readAt: message.readAt,
                                replyToMessageId: message.replyToMessageId,
                                replyToText:
                                    message.replyToText ?? replyTarget?.text,
                                replyToSenderType: message.replyToSenderType ??
                                    replyTarget?.senderType,
                                replyToSentAt: message.replyToCreatedAt ??
                                    replyTarget?.sentAt,
                                customerName: customerLabel,
                                onReply: onReply,
                                onQuoteTap: () =>
                                    _scrollToMessage(message.replyToMessageId),
                                showStatusIcon:
                                    message.id?.startsWith('flow-user-') !=
                                        true,
                                onRetry: message.status ==
                                            ChatMessageStatus.failed &&
                                        !state.isSendingMessage &&
                                        !_retryingMessageIds
                                            .contains(message.id)
                                    ? () => _retryMessage(message)
                                    : null,
                              )
                            : _BotMessageCard(
                                text: message.text,
                                time: time,
                                isStaff:
                                    widget.chatType == SupportChatType.staff,
                                imageUrl: message.imageUrl,
                                replyToMessageId: message.replyToMessageId,
                                replyToText:
                                    message.replyToText ?? replyTarget?.text,
                                replyToSenderType: message.replyToSenderType ??
                                    replyTarget?.senderType,
                                replyToSentAt: message.replyToCreatedAt ??
                                    replyTarget?.sentAt,
                                customerName: customerLabel,
                                onReply: onReply,
                              ),
                      ),
                    ),
                  ],
                );
              }

              final promptText =
                  state.flowMessage ?? 'support.select_option_prompt'.tr();
              final currentTime = _formatTime(DateTime.now());

              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: _BotFlowCard(
                  text: promptText,
                  time: currentTime,
                  options: activeOptions,
                  isSubmitting: state.isSubmittingOption,
                  submittingOptionId: _submittingOptionId,
                  errorMessage: _shownChatError(state.errorMessage),
                  onSelectOption: (id) => unawaited(_onSelectOption(id)),
                ),
              );
            },
          ),
          Positioned(
            right: 16,
            bottom: 12,
            child: _JumpToLatestButton(
              visible: _showJumpToLatest,
              count: _unreadCount,
              onTap: () => unawaited(_onJumpToLatest()),
            ),
          ),
        ],
      ),
    );
  }

  ChatMessage? _replyTargetFor(
    ChatMessage message,
    List<ChatMessage> messages,
  ) {
    final replyToMessageId = message.replyToMessageId;
    if (replyToMessageId == null) return null;
    for (final candidate in messages) {
      if (candidate.id == replyToMessageId) return candidate;
    }
    return null;
  }

  Widget _buildFileLimitBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: AppColors.error.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            LucideIcons.circle_alert,
            size: 16,
            color: AppColors.error,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'support.file_upload_limit'.tr(),
              style: AppTheme.english(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.error,
              ),
            ),
          ),
          GestureDetector(
            onTap: () => _update(() => _showFileLimitNotice = false),
            child: const Padding(
              padding: EdgeInsets.only(left: 8),
              child: Icon(
                LucideIcons.x,
                size: 16,
                color: AppColors.error,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TimeDivider extends StatelessWidget {
  const _TimeDivider({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(child: Divider(color: AppColors.borderLight, height: 1)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Text(
            label,
            style: AppTheme.captionSm(color: AppColors.textMuted),
          ),
        ),
        const Expanded(child: Divider(color: AppColors.borderLight, height: 1)),
      ],
    );
  }
}
