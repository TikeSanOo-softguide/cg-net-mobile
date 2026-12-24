import 'dart:async';

import '../../../data/chat/chat_realtime_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/session/session_user_id.dart';
import '../../../core/storage/local_prefs/local_prefs.dart';
import '../../../data/chat/chat_repository.dart';
import '../../../data/chat/chat_transcript_cache.dart';

enum SupportChatType { bot, staff }

enum SupportConversationFilter { all, bot, staff }

class SupportConversationItem {
  const SupportConversationItem({
    required this.type,
    required this.title,
    required this.preview,
    this.lastMessage,
    this.lastMessageAt,
    this.unreadCount = 0,
  });

  final SupportChatType type;
  final String title;
  final String preview;
  final ChatMessageModel? lastMessage;
  final DateTime? lastMessageAt;
  final int unreadCount;
}

class SupportConversationsState {
  const SupportConversationsState({
    this.filter = SupportConversationFilter.all,
    this.searchQuery = '',
    this.lastMessageTimes = const {},
    this.lastMessages = const {},
    this.unreadCounts = const {},
  });

  final SupportConversationFilter filter;
  final String searchQuery;
  final Map<SupportChatType, DateTime> lastMessageTimes;
  final Map<SupportChatType, ChatMessageModel> lastMessages;
  final Map<SupportChatType, int> unreadCounts;

  List<SupportConversationItem> filterConversations(
    Iterable<SupportConversationItem> conversations, {
    required Map<SupportChatType, String> localizedSearchText,
  }) {
    final query = searchQuery.trim().toLowerCase();
    return conversations.where((conversation) {
      final matchesFilter = filter == SupportConversationFilter.all ||
          (filter == SupportConversationFilter.bot &&
              conversation.type == SupportChatType.bot) ||
          (filter == SupportConversationFilter.staff &&
              conversation.type == SupportChatType.staff);
      final matchesSearch = query.isEmpty ||
          (localizedSearchText[conversation.type] ?? '')
              .toLowerCase()
              .contains(query);
      return matchesFilter && matchesSearch;
    }).toList();
  }

  SupportConversationsState copyWith({
    SupportConversationFilter? filter,
    String? searchQuery,
    Map<SupportChatType, DateTime>? lastMessageTimes,
    Map<SupportChatType, ChatMessageModel>? lastMessages,
    Map<SupportChatType, int>? unreadCounts,
  }) {
    return SupportConversationsState(
      filter: filter ?? this.filter,
      searchQuery: searchQuery ?? this.searchQuery,
      lastMessageTimes: lastMessageTimes ?? this.lastMessageTimes,
      lastMessages: lastMessages ?? this.lastMessages,
      unreadCounts: unreadCounts ?? this.unreadCounts,
    );
  }
}

