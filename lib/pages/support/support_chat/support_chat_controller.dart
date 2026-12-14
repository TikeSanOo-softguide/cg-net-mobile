import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/network/offline_navigation.dart';
import '../../../core/session/session_user_id.dart';
import '../../../core/storage/local_prefs/local_prefs.dart';
import '../../../data/chat/chat_repository.dart';
import '../../../data/chat/chat_realtime_service.dart';
import '../../../data/chat/chat_transcript_cache.dart';

enum ChatMessageStatus { sending, sent, failed }

class ChatMessage {
  const ChatMessage({
    required this.text,
    required this.isMine,
    required this.sentAt,
    this.status = ChatMessageStatus.sent,
    this.flowOptions = const [],
    this.selectedOption,
    this.id,
    this.conversationId,
    this.senderType = '',
    this.fileName,
    this.imageBytes = const [],
    this.imageUrl,
  });

  final String? id;
  final String? conversationId;
  final String senderType;
  final String text;
  final bool isMine;
  final DateTime sentAt;
  final ChatMessageStatus status;
  final ChatFlowOption? selectedOption;
  final List<ChatFlowOption> flowOptions;
  final String? fileName;
  final List<Uint8List> imageBytes;
  final String? imageUrl;

  ChatMessage withStatus(ChatMessageStatus status) {
    return ChatMessage(
      id: id,
      conversationId: conversationId,
      senderType: senderType,
      text: text,
      isMine: isMine,
      sentAt: sentAt,
      status: status,
      selectedOption: selectedOption,
      flowOptions: flowOptions,
      fileName: fileName,
      imageBytes: imageBytes,
      imageUrl: imageUrl,
    );
  }
}

const _staffIntroductionMessageId = 'staff-introduction';

int _compareChatMessages(ChatMessage left, ChatMessage right) {
  final timeOrder = left.sentAt.compareTo(right.sentAt);
  if (timeOrder != 0) return timeOrder;
  final leftNumericId = int.tryParse(left.id ?? '');
  final rightNumericId = int.tryParse(right.id ?? '');
  if (leftNumericId != null && rightNumericId != null) {
    return leftNumericId.compareTo(rightNumericId);
  }
  return (left.id ?? '').compareTo(right.id ?? '');
}

class SupportChatState {
  const SupportChatState({
    this.status = ChatConversationStatus.unknown,
    this.conversationId,
    this.flowMessage,
    this.options = const [],
    this.messages = const [],
    this.isLoading = false,
    this.isSubmittingOption = false,
    this.isNavigatingToMainMenu = false,
    this.isStartingChat = false,
    this.isSendingMessage = false,
    this.isClosingConversation = false,
    this.realtimeReconnectRevision = 0,
    this.errorMessage,
    this.canSendMessageFlag = false,
    this.canSelectOptionFlag = false,
    this.isClosedFlag = false,
    this.canStartNewConversationFlag = true,
  });

  final ChatConversationStatus status;
  final String? conversationId;
  final String? flowMessage;
  final List<ChatFlowOption> options;
  final List<ChatMessage> messages;
  final bool isLoading;
  final bool isSubmittingOption;
  final bool isNavigatingToMainMenu;
  final bool isStartingChat;
  final bool isSendingMessage;
  final bool isClosingConversation;
  final int realtimeReconnectRevision;
  final String? errorMessage;
  final bool canSendMessageFlag;
  final bool canSelectOptionFlag;
  final bool isClosedFlag;
  final bool canStartNewConversationFlag;

  bool get hasConversation =>
      conversationId != null || status != ChatConversationStatus.unknown;
  bool get isWaiting => status == ChatConversationStatus.waiting;
  bool get isChatFlow => status == ChatConversationStatus.chatFlow;
  bool get isOpen => status == ChatConversationStatus.open;
  bool get isClosed => isClosedFlag;
  bool get canSendMessage => canSendMessageFlag;
  bool get canSelectOption => canSelectOptionFlag;
  bool get canStartNewConversation => canStartNewConversationFlag;
  bool get composerEnabled =>
      canSendMessage &&
      !isLoading &&
      !isSendingMessage &&
      !isClosingConversation;

  SupportChatState copyWith({
    ChatConversationStatus? status,
    String? conversationId,
    String? flowMessage,
    List<ChatFlowOption>? options,
    List<ChatMessage>? messages,
    bool? isLoading,
    bool? isSubmittingOption,
    bool? isNavigatingToMainMenu,
    bool? isStartingChat,
    bool? isSendingMessage,
    bool? isClosingConversation,
    int? realtimeReconnectRevision,
    String? errorMessage,
    bool? canSendMessageFlag,
    bool? canSelectOptionFlag,
    bool? isClosedFlag,
    bool? canStartNewConversationFlag,
    bool clearConversationId = false,
    bool clearFlowMessage = false,
    bool clearErrorMessage = false,
  }) {
    return SupportChatState(
      status: status ?? this.status,
      conversationId:
          clearConversationId ? null : conversationId ?? this.conversationId,
      flowMessage: clearFlowMessage ? null : flowMessage ?? this.flowMessage,
      options: options ?? this.options,
      messages: messages ?? this.messages,
      isLoading: isLoading ?? this.isLoading,
      isSubmittingOption: isSubmittingOption ?? this.isSubmittingOption,
      isNavigatingToMainMenu:
          isNavigatingToMainMenu ?? this.isNavigatingToMainMenu,
      isStartingChat: isStartingChat ?? this.isStartingChat,
      isSendingMessage: isSendingMessage ?? this.isSendingMessage,
      isClosingConversation:
          isClosingConversation ?? this.isClosingConversation,
      realtimeReconnectRevision:
          realtimeReconnectRevision ?? this.realtimeReconnectRevision,
      errorMessage:
          clearErrorMessage ? null : errorMessage ?? this.errorMessage,
      canSendMessageFlag: canSendMessageFlag ?? this.canSendMessageFlag,
      canSelectOptionFlag: canSelectOptionFlag ?? this.canSelectOptionFlag,
      isClosedFlag: isClosedFlag ?? this.isClosedFlag,
      canStartNewConversationFlag:
          canStartNewConversationFlag ?? this.canStartNewConversationFlag,
    );
  }

