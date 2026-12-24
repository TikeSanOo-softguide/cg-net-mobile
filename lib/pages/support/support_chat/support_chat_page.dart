import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../components/app_circle_icon_button/app_circle_icon_button.dart';
import '../../../components/app_curved_scaffold/app_curved_scaffold.dart';
import '../../../components/app_refresh_indicator/app_refresh_indicator.dart';
import '../../../components/network_status_host/network_status_host.dart';
import '../../../components/offline_notice_bar/offline_notice_bar.dart';
import '../../../components/page_skeletons/support_chat_skeleton.dart';
import '../../../core/network/network_recovery_controller.dart';
import '../../../core/network/offline_navigation.dart';
import '../../../core/network/server_availability.dart';
import '../../../core/router/route_names/route_names.dart';
import '../../../core/session/session_user_id.dart';
import '../../../core/theme/app_colors/app_colors.dart';
import '../../../core/theme/app_style/app_style.dart';
import '../../../core/theme/app_theme/app_theme.dart';
import '../../../data/chat/chat_repository.dart';
import '../../profile/profile/profile_controller.dart';
import 'support_chat_controller.dart';
import 'support_conversations_controller.dart';

part 'support_chat_body.dart';
part 'support_chat_widgets.dart';

class SupportChatPage extends ConsumerStatefulWidget {
  const SupportChatPage({
    super.key,
    this.conversationId,
    this.chatType = SupportChatType.bot,
  });

  final String? conversationId;
  final SupportChatType chatType;

  @override
  ConsumerState<SupportChatPage> createState() => _SupportChatPageState();
}

