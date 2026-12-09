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
    this.lastMessageAt,
  });

  final SupportChatType type;
  final String title;
  final String preview;
  final DateTime? lastMessageAt;
}

class SupportConversationsState {
  const SupportConversationsState({
    this.filter = SupportConversationFilter.all,
    this.searchQuery = '',
    this.lastMessageTimes = const {},
  });

  final SupportConversationFilter filter;
  final String searchQuery;
  final Map<SupportChatType, DateTime> lastMessageTimes;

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
  }) {
    return SupportConversationsState(
      filter: filter ?? this.filter,
      searchQuery: searchQuery ?? this.searchQuery,
      lastMessageTimes: lastMessageTimes ?? this.lastMessageTimes,
    );
  }
}

class SupportConversationsController
    extends StateNotifier<SupportConversationsState> {
  SupportConversationsController(
    this._repository, {
    required String? userId,
    SharedPreferences? preferences,
  })  : _userId = userId?.trim(),
        _staffCache = ChatTranscriptCache(
          preferences,
          channel: ChatChannel.staff,
          ownerId: userId,
        ),
        super(const SupportConversationsState());

  final ChatRepository _repository;
  final String? _userId;
  final ChatTranscriptCache _staffCache;
  bool _isLoadingMessageTimes = false;

  void setFilter(SupportConversationFilter filter) {
    state = state.copyWith(filter: filter);
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  Future<void> loadLastMessageTimes() async {
    if (_isLoadingMessageTimes || _userId == null || _userId.isEmpty) return;
    _isLoadingMessageTimes = true;

    try {
      final channels = <SupportChatType, ChatChannel>{
        SupportChatType.bot: ChatChannel.bot,
        SupportChatType.staff: ChatChannel.staff,
      };
      final results = await Future.wait(
        channels.entries.map(
          (entry) => _fetchLastMessageTime(entry.key, entry.value),
        ),
      );
      if (!mounted) return;

      state = state.copyWith(
        lastMessageTimes: {
          for (var index = 0; index < results.length; index++)
            if (results[index] != null)
              channels.keys.elementAt(index): results[index]!,
        },
      );
    } finally {
      _isLoadingMessageTimes = false;
    }
  }

  Future<DateTime?> _fetchLastMessageTime(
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
      final hasParticipantMessage = conversation.messages.any(
        (message) => !_isSystemMessage(message.role),
      );
      if (type == SupportChatType.staff &&
          !hasParticipantMessage &&
          staffIntroductionTime != null) {
        return staffIntroductionTime;
      }
      return latest ?? staffIntroductionTime;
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
    return staffIntroductionTime;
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
}

final supportConversationsControllerProvider =
    StateNotifierProvider.autoDispose<SupportConversationsController,
        SupportConversationsState>((ref) {
  final userId = ref.watch(currentUserIdProvider);
  return SupportConversationsController(
    ref.watch(chatRepositoryProvider),
    userId: userId,
    preferences: ref.watch(sharedPreferencesProvider),
  );
});