  factory SupportChatState.fromConversation(
      ChatConversationModel? conversation) {
    final messages = <ChatMessage>[];
    final messageIds = <String>{};
    for (final message
        in conversation?.messages ?? const <ChatMessageModel>[]) {
      final id = message.id?.isNotEmpty == true ? message.id : null;
      if (id != null && !messageIds.add(id)) continue;
      final isMine = (message.role).toLowerCase() == 'user' ||
          (message.role).toLowerCase() == 'customer';
      messages.add(ChatMessage(
        id: id,
        conversationId: message.conversationId,
        text: message.text,
        isMine: isMine,
        senderType: message.role,
        sentAt: message.createdAt ?? DateTime.now(),
        selectedOption: message.selectedOption,
        flowOptions: message.flowOptions,
        imageUrl: message.attachmentUrl,
      ));
    }
    messages.sort(_compareChatMessages);

    return SupportChatState(
      status: conversation?.status ?? ChatConversationStatus.unknown,
      conversationId: conversation?.id,
      flowMessage: conversation?.message,
      options: conversation?.options ?? const [],
      messages: messages,
      canSendMessageFlag: conversation?.canSendMessage ?? false,
      canSelectOptionFlag: conversation?.canSelectOption ?? false,
      isClosedFlag: conversation?.isClosedFlag ?? false,
      canStartNewConversationFlag:
          conversation?.canStartNewConversation ?? false,
      isLoading: false,
      isSubmittingOption: false,
      isStartingChat: false,
      isSendingMessage: false,
    );
  }
}

class SupportChatController extends StateNotifier<SupportChatState> {
  SupportChatController(
    this._repository,
    this._realtime, {
    required String? userId,
    SharedPreferences? preferences,
    ChatChannel channel = ChatChannel.bot,
  })  : _userId = userId?.trim(),
        _cache = ChatTranscriptCache(
          preferences,
          channel: channel,
          ownerId: userId,
        ),
        _channel = channel,
        super(const SupportChatState()) {
    final cached =
        _userId == null || _userId.isEmpty ? null : _readCachedState();
    if (cached != null) state = cached;
    _realtimeEventsSubscription = _realtime.events.listen(
      _handleRealtimeEvent,
      onError: (Object error, StackTrace stackTrace) {
        if (kDebugMode) {
          debugPrint('[Chat realtime] Event stream error: $error');
          debugPrintStack(stackTrace: stackTrace);
        }
      },
    );
    _realtimeConnectionSubscription = _realtime.connectionStates.listen(
      (connectionState) {
        if (connectionState != ChatRealtimeConnectionState.connected) return;
        if (!_hasConnectedRealtime) {
          _hasConnectedRealtime = true;
          return;
        }
        state = state.copyWith(
          realtimeReconnectRevision: state.realtimeReconnectRevision + 1,
        );
      },
    );
  }

  final ChatRepository _repository;
  final ChatRealtimeClient _realtime;
  final String? _userId;
  final ChatTranscriptCache _cache;
  final ChatChannel _channel;
  String? _staffRealtimeUserId;

  Future<void> ensureStaffIntroduction({
    required String text,
    required DateTime sentAt,
  }) async {
    if (_channel != ChatChannel.staff ||
        state.conversationId != null ||
        state.messages.isNotEmpty ||
        state.flowMessage != null) {
      return;
    }

    state = state.copyWith(
      messages: [
        ChatMessage(
          id: _staffIntroductionMessageId,
          senderType: 'system',
          text: text,
          isMine: false,
          sentAt: sentAt,
        ),
      ],
    );
    await _cache.save(_cachedStateJson(state));
  }

  Future<void> subscribeStaffUserChannel() async {
    final userId = _userId;
    if (_channel != ChatChannel.staff ||
        !mounted ||
        userId == null ||
        userId.isEmpty) {
      debugPrint(
          '[Chat realtime] Cannot subscribe without the authenticated user ID.');
      return;
    }
    if (_staffRealtimeUserId == userId) return;

    final previousUserId = _staffRealtimeUserId;
    _staffRealtimeUserId = userId;
    if (previousUserId != null) {
      await _realtime.unsubscribeUser(previousUserId);
    }
    if (!mounted || _staffRealtimeUserId != userId) return;
    await _realtime.subscribeUser(userId);
    if (!mounted || _staffRealtimeUserId != userId) {
      await _realtime.unsubscribeUser(userId);
    }
  }

  List<ChatMessage> _preservedStaffIntroduction(
    SupportChatState previousState,
  ) {
    if (_channel != ChatChannel.staff) return const [];
    return previousState.messages
        .where((message) => message.id == _staffIntroductionMessageId)
        .take(1)
        .toList();
  }

  @override
  set state(SupportChatState value) {
    if (!mounted) return;
    super.state = value;
    _persist(value);
  }

  bool _hasTranscript(SupportChatState value) {
    return value.messages.isNotEmpty ||
        (value.conversationId != null && value.conversationId!.isNotEmpty) ||
        (value.flowMessage?.trim().isNotEmpty ?? false);
  }

  void _persist(SupportChatState value) {
    if (_userId == null || _userId.isEmpty) return;
    if (value.isLoading || value.isStartingChat) return;
    if (!_hasTranscript(value)) {
      unawaited(_cache.clear());
      return;
    }
    unawaited(_cache.save(_cachedStateJson(value)));
  }