class _SupportChatPageState extends ConsumerState<SupportChatPage>
    with WidgetsBindingObserver {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _inputFocus = FocusNode();
  bool _hasInitializedChat = false;
  bool _hasSubscribedStaffUserChannel = false;
  bool _staffConversationStarted = false;
  SupportChatController? _controllerForCleanup;
  final DateTime _staffIntroductionTime = DateTime.now();
  bool _isSendingPendingImages = false;
  ChatMessage? _replyingTo;
  String? _submittingOptionId;
  final Set<String> _retryingMessageIds = {};
  final List<PlatformFile> _pendingImages = [];
  bool _showJumpToLatest = false;
  int _unreadCount = 0;
  int? _newMessageDividerIndex;
  String? _messageCountConversationId;
  SupportConversationsController? _conversationsControllerForCleanup;
  final Map<String, GlobalKey> _messageKeys = {};
  GlobalKey _keyFor(String id) => _messageKeys.putIfAbsent(id, GlobalKey.new);
  bool _showFileLimitNotice = false;

  ChatChannel get _channel => widget.chatType == SupportChatType.staff
      ? ChatChannel.staff
      : ChatChannel.bot;

  AutoDisposeStateNotifierProvider<SupportChatController, SupportChatState>
      get _chatProvider => supportChatControllerProvider(_channel);

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    WidgetsBinding.instance.addObserver(this);
    debugPrint('[ChatPage] initState entered');
    _inputFocus.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scroll.removeListener(_onScroll);
    _input.dispose();
    _scroll.dispose();
    _inputFocus.dispose();
    _conversationsControllerForCleanup?.clearActive(widget.chatType);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (widget.chatType == SupportChatType.staff) {
        unawaited(_refreshStaffCurrent());
        return;
      }
      // Do not reload the conversation when returning from an external URL.
      // Keep the current flow step and its options unchanged.
      if (kDebugMode) {
        debugPrint(
          '[ChatPage] App resumed; keeping the current chat state.',
        );
      }
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _initializeChatForCurrentUser();
  }

  void _initializeChatForCurrentUser() {
    _controllerForCleanup ??= ref.read(_chatProvider.notifier);
    if (widget.chatType == SupportChatType.staff &&
        !_hasSubscribedStaffUserChannel) {
      _hasSubscribedStaffUserChannel = true;
      unawaited(_controllerForCleanup!.subscribeStaffUserChannel());
    }

    // Initialize the chat only once.
    // Changing the app language must not reload the current step.
    if (_hasInitializedChat) return;

    _hasInitializedChat = true;

    if (kDebugMode) {
      debugPrint('[Chat] screen initialization started');
    }

    // Wait until the widget tree has finished building before
    // modifying the Riverpod provider.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final conversationsController =
          ref.read(supportConversationsControllerProvider.notifier);
      _conversationsControllerForCleanup = conversationsController;
      conversationsController.markViewed(widget.chatType);
      unawaited(_loadChat(conversationId: widget.conversationId));
    });
  }

  Future<void> _scrollToMessage(String? id) async {
    if (id == null || !_scroll.hasClients) return;
    if (!ref.read(_chatProvider).messages.any((m) => m.id == id)) return;

    // ListView only builds nearby items, so move up until the target exists
    while (_messageKeys[id]?.currentContext == null) {
      final position = _scroll.position;
      if (position.pixels >= position.maxScrollExtent) return;

      _scroll.jumpTo(
        (position.pixels + position.viewportDimension * 0.8)
            .clamp(0.0, position.maxScrollExtent),
      );
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted || !_scroll.hasClients) return;
    }

    final target = _messageKeys[id]!.currentContext!;
    if (!target.mounted) return;
    await Scrollable.ensureVisible(
      target,
      alignment: 0.5,
      duration: const Duration(milliseconds: 300),
    );
  }

  Future<void> _loadChat({String? conversationId}) async {
    final currentState = ref.read(_chatProvider);
    final targetConversationId = conversationId ?? currentState.conversationId;
    final isStaffChat = widget.chatType == SupportChatType.staff;
    final controller = ref.read(_chatProvider.notifier);
    final language = context.locale.languageCode;
    final staffIntroduction =
        isStaffChat ? 'support.staff_introduction'.tr() : null;

    if (isStaffChat && conversationId != null && conversationId.isNotEmpty) {
      await controller.loadCurrentConversation(
        conversationId: conversationId,
        language: language,
        startIfMissing: false,
        useCachedConversationId: false,
      );
    } else if (isStaffChat) {
      await controller.refreshStaffConversation(language: language);
    } else {
      await controller.loadCurrentConversation(
        conversationId: targetConversationId,
        language: language,
        startIfMissing: true,
      );
    }
    if (mounted) _scrollToBottom(animated: false);
    if (!mounted || staffIntroduction == null) return;
    await controller.ensureStaffIntroduction(
      text: staffIntroduction,
      sentAt: _staffIntroductionTime,
    );
  }

  Future<void> _refreshStaffCurrent() async {
    if (!mounted || widget.chatType != SupportChatType.staff) return;
    await ref.read(_chatProvider.notifier).refreshStaffConversation(
          language: context.locale.languageCode,
        );
  }

  Future<void> _refreshCurrentChat() async {
    if (!mounted) return;
    if (widget.chatType == SupportChatType.staff) {
      await _refreshStaffCurrent();
      return;
    }

    final state = ref.read(_chatProvider);
    await ref.read(_chatProvider.notifier).loadCurrentConversation(
          conversationId: state.conversationId,
          language: context.locale.languageCode,
          startIfMissing: false,
        );
  }

  Future<void> _navigateToMainMenu() async {
    final navigated = await ref.read(_chatProvider.notifier).navigateToMainMenu(
          language: context.locale.languageCode,
        );
    if (mounted && navigated) _scrollToBottom();
  }

  Future<void> _startStaffConversation() async {
    setState(() => _staffConversationStarted = true);
    await ref
        .read(_chatProvider.notifier)
        .startConversation(language: context.locale.languageCode);
    if (!mounted) return;

    final state = ref.read(_chatProvider);
    if (state.errorMessage != null) {
      setState(() => _staffConversationStarted = false);
      return;
    }

    _scrollToBottom(animated: false);
  }

  bool get _isNearBottom {
    if (!_scroll.hasClients) return true;
    return _scroll.position.pixels < 80;
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;

    final near = _isNearBottom;
    final shouldShow = !near;

    if (_scroll.position.extentAfter < 300) {
      unawaited(ref.read(_chatProvider.notifier).loadOlderMessages(
            language: context.locale.languageCode,
          ));
    }

    if (shouldShow != _showJumpToLatest || (near && _unreadCount > 0)) {
      setState(() {
        _showJumpToLatest = shouldShow;
        if (near) {
          _unreadCount = 0;
        }
      });
    }
  }

  void _scrollToBottom({bool animated = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      if (animated) {
        _scroll.animateTo(
          0,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
        );
      } else {
        _scroll.jumpTo(0);
      }
    });
  }

  Future<void> _onJumpToLatest() async {
    final dividerIndex = _unreadCount > 0 ? _newMessageDividerIndex : null;
    final messages = ref.read(_chatProvider).messages;
    final messageId = dividerIndex != null &&
            dividerIndex >= 0 &&
            dividerIndex < messages.length
        ? messages[dividerIndex].id
        : null;

    if (!mounted) return;
    setState(() => _unreadCount = 0);
    if (!_scroll.hasClients) return;

    await _scroll.animateTo(
      0,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
    );
    if (!mounted || messageId == null) return;
    await _scrollToMessage(messageId);
  }

  Future<void> _onSendText() async {
    final submittedInput = _input.text;
    final text = submittedInput.trim();
    final replyToMessage = _replyingTo;

    if (text.isEmpty && _pendingImages.isEmpty) return;

    final state = ref.read(_chatProvider);

    if (!state.composerEnabled ||
        state.isSendingMessage ||
        _isSendingPendingImages) {
      return;
    }

    final controller = ref.read(_chatProvider.notifier);
    if (_pendingImages.isEmpty) {
      final sending = controller.sendText(
        text,
        language: context.locale.languageCode,
        replyToMessage: replyToMessage,
      );
      if (ref.read(_chatProvider).isSendingMessage) {
        if (_input.text == submittedInput) _input.clear();
        _clearReply(replyToMessage);
        _scrollToBottom();
      }

      final sent = await sending;
      if (!mounted || !sent) return;

      _clearReply(replyToMessage);
      return;
    }

    setState(() => _isSendingPendingImages = true);

    try {
      final images = List<PlatformFile>.of(_pendingImages);
      final isSingle = images.length == 1;

      for (var i = 0; i < images.length; i++) {
        final image = images[i];
        final sending = controller.sendText(
          isSingle ? text : '',
          language: context.locale.languageCode,
          imageBytes: image.bytes!,
          imageFileName: image.name,
          replyToMessage: replyToMessage,
        );

        // Clear the previews once the first image starts sending
        if (i == 0 && ref.read(_chatProvider).isSendingMessage) {
          setState(_pendingImages.clear);
          if (isSingle && _input.text == submittedInput) _input.clear();
          _clearReply(replyToMessage);
        }
        _scrollToBottom();

        final sent = await sending;
        if (!mounted) return;

        if (!sent) {
          // Put back the images that haven't been attempted yet
          final remaining = images
              .skip(i + 1)
              .where((file) => !_pendingImages.contains(file))
              .toList();
          if (!_pendingImages.contains(image)) {
            setState(() => _pendingImages.insertAll(0, remaining));
          }
          return;
        }
      }

      // With multiple images, send the text separately
      if (!isSingle && text.isNotEmpty) {
        final sending = controller.sendText(
          text,
          language: context.locale.languageCode,
          replyToMessage: replyToMessage,
        );
        if (ref.read(_chatProvider).isSendingMessage &&
            _input.text == submittedInput) {
          _input.clear();
        }
        _scrollToBottom();
        await sending;
      }
    } finally {
      if (mounted) {
        setState(() => _isSendingPendingImages = false);
      }
    }
  }

  void _selectReply(ChatMessage message) {
    if (widget.chatType != SupportChatType.staff ||
        int.tryParse(message.id ?? '') == null) {
      return;
    }
    setState(() => _replyingTo = message);
    FocusScope.of(context).requestFocus(_inputFocus);
  }

  void _clearReply(ChatMessage? expectedMessage) {
    if (_replyingTo == null || _replyingTo != expectedMessage) return;
    setState(() => _replyingTo = null);
  }

  void _onInputChanged(String value) {
    if (widget.chatType != SupportChatType.staff || value.trim().isEmpty) {
      return;
    }
    unawaited(ref.read(_chatProvider.notifier).broadcastTyping());
  }

  void _retryMessage(ChatMessage message) {
    final messageId = message.id;
    if (messageId == null || !_retryingMessageIds.add(messageId)) return;
    setState(() {});

    final isImageOnly =
        message.imageBytes.isNotEmpty && message.text == message.fileName;
    final retryText = isImageOnly ? '' : message.text;
    final language = context.locale.languageCode;

    unawaited(_retryMessageAttempt(messageId, retryText, language, message));
  }

  Future<void> _retryMessageAttempt(
    String messageId,
    String retryText,
    String language,
    ChatMessage message,
  ) async {
    try {
      await ref.read(_chatProvider.notifier).sendText(
            retryText,
            language: language,
            imageBytes:
                message.imageBytes.isEmpty ? null : message.imageBytes.first,
            imageFileName: message.fileName,
            retryMessageId: messageId, // bubble အဟောင်းကို update လုပ်ရန်
          );
    } catch (error, stackTrace) {
      debugPrint('Retry failed for $messageId: $error\n$stackTrace');
    } finally {
      _retryingMessageIds.remove(messageId);
      if (mounted) setState(() {});
    }
  }

  Future<void> _onSelectOption(String optionId) async {
    if (widget.chatType == SupportChatType.staff) return;
    if (_submittingOptionId != null) return;

    setState(() => _submittingOptionId = optionId);
    try {
      final result = await ref.read(_chatProvider.notifier).selectOption(
            optionId,
            language: context.locale.languageCode,
          );
      if (!mounted) return;
      setState(() => _submittingOptionId = null);
      if (result == null || result.action != ChatFlowOptionAction.goToUrl) {
        return;
      }

      await _openFlowUrl(result.url);
    } finally {
      if (mounted && _submittingOptionId != null) {
        setState(() => _submittingOptionId = null);
      }
    }
  }

  Future<void> _openFlowUrl(String? value) async {
    final target = value?.trim() ?? '';
    final uri = target.isEmpty ? null : Uri.tryParse(target);
    if (uri == null) {
      _showFlowUrlError('Invalid Chat Flow URL: $value');
      return;
    }

    if (uri.scheme.isEmpty &&
        uri.authority.isEmpty &&
        uri.path.startsWith('/')) {
      context.go(uri.toString());
      return;
    }

    if ((uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty) {
      try {
        if (await launchUrl(uri, mode: LaunchMode.externalApplication)) {
          return;
        }
      } catch (error) {
        _showFlowUrlError('Could not open Chat Flow URL: $error');
        return;
      }
      _showFlowUrlError('No handler could open Chat Flow URL: $target');
      return;
    }

    _showFlowUrlError('Unsupported Chat Flow URL: $target');
  }

  void _showFlowUrlError(String diagnostic) {
    if (kDebugMode) {
      debugPrint('[Chat Flow] $diagnostic');
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('api.unknown'.tr()),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  String _formatTime(DateTime time) {
    final datetime = time.toUtc().add(
          const Duration(hours: 6, minutes: 30),
        );

    return DateFormat('h:mm a').format(datetime);
  }

  Future<void> _onAttachFile() async {
    const maxImages = 4;
    const maxImageSize = 5 * 1024 * 1024;

    final remaining = maxImages - _pendingImages.length;

    if (remaining <= 0) {
      setState(() => _showFileLimitNotice = true);
      return;
    }

    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      allowMultiple: true,
      withData: true,
    );

    if (result == null || !mounted) return;

    final exceededLimit = result.files.length > remaining;
    final validImages = result.files
        .where((file) {
          final extension = file.extension?.toLowerCase();

          return file.bytes != null &&
              file.size <= maxImageSize &&
              ['jpg', 'jpeg', 'png', 'webp'].contains(extension);
        })
        .take(remaining)
        .toList();

    setState(() {
      _pendingImages.addAll(validImages);
      if (exceededLimit) {
        _showFileLimitNotice = true;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String?>(
      currentUserIdProvider,
      (previous, next) {
        if (previous == next) return;
        setState(() {
          _hasInitializedChat = false;
          _hasSubscribedStaffUserChannel = false;
          _staffConversationStarted = false;
          _controllerForCleanup = null;
          _input.clear();
          _pendingImages.clear();
          _retryingMessageIds.clear();
          _submittingOptionId = null;
          _isSendingPendingImages = false;
          _unreadCount = 0;
          _newMessageDividerIndex = null;
          _messageCountConversationId = null;
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _initializeChatForCurrentUser();
        });
      },
    );
    ref.listen<int>(
      supportHelpTabSelectionRevisionProvider,
      (previous, next) {
        if (previous == null || previous == next) return;
        if (widget.chatType == SupportChatType.staff) {
          unawaited(_refreshStaffCurrent());
        }
        _scrollToBottom(animated: false);
      },
    );
    ref.listen<List<ChatMessage>>(
      _chatProvider.select((state) => state.messages),
      (previous, next) {
        final conversationId = ref.read(_chatProvider).conversationId;
        if (previous == null ||
            conversationId != _messageCountConversationId ||
            next.length < previous.length) {
          _messageCountConversationId = conversationId;
          _unreadCount = 0;
          _newMessageDividerIndex = null;
          _scrollToBottom(animated: false);
          return;
        }

        final previousIds =
            previous.map((message) => message.id).whereType<String>().toSet();
        final addedMessages = next
            .where(
              (message) =>
                  message.id != null && !previousIds.contains(message.id),
            )
            .toList();
        if (addedMessages.isEmpty) return;

        if (addedMessages.last.isMine || _isNearBottom) {
          if (_unreadCount > 0 || _newMessageDividerIndex != null) {
            setState(() {
              _unreadCount = 0;
              _newMessageDividerIndex = null;
            });
          }
          _scrollToBottom();
        } else {
          final incomingMessages =
              addedMessages.where((message) => !message.isMine).toList();
          if (incomingMessages.isEmpty) return;
          final firstIncomingIndex = next.indexWhere(
            (message) => message.id == incomingMessages.first.id,
          );
          setState(() {
            _newMessageDividerIndex ??=
                firstIncomingIndex >= 0 ? firstIncomingIndex : null;
            _unreadCount += incomingMessages.length;
            _showJumpToLatest = true;
          });
        }
      },
    );
    ref.listen(
      _chatProvider.select((state) => state.isOtherTyping),
      (previous, next) {
        if (previous == true || !next || !_isNearBottom) return;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _isNearBottom) {
            _scrollToBottom(animated: false);
          }
        });
      },
    );
    ref.listen(
      _chatProvider.select((state) => state.status),
      (previous, next) {
        if (previous == next) return;
        if (next == ChatConversationStatus.waiting &&
            previous != ChatConversationStatus.waiting) {
          _scrollToBottom(animated: false);
          return;
        }
        if (next == ChatConversationStatus.waiting) {
          _scrollToBottom(animated: false);
        }
      },
    );
    ref.listen(
      _chatProvider.select((state) => state.isStartingChat),
      (previous, next) {
        if (previous == true && next == false) {
          _scrollToBottom(animated: false);
        }
      },
    );
    ref.listen(
      _chatProvider.select((state) => state.errorMessage),
      (previous, next) {
        if (isServerUnavailableMessage(next)) {
          if (widget.chatType == SupportChatType.staff &&
              !_staffConversationStarted) {
            return;
          }
          final current = ref.read(_chatProvider);
          final hasChat = current.hasConversation ||
              current.messages.isNotEmpty ||
              current.flowMessage != null;
          if (hasChat) {
            GlobalServerNotice.showDown();
            ref.read(serverListRecoveryProvider).arm(
                  'support-chat',
                  _loadChat,
                );
          }
          return;
        }
        if (!isUnreachableMessage(next)) return;
        if (widget.chatType == SupportChatType.staff &&
            !_staffConversationStarted) {
          return;
        }
        final current = ref.read(_chatProvider);
        final hasChat = current.hasConversation ||
            current.messages.isNotEmpty ||
            current.flowMessage != null;
        if (hasChat) GlobalOfflineNotice.show();
      },
    );
    ref.listen(
      _chatProvider.select((state) => state.realtimeReconnectRevision),
      (previous, next) {
        if (previous != null && next > previous) {
          if (widget.chatType == SupportChatType.staff &&
              !_staffConversationStarted) {
            return;
          }
          unawaited(
            _loadChat(),
          );
        }
      },
    );
    final state = ref.watch(_chatProvider);
    final isStaffChat = widget.chatType == SupportChatType.staff;
    final inputFocused = _inputFocus.hasFocus;
    final hasExistingChat = state.hasConversation ||
        state.messages.isNotEmpty ||
        state.flowMessage != null;
    final showMainMenuButton = !isStaffChat && state.canSelectOption;
    final showCloseMenu = (!isStaffChat || hasExistingChat) &&
        !state.isClosed &&
        (state.canSendMessage || state.isWaiting);

    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.goNamed(RouteNames.supportConversations);
      },
      child: AppCurvedScaffold(
        title: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.28),
                  width: 0.6,
                ),
              ),
              child: isStaffChat
                  ? const _SupportStaffIcon(
                      size: 20,
                      color: AppColors.onPrimary,
                    )
                  : const _SupportRobotIcon(size: 20),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    (isStaffChat
                            ? 'support.staff_chat_title'
                            : 'support.bot_chat_title')
                        .tr(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.english(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.onPrimary,
                      height: 1.2,
                      letterSpacing: 0,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          color: Color(0xFF35D07F),
                          shape: BoxShape.circle,
                        ),
                        child: SizedBox(width: 6, height: 6),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'support.online_status'.tr(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.english(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: AppColors.onPrimary.withValues(alpha: 0.86),
                          height: 1.2,
                          letterSpacing: 0,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        trailing: showCloseMenu || showMainMenuButton
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (showMainMenuButton)
                    Tooltip(
                      message: 'support.main_menu'.tr(),
                      child: AppCircleIconButton(
                        icon: LucideIcons.house,
                        iconSize: 20,
                        backgroundColor: Colors.white.withValues(alpha: 0.22),
                        onPressed: !state.isLoading &&
                                !state.isSubmittingOption &&
                                !state.isNavigatingToMainMenu
                            ? () => unawaited(_navigateToMainMenu())
                            : null,
                      ),
                    ),
                  if (showCloseMenu) ...[
                    if (showMainMenuButton) const SizedBox(width: 8),
                    PopupMenuButton<String>(
                      icon: const Icon(
                        LucideIcons.ellipsis,
                        color: AppColors.onPrimary,
                        size: 22,
                      ),
                      tooltip: '',
                      color: AppColors.surface,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      offset: const Offset(0, 4),
                      position: PopupMenuPosition.under,
                      constraints: const BoxConstraints(
                        minWidth: 140,
                        maxWidth: 180,
                      ),
                      enabled: !state.isClosingConversation,
                      onSelected: (value) async {
                        if (value == 'close') {
                          await closeConversation();
                        }
                      },
                      itemBuilder: (context) => [
                        PopupMenuItem<String>(
                          value: 'close',
                          height: 32,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                LucideIcons.lock,
                                color: AppColors.error,
                                size: 16,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                context.tr('support.close_conversation'),
                                style: AppTheme.english(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.error,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              )
            : null,
        topBarContentHeight: 48,
        showBack: true,
        onBack: () => context.goNamed(RouteNames.supportConversations),
        body: ColoredBox(
          color: AppColors.background,
          child: isStaffChat
              ? _buildStaffBody(state, inputFocused)
              : (state.isLoading || state.isStartingChat) && !hasExistingChat
                  ? const SupportChatSkeleton()
                  : _buildBody(state, inputFocused),
        ),
      ),
    );
  }

  Future<void> closeConversation() async {
    final closed = await ref.read(_chatProvider.notifier).closeConversation();
    if (!mounted || !closed) return;
  }

  String? _shownChatError(String? message) {
    if (message == null || isUnreachableMessage(message)) return null;
    return message.tr();
  }

  void _update(VoidCallback change) => setState(change);
}