class SupportConversationsController
    extends StateNotifier<SupportConversationsState> {
  SupportConversationsController(
    this._repository, {
    required String? userId,
    ChatRealtimeClient? realtime,
    SharedPreferences? preferences,
  })  : _userId = userId?.trim(),
        _realtime = realtime,
        _staffCache = ChatTranscriptCache(
          preferences,
          channel: ChatChannel.staff,
          ownerId: userId,
        ),
        super(const SupportConversationsState());

  final ChatRepository _repository;
  final String? _userId;
  final ChatTranscriptCache _staffCache;
  final Map<SupportChatType, Set<String>> _viewedMessageIds = {};
  final Map<SupportChatType, Set<String>> _unreadMessageIds = {};
  bool _isLoadingMessageTimes = false;
  final ChatRealtimeClient? _realtime;
  StreamSubscription<ChatRealtimeEvent>? _eventsSub;
  bool _realtimeStarted = false;
  SupportChatType? _activeType;

  void setFilter(SupportConversationFilter filter) {
    state = state.copyWith(filter: filter);
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  void markViewed(SupportChatType type) {
    _activeType = type;
    _viewedMessageIds
        .putIfAbsent(type, () => <String>{})
        .addAll(_unreadMessageIds[type] ?? const <String>{});
    state = state.copyWith(
      unreadCounts: {
        ...state.unreadCounts,
        type: 0,
      },
    );
  }

  void clearActive([SupportChatType? type]) {
    if (type == null || _activeType == type) _activeType = null;
  }

  Future<void> loadLastMessageTimes() async {
    if (_isLoadingMessageTimes || _userId == null || _userId.isEmpty) return;
    _isLoadingMessageTimes = true;

    try {
      final channels = <SupportChatType, ChatChannel>{
        SupportChatType.bot: ChatChannel.bot,
        SupportChatType.staff: ChatChannel.staff,
      };
      final channelEntries = channels.entries.toList();
      final results = await Future.wait(
        channelEntries.map(
          (entry) => _fetchConversationSummary(entry.key, entry.value),
        ),
      );
      if (!mounted) return;

      for (var index = 0; index < results.length; index++) {
        final type = channelEntries[index].key;
        final unreadMessageIds = results[index].unreadMessageIds;
        if (_activeType == type) {
          _viewedMessageIds
              .putIfAbsent(type, () => <String>{})
              .addAll(unreadMessageIds);
        }
        _viewedMessageIds[type]?.removeWhere(
          (id) => !unreadMessageIds.contains(id),
        );
        _unreadMessageIds[type] = unreadMessageIds;
      }

      state = state.copyWith(
        lastMessageTimes: {
          for (var index = 0; index < results.length; index++)
            if (results[index].lastMessageAt != null)
              channelEntries[index].key: results[index].lastMessageAt!,
        },
        lastMessages: {
          for (var index = 0; index < results.length; index++)
            if (results[index].lastMessage != null)
              channelEntries[index].key: results[index].lastMessage!,
        },
        unreadCounts: {
          for (var index = 0; index < results.length; index++)
            channelEntries[index].key: results[index].unreadCount,
        },
      );
    } finally {
      _isLoadingMessageTimes = false;
    }
  }

  Future<_ConversationSummary> _fetchConversationSummary(
    SupportChatType type,
    ChatChannel channel,
  ) async {
    final staffIntroductionTime =
        type == SupportChatType.staff ? _cachedStaffIntroductionTime() : null;
    try {
      final conversation = await _repository.fetchCurrentConversation(
        channel: channel,
      );
      DateTime? latest;
      for (final message in conversation.messages) {
        final createdAt = message.createdAt;
        if (createdAt != null &&
            (latest == null || createdAt.isAfter(latest))) {
          latest = createdAt;
        }
      }
      final lastMessage = _latestPreviewMessage(type, conversation.messages);
      final lastMessageAt =
          lastMessage?.createdAt ?? latest ?? staffIntroductionTime;
      final hasParticipantMessage = conversation.messages.any(
        (message) => !_isSystemMessage(message.role),
      );
      final unreadMessages = conversation.messages.where((message) {
        return !_isCustomerMessage(message.role) &&
            !_isSystemMessage(message.role) &&
            !message.isRead &&
            message.readAt == null;
      }).toList();
      final unreadMessageIds = {
        for (final message in unreadMessages)
          if (message.id != null) message.id!,
      };
      final viewedMessageIds = _viewedMessageIds[type] ?? const <String>{};
      final unreadCount = unreadMessages.where((message) {
        return message.id == null || !viewedMessageIds.contains(message.id);
      }).length;
      if (type == SupportChatType.staff &&
          !hasParticipantMessage &&
          staffIntroductionTime != null) {
        return _ConversationSummary(
          lastMessageAt: staffIntroductionTime,
          lastMessage: lastMessage,
          unreadCount: _activeType == type ? 0 : unreadCount,
          unreadMessageIds: unreadMessageIds,
        );
      }
      return _ConversationSummary(
        lastMessageAt: lastMessageAt,
        lastMessage: lastMessage,
        unreadCount: _activeType == type ? 0 : unreadCount,
        unreadMessageIds: unreadMessageIds,
      );
    } on ApiException catch (error) {
      if (error.statusCode != 404) {
        debugPrint(
          '[Support conversations] Could not load ${type.name} message time: ${error.messageKey}',
        );
      }
    } catch (error, stackTrace) {
      debugPrint(
        '[Support conversations] Could not load ${type.name} message time: $error',
      );
      debugPrintStack(stackTrace: stackTrace);
    }
    return _ConversationSummary(
      lastMessageAt: staffIntroductionTime,
      lastMessage: null,
      unreadCount: 0,
      unreadMessageIds: const {},
    );
  }

  ChatMessageModel? _latestPreviewMessage(
    SupportChatType type,
    List<ChatMessageModel> messages,
  ) {
    ChatMessageModel? latest;
    for (final message in messages) {
      final role = message.role.toLowerCase();
      final isPreviewable = type == SupportChatType.staff
          ? !_isSystemMessage(role)
          : role != 'notification';
      final hasAttachment = message.attachmentUrl?.trim().isNotEmpty == true;
      if (!isPreviewable ||
          (message.text.trim().isEmpty && !hasAttachment)) {
        continue;
      }

      final messageTime = message.createdAt;
      final latestTime = latest?.createdAt;
      if (latest == null ||
          (messageTime != null &&
              (latestTime == null || !messageTime.isBefore(latestTime))) ||
          (messageTime == null && latestTime == null)) {
        latest = message;
      }
    }
    return latest;
  }

  DateTime? _cachedStaffIntroductionTime() {
    final cachedMessages = _staffCache.read()?['messages'];
    if (cachedMessages is! List) return null;
    for (final rawMessage in cachedMessages) {
      if (rawMessage is! Map) continue;
      if (rawMessage['id'] != 'staff-introduction') continue;
      final sentAt = rawMessage['sentAt'];
      if (sentAt is String) return DateTime.tryParse(sentAt);
    }
    return null;
  }

  bool _isSystemMessage(String role) {
    final normalizedRole = role.toLowerCase();
    return normalizedRole == 'system' || normalizedRole == 'notification';
  }

  bool _isCustomerMessage(String role) {
    final normalizedRole = role.toLowerCase();
    return normalizedRole == 'user' || normalizedRole == 'customer';
  }

  Future<void> startRealtime() async {
  final userId = _userId;
  final realtime = _realtime;
  if (_realtimeStarted || realtime == null || userId == null || userId.isEmpty) {
    return;
  }
  _realtimeStarted = true;
  _eventsSub = realtime.events.listen(_onRealtimeEvent);
  await realtime.subscribeUser(userId);
}

void _onRealtimeEvent(ChatRealtimeEvent event) {
  if (!mounted) return;
  if (event is ChatRealtimeMessageEvent) {
    _applyIncomingMessage(event.message);
  } else if (event is ChatRealtimeConversationStartedEvent) {
    unawaited(loadLastMessageTimes());
  }
}

void _applyIncomingMessage(ChatMessageModel message) {
  final hasAttachment = message.attachmentUrl?.trim().isNotEmpty == true;
  if (_isSystemMessage(message.role) ||
      (message.text.trim().isEmpty && !hasAttachment)) {
    return;
  }

  final type = message.channel == ChatChannel.staff
      ? SupportChatType.staff
      : SupportChatType.bot;
  final incoming = !_isCustomerMessage(message.role);
  final id = message.id;

  final viewed = _viewedMessageIds[type] ?? const <String>{};
  final alreadyCounted = id != null &&
      ((_unreadMessageIds[type]?.contains(id) ?? false) || viewed.contains(id));

  if (incoming && id != null) {
    _unreadMessageIds.putIfAbsent(type, () => <String>{}).add(id);
  }

  final current = state.unreadCounts[type] ?? 0;
  state = state.copyWith(
    lastMessages: {...state.lastMessages, type: message},
    lastMessageTimes: {
      ...state.lastMessageTimes,
      if (message.createdAt != null) type: message.createdAt!,
    },
    unreadCounts: {
      ...state.unreadCounts,
      type: incoming && !alreadyCounted && _activeType != type
          ? current + 1
          : current,
    },
  );
}

@override
void dispose() {
  _eventsSub?.cancel();
  final userId = _userId;
  if (_realtimeStarted && userId != null && userId.isNotEmpty) {
    unawaited(_realtime?.unsubscribeUser(userId));
  }
  super.dispose();
}
}

class _ConversationSummary {
  const _ConversationSummary({
    required this.lastMessageAt,
    required this.lastMessage,
    required this.unreadCount,
    required this.unreadMessageIds,
  });

  final DateTime? lastMessageAt;
  final ChatMessageModel? lastMessage;
  final int unreadCount;
  final Set<String> unreadMessageIds;
}

final supportConversationsControllerProvider =
    StateNotifierProvider.autoDispose<SupportConversationsController,
        SupportConversationsState>((ref) {
  final userId = ref.watch(currentUserIdProvider);
  return SupportConversationsController(
    ref.watch(chatRepositoryProvider),
    realtime: ref.watch(chatRealtimeClientProvider),
    userId: userId,
    preferences: ref.watch(sharedPreferencesProvider),
  );
});