  Map<String, dynamic> _cachedStateJson(SupportChatState value) {
    return {
      'status': value.status.name,
      'conversationId': value.conversationId,
      'flowMessage': value.flowMessage,
      'options': value.options.map(_optionJson).toList(),
      'messages': value.messages
          .where((message) => message.status == ChatMessageStatus.sent)
          .map(_messageJson)
          .toList(),
      'canSendMessage': value.canSendMessageFlag,
      'canSelectOption': value.canSelectOptionFlag,
      'isClosed': value.isClosedFlag,
      'canStartNewConversation': value.canStartNewConversationFlag,
    };
  }

  SupportChatState? _readCachedState() {
    final json = _cache.read();
    if (json == null) return null;
    final messages = json['messages'] is List
        ? (json['messages'] as List)
            .whereType<Map>()
            .map((item) => _messageFromJson(Map<String, dynamic>.from(item)))
            .toList()
        : const <ChatMessage>[];
    final options = json['options'] is List
        ? (json['options'] as List)
            .whereType<Map>()
            .map((item) => _optionFromJson(Map<String, dynamic>.from(item)))
            .toList()
        : const <ChatFlowOption>[];
    final conversationId = json['conversationId']?.toString();
    final flowMessage = json['flowMessage']?.toString();
    final restored = SupportChatState(
      status: _statusFromName(json['status']?.toString()),
      conversationId: conversationId == null || conversationId.isEmpty
          ? null
          : conversationId,
      flowMessage: flowMessage == null || flowMessage.trim().isEmpty
          ? null
          : flowMessage,
      options: options,
      messages: messages,
      canSendMessageFlag: json['canSendMessage'] == true,
      canSelectOptionFlag: json['canSelectOption'] == true,
      isClosedFlag: json['isClosed'] == true,
      canStartNewConversationFlag: json['canStartNewConversation'] == true,
    );
    if (!_hasTranscript(restored)) return null;
    return restored;
  }

  ChatConversationStatus _statusFromName(String? name) {
    for (final status in ChatConversationStatus.values) {
      if (status.name == name) return status;
    }
    return ChatConversationStatus.unknown;
  }

  Map<String, dynamic> _optionJson(ChatFlowOption option) {
    return {
      'id': option.id,
      'label': option.label,
      'value': option.value,
      'translations': option.translations,
    };
  }

  ChatFlowOption _optionFromJson(Map<String, dynamic> json) {
    final translations = json['translations'] is Map
        ? Map<String, String>.from(
            (json['translations'] as Map).map(
              (key, value) => MapEntry('$key', '$value'),
            ),
          )
        : const <String, String>{};
    return ChatFlowOption(
      id: '${json['id'] ?? ''}',
      label: '${json['label'] ?? ''}',
      value: json['value']?.toString(),
      translations: translations,
    );
  }

  Map<String, dynamic> _messageJson(ChatMessage message) {
    return {
      'id': message.id,
      'conversationId': message.conversationId,
      'senderType': message.senderType,
      'text': message.text,
      'isMine': message.isMine,
      'sentAt': message.sentAt.toUtc().toIso8601String(),
      'fileName': message.fileName,
      'imageUrl': message.imageUrl,
      'selectedOption': message.selectedOption == null
          ? null
          : _optionJson(message.selectedOption!),
      'flowOptions': message.flowOptions.map(_optionJson).toList(),
    };
  }

  ChatMessage _messageFromJson(Map<String, dynamic> json) {
    final id = json['id']?.toString();
    final conversationId = json['conversationId']?.toString();
    final selected = json['selectedOption'];
    return ChatMessage(
      id: id == null || id.isEmpty ? null : id,
      conversationId: conversationId == null || conversationId.isEmpty
          ? null
          : conversationId,
      senderType: '${json['senderType'] ?? ''}',
      text: '${json['text'] ?? ''}',
      isMine: json['isMine'] == true,
      sentAt: DateTime.tryParse('${json['sentAt'] ?? ''}') ?? DateTime.now(),
      fileName: json['fileName']?.toString(),
      imageUrl: json['imageUrl']?.toString(),
      selectedOption: selected is Map
          ? _optionFromJson(Map<String, dynamic>.from(selected))
          : null,
      flowOptions: json['flowOptions'] is List
          ? (json['flowOptions'] as List)
              .whereType<Map>()
              .map((item) => _optionFromJson(Map<String, dynamic>.from(item)))
              .toList()
          : const [],
    );
  }

  int _clientMessageSequence = 0;
  int _activeRequestId = 0;
  String? _realtimeConversationId;
  bool _hasConnectedRealtime = false;
  late final StreamSubscription<ChatRealtimeEvent> _realtimeEventsSubscription;
  late final StreamSubscription<ChatRealtimeConnectionState>
      _realtimeConnectionSubscription;

  Future<void> loadCurrentConversation({
    String? conversationId,
    String language = 'en',
    bool startIfMissing = true,
    bool useCachedConversationId = true,
  }) async {
    if (_userId == null || _userId.isEmpty || !mounted) return;
    debugPrint('[ChatInit] 1. loadCurrentConversation entered');
    final initializationTimer = Stopwatch()..start();
    final requestId = ++_activeRequestId;
    final previousState = state;
    final targetConversationId = conversationId ??
        (useCachedConversationId ? previousState.conversationId : null);
    final keepVisible = _hasTranscript(previousState);
    state = keepVisible
        ? state.copyWith(clearErrorMessage: true)
        : state.copyWith(isLoading: true, clearErrorMessage: true);
    final conversationsTimer = Stopwatch()..start();
    if (kDebugMode) {
      debugPrint('[Chat] loading conversations started');
    }
    try {
      debugPrint('[ChatInit] 2. calling fetchCurrentConversation');
      var conversation = await _repository.fetchCurrentConversation(
        conversationId: targetConversationId,
        language: language,
        channel: _channel,
      );
      debugPrint('[ChatInit] 3. fetchCurrentConversation completed');
      if (kDebugMode) {
        debugPrint(
          '[Chat] loading conversations completed: ${conversationsTimer.elapsedMilliseconds} ms',
        );
        debugPrint(
          '[Chat] messages loaded with conversation response: ${conversation.messages.length}',
        );
      }
      if (requestId != _activeRequestId) return;

      final noActiveConversation = (conversation.id == null ||
              conversation.status == ChatConversationStatus.unknown) &&
          !conversation.isActive &&
          !conversation.isClosed &&
          conversation.options.isEmpty &&
          conversation.message == null &&
          conversation.messages.isEmpty;

      if (noActiveConversation) {
        _unsubscribeCurrentConversationInBackground();
        state = SupportChatState(
          status: ChatConversationStatus.unknown,
          realtimeReconnectRevision: previousState.realtimeReconnectRevision,
          options: const [],
          messages: _preservedStaffIntroduction(previousState),
          canSendMessageFlag: conversation.canSendMessage,
          canSelectOptionFlag: conversation.canSelectOption,
          isClosedFlag: conversation.isClosedFlag,
          canStartNewConversationFlag: conversation.canStartNewConversation,
        );
        if (startIfMissing && _channel == ChatChannel.bot) {
          await startConversation(language: language);
        }
        if (kDebugMode) {
          debugPrint(
            '[Chat] screen initialization completed: ${initializationTimer.elapsedMilliseconds} ms',
          );
        }
        return;
      }

      var status = conversation.status;
      if (status == ChatConversationStatus.unknown &&
          (conversation.options.isNotEmpty || conversation.message != null)) {
        status = ChatConversationStatus.chatFlow;
      }

      final loadedState =
          SupportChatState.fromConversation(conversation).copyWith(
        status: status,
      );
      final sameConversation = previousState.conversationId != null &&
          previousState.conversationId == loadedState.conversationId;
      final historyOptions = _mostRecentFlowOptions(
        loadedState.messages,
        prompt: loadedState.flowMessage,
      );
      final restoredOptions = loadedState.options.isNotEmpty
          ? loadedState.options
          : status != ChatConversationStatus.chatFlow
              ? const <ChatFlowOption>[]
              : historyOptions.isNotEmpty
                  ? historyOptions
                  : sameConversation
                      ? previousState.options.isNotEmpty
                          ? previousState.options
                          : _mostRecentFlowOptions(
                              previousState.messages,
                              prompt: loadedState.flowMessage,
                            )
                      : const <ChatFlowOption>[];
      final hasStaffIntroduction =
          _preservedStaffIntroduction(previousState).isNotEmpty;
      final messagesToMerge =
          sameConversation ? state.messages : previousState.messages;
      final mergedMessages = sameConversation || hasStaffIntroduction
          ? _mergeMessages(messagesToMerge, loadedState.messages)
          : loadedState.messages;

      state = loadedState.copyWith(
        options: restoredOptions,
        messages: mergedMessages,
        isSendingMessage: sameConversation && state.isSendingMessage,
        realtimeReconnectRevision: previousState.realtimeReconnectRevision,
        isLoading: false,
      );
      _subscribeToConversation(loadedState.conversationId);
      if (kDebugMode) {
        debugPrint(
          '[Chat] screen initialization completed: ${initializationTimer.elapsedMilliseconds} ms',
        );
      }
    } on ApiException catch (error) {
      if (requestId != _activeRequestId) return;

      if (error.statusCode == 404 &&
          (_channel == ChatChannel.staff || targetConversationId != null)) {
        debugPrint(
          '[Chat] No ${_channel.name} conversation found; clearing its cached transcript.',
        );
        await _unsubscribeCurrentConversation();
        if (requestId != _activeRequestId) return;
        await _cache.clear();
        if (requestId != _activeRequestId) return;
        state = SupportChatState(
          realtimeReconnectRevision: previousState.realtimeReconnectRevision,
          messages: _preservedStaffIntroduction(previousState),
          canStartNewConversationFlag: true,
        );
        if (_channel == ChatChannel.bot && startIfMissing) {
          await startConversation(language: language);
        }
        return;
      }

      if (kDebugMode) {
        debugPrint(
          '[Chat] loading conversations failed after ${conversationsTimer.elapsedMilliseconds} ms: ${error.messageKey}',
        );
        debugPrint(
          '[Chat] screen initialization failed after ${initializationTimer.elapsedMilliseconds} ms',
        );
      }
      state = state.copyWith(
        isLoading: false,
        errorMessage: storedApiMessage(error, messageKeyOnly: true),
        isSendingMessage: false,
      );
    } catch (error, stackTrace) {
      if (requestId != _activeRequestId) return;
      if (kDebugMode) {
        debugPrint('[Chat] Loading current conversation failed: $error');
        debugPrintStack(stackTrace: stackTrace);
        debugPrint(
          '[Chat] loading conversations failed after ${conversationsTimer.elapsedMilliseconds} ms',
        );
        debugPrint(
          '[Chat] screen initialization failed after ${initializationTimer.elapsedMilliseconds} ms',
        );
      }
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'api.unknown',
        isSendingMessage: false,
      );
    }
  }

  Future<void> refreshStaffConversation({String language = 'en'}) async {
    if (_channel != ChatChannel.staff) return;
    await loadCurrentConversation(
      language: language,
      startIfMissing: false,
      useCachedConversationId: false,
    );
  }

  List<ChatFlowOption> _mostRecentFlowOptions(
    List<ChatMessage> messages, {
    String? prompt,
  }) {
    for (final message in messages.reversed) {
      if (!message.isMine &&
          message.flowOptions.isNotEmpty &&
          (prompt == null || message.text.trim() == prompt.trim())) {
        return message.flowOptions;
      }
    }
    return const [];
  }

  Future<void> _unsubscribeCurrentConversation() async {
    final conversationId = _realtimeConversationId;
    _realtimeConversationId = null;
    if (conversationId != null) {
      await _unsubscribeConversation(conversationId);
    }
  }

  Future<void> _unsubscribeConversation(String conversationId) async {
    try {
      await _realtime.unsubscribeConversation(conversationId);
    } catch (error) {
      if (kDebugMode) {
        debugPrint(
          '[Reverb] unsubscribe failed for conversation $conversationId: $error',
        );
      }
    }
  }

  void _unsubscribeCurrentConversationInBackground() {
    unawaited(_unsubscribeCurrentConversation());
  }

  Future<void> startConversation({String language = 'en'}) async {
    if (_userId == null ||
        _userId.isEmpty ||
        !state.canStartNewConversation ||
        state.isStartingChat ||
        state.isSubmittingOption) {
      return;
    }
    final requestId = ++_activeRequestId;
    final startTimer = Stopwatch()..start();
    state = state.copyWith(
      isStartingChat: true,
      isLoading: true,
      clearErrorMessage: true,
    );
    if (kDebugMode) {
      debugPrint('[Chat] starting conversation request started');
    }
    try {
      final conversation = await _repository.startConversation(
        language: language,
        channel: _channel,
      );
      if (kDebugMode) {
        debugPrint(
          '[Chat] starting conversation request completed: ${startTimer.elapsedMilliseconds} ms',
        );
      }
      if (requestId != _activeRequestId) return;

      var status = conversation.status;
      if (status == ChatConversationStatus.unknown) {
        status = ChatConversationStatus.chatFlow;
      }

      final newState = SupportChatState.fromConversation(conversation).copyWith(
        messages: _mergeMessages(state.messages,
            SupportChatState.fromConversation(conversation).messages),
        status: status,
        isStartingChat: false,
        isLoading: false,
      );
      state = newState;
      _subscribeToConversation(newState.conversationId);
    } on ApiException catch (error) {
      if (requestId != _activeRequestId) return;
      if (kDebugMode) {
        debugPrint(
          '[Chat] starting conversation request failed after ${startTimer.elapsedMilliseconds} ms: ${error.messageKey}',
        );
      }
      state = state.copyWith(
        isStartingChat: false,
        isLoading: false,
        errorMessage: storedApiMessage(error, messageKeyOnly: true),
      );
    } catch (error, stackTrace) {
      if (requestId != _activeRequestId) return;
      if (kDebugMode) {
        debugPrint('[Chat] Starting conversation failed: $error');
        debugPrintStack(stackTrace: stackTrace);
        debugPrint(
          '[Chat] starting conversation request failed after ${startTimer.elapsedMilliseconds} ms',
        );
      }
      state = state.copyWith(
        isStartingChat: false,
        isLoading: false,
        errorMessage: 'api.unknown',
      );
    }
  }

  Future<ChatOptionSelectionResult?> selectOption(
    String optionId, {
    String language = 'en',
  }) async {
    if (_channel == ChatChannel.staff) return null;
    final conversationId = state.conversationId;
    if (!state.canSelectOption ||
        state.isSubmittingOption ||
        state.isClosingConversation ||
        optionId.trim().isEmpty ||
        conversationId == null) {
      return null;
    }
    final requestId = ++_activeRequestId;

    final selectedOption = state.options.firstWhere(
      (opt) =>
          opt.id == optionId || opt.value == optionId || opt.label == optionId,
      orElse: () => ChatFlowOption(id: optionId, label: optionId),
    );

    final currentFlowMsg = state.flowMessage;
    final currentFlowOpts = List<ChatFlowOption>.from(state.options);

    final updatedMessages = List<ChatMessage>.from(state.messages);
    final lastMsg = updatedMessages.isNotEmpty ? updatedMessages.last : null;
    final lastIsBot = lastMsg != null && !lastMsg.isMine;

    if (lastIsBot &&
        (currentFlowMsg == null ||
            lastMsg.text.trim() == currentFlowMsg.trim())) {
      updatedMessages[updatedMessages.length - 1] = ChatMessage(
        id: lastMsg.id,
        conversationId: lastMsg.conversationId,
        senderType: lastMsg.senderType,
        text: lastMsg.text,
        isMine: false,
        sentAt: lastMsg.sentAt,
        flowOptions: currentFlowOpts,
        fileName: lastMsg.fileName,
        imageUrl: lastMsg.imageUrl,
      );
    } else if (currentFlowMsg != null && currentFlowMsg.isNotEmpty) {
      updatedMessages.add(ChatMessage(
        id: 'flow-bot-${DateTime.now().millisecondsSinceEpoch}',
        text: currentFlowMsg,
        isMine: false,
        sentAt: DateTime.now(),
        flowOptions: currentFlowOpts,
      ));
    }

    updatedMessages.add(ChatMessage(
      id: 'flow-user-${DateTime.now().millisecondsSinceEpoch}',
      text: selectedOption.label,
      isMine: true,
      sentAt: DateTime.now().add(const Duration(milliseconds: 1)),
    ));

    state = state.copyWith(
      messages: updatedMessages,
      isSubmittingOption: true,
      clearErrorMessage: true,
    );

    try {
      final result = await _repository.selectOption(
        conversationId: conversationId,
        optionId: optionId,
        language: language,
      );
      if (requestId != _activeRequestId) return null;

      final conversation = result.conversation;
      var status = conversation.status;
      if (status == ChatConversationStatus.unknown &&
          (conversation.options.isNotEmpty || conversation.message != null)) {
        status = ChatConversationStatus.chatFlow;
      }

      final updatedState = SupportChatState.fromConversation(conversation);
      final isNextStep = result.action == ChatFlowOptionAction.goToStep;
      final shouldKeepCurrentStep =
          result.action == ChatFlowOptionAction.goToUrl;
      final actionReply = updatedState.flowMessage?.trim() ?? '';
      final mergedMessages = shouldKeepCurrentStep
          ? _mergeMessages(updatedMessages, const <ChatMessage>[])
          : _mergeMessages(updatedMessages, updatedState.messages);
      if (!isNextStep &&
          !shouldKeepCurrentStep &&
          actionReply.isNotEmpty &&
          !mergedMessages.any(
            (message) => !message.isMine && message.text.trim() == actionReply,
          )) {
        mergedMessages.add(ChatMessage(
          id: 'flow-reply-${DateTime.now().millisecondsSinceEpoch}',
          conversationId: updatedState.conversationId,
          senderType: 'system',
          text: actionReply,
          isMine: false,
          sentAt: DateTime.now(),
        ));
      }
      state = updatedState.copyWith(
        flowMessage:
            shouldKeepCurrentStep ? currentFlowMsg : updatedState.flowMessage,
        options: shouldKeepCurrentStep
            ? currentFlowOpts
            : isNextStep
                ? updatedState.options
                : const [],
        messages: mergedMessages,
        status:
            shouldKeepCurrentStep ? ChatConversationStatus.chatFlow : status,
        isSubmittingOption: false,
        realtimeReconnectRevision: state.realtimeReconnectRevision,
      );
      _subscribeToConversation(updatedState.conversationId);
      return result;
    } on ApiException catch (error) {
      if (requestId != _activeRequestId) return null;
      if (_isStaleOption(error) && state.conversationId == conversationId) {
        await loadCurrentConversation(
          conversationId: conversationId,
          language: language,
          startIfMissing: _channel != ChatChannel.staff,
        );
        if (mounted) {
          state = state.copyWith(errorMessage: 'support.option_expired');
        }
        return null;
      }
      state = state.copyWith(
        isSubmittingOption: false,
        errorMessage: storedApiMessage(error, messageKeyOnly: true),
      );
      return null;
    } catch (error, stackTrace) {
      if (requestId != _activeRequestId) return null;
      if (kDebugMode) {
        debugPrint('[Chat] Selecting option failed: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
      state = state.copyWith(
        isSubmittingOption: false,
        errorMessage: 'api.unknown',
      );
      return null;
    }
  }

  bool _isStaleOption(ApiException error) {
    final response = error.responseData;
    return response is Map && response['code'] == 'stale_chat_option';
  }

  Future<bool> navigateToMainMenu({String language = 'en'}) async {
    if (_channel == ChatChannel.staff) return false;
    final conversationId = state.conversationId;
    if (!state.canSelectOption ||
        state.isLoading ||
        state.isSubmittingOption ||
        state.isNavigatingToMainMenu ||
        state.isClosingConversation ||
        conversationId == null) {
      return false;
    }

    final requestId = ++_activeRequestId;
    final previousState = state;
    state = state.copyWith(
      isNavigatingToMainMenu: true,
      clearErrorMessage: true,
    );

    try {
      final conversation = await _repository.navigateToMainMenu(
        conversationId: conversationId,
        language: language,
      );
      if (requestId != _activeRequestId) return false;
      if (conversation.id != conversationId ||
          conversation.status != ChatConversationStatus.chatFlow) {
        throw const ApiException(ApiFailure.unknown);
      }

      final updatedState = SupportChatState.fromConversation(conversation);
      state = updatedState.copyWith(
        messages: _mergeMessages(previousState.messages, updatedState.messages),
        isNavigatingToMainMenu: false,
        realtimeReconnectRevision: previousState.realtimeReconnectRevision,
      );
      _subscribeToConversation(updatedState.conversationId);
      return true;
    } on ApiException catch (error) {
      if (requestId != _activeRequestId) return false;
      state = state.copyWith(
        isNavigatingToMainMenu: false,
        errorMessage: storedApiMessage(error, messageKeyOnly: true),
      );
      return false;
    } catch (error, stackTrace) {
      if (requestId != _activeRequestId) return false;
      if (kDebugMode) {
        debugPrint('[Chat] Navigating to main menu failed: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
      state = state.copyWith(
        isNavigatingToMainMenu: false,
        errorMessage: 'api.unknown',
      );
      return false;
    }
  }

  Future<bool> closeConversation() async {
    final conversationId = state.conversationId;
    if ((!state.canSendMessage && !state.isWaiting) ||
        state.isClosed ||
        state.isClosingConversation ||
        state.isLoading ||
        state.isSendingMessage ||
        state.isSubmittingOption ||
        state.isNavigatingToMainMenu ||
        conversationId == null) {
      return false;
    }

    final requestId = ++_activeRequestId;
    state = state.copyWith(
      isClosingConversation: true,
      clearErrorMessage: true,
    );

    try {
      await _repository.closeConversation(conversationId: conversationId);
      if (requestId != _activeRequestId) return false;

      state = state.copyWith(
        status: ChatConversationStatus.closed,
        options: const [],
        isClosingConversation: false,
        canSendMessageFlag: false,
        canSelectOptionFlag: false,
        isClosedFlag: true,
        canStartNewConversationFlag: true,
        clearFlowMessage: true,
        clearErrorMessage: true,
      );
      await _unsubscribeCurrentConversation();
      return true;
    } on ApiException catch (error) {
      if (requestId != _activeRequestId) return false;
      state = state.copyWith(
        isClosingConversation: false,
        errorMessage: storedApiMessage(error, messageKeyOnly: true),
      );
      return false;
    } catch (error, stackTrace) {
      if (requestId != _activeRequestId) return false;
      if (kDebugMode) {
        debugPrint('[Chat] closing conversation failed: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
      state = state.copyWith(
        isClosingConversation: false,
        errorMessage: 'api.unknown',
      );
      return false;
    }
  }

  void _subscribeToConversation(String? conversationId) {
    if (conversationId == null || conversationId == _realtimeConversationId) {
      return;
    }
    final previousConversationId = _realtimeConversationId;
    _realtimeConversationId = conversationId;
    if (previousConversationId != null) {
      unawaited(_unsubscribeConversation(previousConversationId));
    }
    unawaited(_subscribe(conversationId));
  }

  Future<void> _subscribe(String conversationId) async {
    try {
      await _realtime.subscribeConversation(conversationId);
    } catch (error) {
      if (kDebugMode) {
        debugPrint(
          '[Reverb] subscription failed for conversation $conversationId: $error',
        );
      }
    }
    if (!mounted || _realtimeConversationId != conversationId) {
      await _unsubscribeConversation(conversationId);
    }
  }

  Future<void> leaveChat() async {
    final userId = _staffRealtimeUserId;
    _staffRealtimeUserId = null;
    final conversationId = _realtimeConversationId;
    _realtimeConversationId = null;
    if (conversationId != null) {
      await _unsubscribeConversation(conversationId);
    }
    if (userId != null) {
      await _realtime.unsubscribeUser(userId);
    }
  }

  void _handleRealtimeEvent(ChatRealtimeEvent event) {
    if (!mounted) return;
    switch (event) {
      case ChatRealtimeMessageEvent(:final message):
        if (message.channel != _channel) return;
        if (_channel == ChatChannel.staff) {
          unawaited(refreshStaffConversation());
          return;
        }
        final conversationId = state.conversationId;
        if (conversationId == null ||
            message.conversationId != conversationId ||
            message.id == null) {
          return;
        }
        final incoming = ChatMessage(
          id: message.id,
          conversationId: message.conversationId,
          text: message.text,
          isMine: _isCustomerMessage(message.role),
          senderType: message.role,
          sentAt: message.createdAt ?? DateTime.now(),
          flowOptions: message.flowOptions,
          imageUrl: message.attachmentUrl,
        );
        state = state.copyWith(
          messages: _mergeMessages(state.messages, [incoming]),
        );
        if (kDebugMode) {
          debugPrint(
            '[Chat controller] Added message ${message.id}; count=${state.messages.length}',
          );
        }
        break;
      case ChatRealtimeConversationStartedEvent(:final channel):
        if (_channel != ChatChannel.staff || channel != ChatChannel.staff) {
          return;
        }
        unawaited(refreshStaffConversation());
        break;
      case ChatRealtimeConversationEvent(
          :final conversationId,
          :final status,
          :final channel,
          :final canSendMessage,
          :final canSelectOption,
          :final isClosed,
          :final canStartNewConversation,
        ):
        if (channel != _channel) return;
        if (state.conversationId == null ||
            state.conversationId != conversationId) {
          return;
        }
        if (canSendMessage == null ||
            canSelectOption == null ||
            isClosed == null ||
            canStartNewConversation == null) {
          unawaited(
            loadCurrentConversation(
              conversationId: conversationId,
              startIfMissing: _channel == ChatChannel.bot,
            ),
          );
          return;
        }
        if (kDebugMode) {
          debugPrint(
            '[Chat controller] Status before update: ${state.status.name}; event=${status.name}; conversation=$conversationId',
          );
        }
        state = state.copyWith(
          status: status,
          isLoading: false,
          isStartingChat: false,
          isSendingMessage: false,
          canSendMessageFlag: canSendMessage,
          canSelectOptionFlag: canSelectOption,
          isClosedFlag: isClosed,
          canStartNewConversationFlag: canStartNewConversation,
          clearErrorMessage: true,
        );
        if (kDebugMode) {
          debugPrint(
            '[Chat controller] Status after update: ${state.status.name}',
          );
        }
        break;
      case ServiceRequestStatusRealtimeEvent():
        break;
    }
  }

  Future<bool> sendText(
    String text, {
    String language = 'en',
    Uint8List? imageBytes,
    String? imageFileName,
    String? retryMessageId,
  }) async {
    ChatMessage? retryMessage;
    if (retryMessageId != null) {
      for (final message in state.messages) {
        if (message.id == retryMessageId) {
          retryMessage = message;
          break;
        }
      }
      if (retryMessage == null ||
          retryMessage.status != ChatMessageStatus.failed ||
          retryMessage.id?.startsWith('local-') != true) {
        return false;
      }
    }

    final trimmed = (retryMessage?.text ?? text).trim();
    final retryImageBytes = retryMessage == null
        ? imageBytes
        : retryMessage.imageBytes.isEmpty
            ? null
            : retryMessage.imageBytes.first;
    final retryImageFileName = retryMessage?.fileName ?? imageFileName;
    final conversationId = state.conversationId;
    if (state.isSendingMessage ||
        state.isSubmittingOption ||
        (trimmed.isEmpty && retryImageBytes == null) ||
        !state.composerEnabled ||
        conversationId == null) {
      return false;
    }

    final clientMessageId = retryMessageId == null
        ? '${DateTime.now().microsecondsSinceEpoch}-${_clientMessageSequence++}'
        : retryMessageId.substring('local-'.length);
    final localId = retryMessageId ?? 'local-$clientMessageId';
    final localMessage = retryMessage?.withStatus(ChatMessageStatus.sending) ??
        ChatMessage(
          id: localId,
          conversationId: conversationId,
          text: trimmed,
          isMine: true,
          senderType: 'customer',
          sentAt: DateTime.now(),
          fileName: retryImageFileName,
          imageBytes:
              retryImageBytes == null ? const [] : [retryImageBytes],
          status: ChatMessageStatus.sending,
        );
    state = state.copyWith(
      messages: _mergeMessages(
            state.messages,
        [localMessage],
      ),
      isSendingMessage: true,
      clearErrorMessage: true,
    );

    try {
      final latestConversation = await _repository.fetchCurrentConversation(
        conversationId: conversationId,
        language: language,
        channel: _channel,
      );
      if (latestConversation.isClosed) {
        _removeLocal(localId);
        state = state.copyWith(isSendingMessage: false);
        await loadCurrentConversation(
          conversationId: conversationId,
          language: language,
          startIfMissing: _channel != ChatChannel.staff,
        );
        return false;
      }
    } on ApiException catch (error) {
      if (error.statusCode == 404) {
        _removeLocal(localId);
        state = state.copyWith(isSendingMessage: false);
        await loadCurrentConversation(
          conversationId: conversationId,
          language: language,
          startIfMissing: _channel == ChatChannel.bot,
        );
        return false;
      }
      if (kDebugMode) {
        debugPrint('[Chat] Send preflight failed: ${error.messageKey}');
      }
    } catch (error, stackTrace) {
      if (kDebugMode) {
        debugPrint('[Chat] Send preflight failed: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
    }

    try {
      final message = await _repository.sendMessage(
        conversationId: conversationId,
        text: trimmed,
        clientMessageId: clientMessageId,
        imageBytes: retryImageBytes,
        imageFileName: retryImageFileName,
      );
      final sentMessage = ChatMessage(
        id: message.id,
        conversationId: message.conversationId ?? conversationId,
        senderType: message.role,
        text: message.text,
        isMine: _isCustomerMessage(message.role),
        sentAt: message.createdAt ?? localMessage.sentAt,
        fileName: retryImageFileName,
        imageBytes:
            retryImageBytes == null ? const [] : [retryImageBytes],
        imageUrl: message.attachmentUrl,
      );
      state = state.copyWith(
        messages: _mergeMessages(
          state.messages.where((item) => item.id != localId).toList(),
          [sentMessage],
        ),
        isSendingMessage: false,
      );
      return true;
    } on ApiException catch (error) {
      if (_isClosedConversation(error)) {
        _removeLocal(localId);
        state = state.copyWith(isSendingMessage: false);
        await loadCurrentConversation(
          conversationId: conversationId,
          language: language,
          startIfMissing: _channel != ChatChannel.staff,
        );
        return false;
      }
      _markFailed(localId);
      state = state.copyWith(
        isSendingMessage: false,
        errorMessage: storedApiMessage(error, messageKeyOnly: true),
      );
      return false;
    } catch (error, stackTrace) {
      _markFailed(localId);
      if (kDebugMode) {
        debugPrint('[Chat] Sending message failed: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
      state = state.copyWith(
        isSendingMessage: false,
        errorMessage: 'api.unknown',
      );
      return false;
    }
  }

  bool _isClosedConversation(ApiException error) {
    final response = error.responseData;
    if (response is! Map) return false;

    final directStatus = response['status'];
    if (directStatus is String && directStatus.toLowerCase() == 'closed') {
      return true;
    }

    final nestedData = response['data'];
    if (nestedData is Map) {
      final nestedStatus = nestedData['status'];
      if (nestedStatus is String && nestedStatus.toLowerCase() == 'closed') {
        return true;
      }
    }

    final message = response['message'];
    if (message is String && message.toLowerCase().contains('closed')) {
      return true;
    }

    return false;
  }

  bool _isCustomerMessage(String role) {
    final normalizedRole = role.toLowerCase();
    return normalizedRole == 'user' || normalizedRole == 'customer';
  }

  void _removeLocal(String localId) {
    state = state.copyWith(
      messages:
          state.messages.where((message) => message.id != localId).toList(),
    );
  }

  void _markFailed(String localId) {
    state = state.copyWith(
      messages: state.messages
          .map(
            (message) => message.id == localId
                ? message.withStatus(ChatMessageStatus.failed)
                : message,
          )
          .toList(),
    );
  }

  List<ChatMessage> _mergeMessages(
    List<ChatMessage> existing,
    List<ChatMessage> incoming,
  ) {
    final result = <ChatMessage>[];
    final indicesById = <String, int>{};
    final hasRealIncoming =
        incoming.any((m) => m.id != null && !m.id!.startsWith('flow-'));

    for (final message in [...existing, ...incoming]) {
      final id = message.id;
      final index = id == null ? null : indicesById[id];
      if (index != null) {
        final previous = result[index];
        if (message.flowOptions.isNotEmpty) {
          result[index] = ChatMessage(
            id: previous.id,
            conversationId: previous.conversationId,
            senderType: previous.senderType,
            text: previous.text,
            isMine: previous.isMine,
            sentAt: previous.sentAt,
            status: previous.status,
            flowOptions: message.flowOptions,
            fileName: previous.fileName,
            imageBytes: previous.imageBytes,
            imageUrl: previous.imageUrl,
          );
        } else if (id?.startsWith('local-') == true) {
          result[index] = message;
        }
        continue;
      }
      if (hasRealIncoming && id != null && id.startsWith('flow-user-')) {
        continue;
      }
      if (id != null) indicesById[id] = result.length;
      result.add(message);
    }
    result.sort(_compareChatMessages);
    return result;
  }

  @override
  void dispose() {
    _activeRequestId++;
    unawaited(leaveChat());
    unawaited(_realtimeEventsSubscription.cancel());
    unawaited(_realtimeConnectionSubscription.cancel());
    super.dispose();
  }
}

final supportChatControllerProvider = StateNotifierProvider.autoDispose
    .family<SupportChatController, SupportChatState, ChatChannel>(
        (ref, channel) {
  final userId = ref.watch(currentUserIdProvider);
  return SupportChatController(
    ref.watch(chatRepositoryProvider),
    ref.watch(chatRealtimeClientProvider),
    userId: userId,
    preferences: ref.watch(sharedPreferencesProvider),
    channel: channel,
  );
});

final supportHelpTabSelectionRevisionProvider = StateProvider<int>((ref) => 0);
