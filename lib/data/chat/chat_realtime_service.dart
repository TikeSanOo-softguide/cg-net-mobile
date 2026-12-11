import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pusher_reverb_flutter/pusher_reverb_flutter.dart' as reverb;

import '../../core/network/api_endpoints/api_endpoints.dart';
import '../../core/network/session_clock.dart';
import '../../core/storage/secure_storage/secure_storage.dart';
import 'chat_repository.dart';

enum ChatRealtimeConnectionState {
  connecting,
  connected,
  disconnected,
  reconnecting,
  error,
}

sealed class ChatRealtimeEvent {
  const ChatRealtimeEvent();
}

class ChatRealtimeMessageEvent extends ChatRealtimeEvent {
  const ChatRealtimeMessageEvent(this.message);

  final ChatMessageModel message;
}

class ChatRealtimeConversationEvent extends ChatRealtimeEvent {
  const ChatRealtimeConversationEvent({
    required this.conversationId,
    required this.status,
    this.channel = ChatChannel.bot,
    this.canSendMessage,
    this.canSelectOption,
    this.isClosed,
    this.canStartNewConversation,
  });

  final String conversationId;
  final ChatConversationStatus status;
  final ChatChannel channel;
  final bool? canSendMessage;
  final bool? canSelectOption;
  final bool? isClosed;
  final bool? canStartNewConversation;
}

class ChatRealtimeConversationStartedEvent extends ChatRealtimeEvent {
  const ChatRealtimeConversationStartedEvent({
    required this.channel,
    this.conversationId,
  });

  final ChatChannel channel;
  final String? conversationId;
}

class ServiceRequestStatusRealtimeEvent extends ChatRealtimeEvent {
  const ServiceRequestStatusRealtimeEvent({
    required this.type,
    required this.id,
    required this.status,
    this.ticketNumber,
  });

  final String type;
  final String id;
  final String status;
  final String? ticketNumber;
}

abstract interface class ChatRealtimeClient {
  Stream<ChatRealtimeEvent> get events;
  Stream<ChatRealtimeConnectionState> get connectionStates;

  Future<void> subscribeUser(String userId);
  Future<void> unsubscribeUser(String userId);
  Future<void> subscribeConversation(String conversationId);
  Future<void> unsubscribeConversation(String conversationId);
}

class ChatRealtimeEventParser {
  const ChatRealtimeEventParser._();

  static ChatRealtimeEvent? parse({
    required String eventName,
    required Object? data,
  }) {
    final normalizedEventName = eventName.replaceFirst(RegExp(r'^\.'), '');
    if (normalizedEventName == 'conversation.started') {
      try {
        final decoded = data is String ? jsonDecode(data) : data;
        if (decoded is! Map) {
          throw const FormatException('Expected an object event payload.');
        }
        final payload = Map<String, dynamic>.from(decoded);
        final conversation = payload['conversation'];
        final conversationData =
            conversation is Map ? Map<String, dynamic>.from(conversation) : {};
        final channel = ChatChannel.parse(
          payload['channel'] ?? conversationData['channel'],
        );
        final conversationId = _stringValue(
          payload['conversation_id'] ?? conversationData['id'],
        );
        return ChatRealtimeConversationStartedEvent(
          channel: channel,
          conversationId: conversationId.isEmpty ? null : conversationId,
        );
      } catch (error, stackTrace) {
        if (kDebugMode) {
          debugPrint(
            '[Chat realtime] Could not parse $normalizedEventName: $error; payload=$data',
          );
          debugPrintStack(stackTrace: stackTrace);
        }
        return null;
      }
    }

    if (normalizedEventName == 'service_request.status_changed') {
      try {
        final decoded = data is String ? jsonDecode(data) : data;
        if (decoded is! Map) {
          throw const FormatException('Expected an object event payload.');
        }
        final payload = Map<String, dynamic>.from(decoded);
        final type = payload['type']?.toString() ?? '';
        final id = _stringValue(payload['id']);
        final status = payload['status']?.toString() ?? '';
        if (type.isEmpty || id.isEmpty || status.isEmpty) {
          return null;
        }
        final ticket = payload['ticket_number']?.toString();
        return ServiceRequestStatusRealtimeEvent(
          type: type,
          id: id,
          status: status,
          ticketNumber: ticket == null || ticket.isEmpty ? null : ticket,
        );
      } catch (error, stackTrace) {
        if (kDebugMode) {
          debugPrint(
            '[Chat realtime] Could not parse $normalizedEventName: $error; payload=$data',
          );
          debugPrintStack(stackTrace: stackTrace);
        }
        return null;
      }
    }

    if (normalizedEventName != 'chat.message.created' &&
        normalizedEventName != 'chat.conversation.status_changed') {
      return null;
    }

    try {
      final decoded = data is String ? jsonDecode(data) : data;
      if (decoded is! Map) {
        throw const FormatException('Expected an object event payload.');
      }
      final payload = Map<String, dynamic>.from(decoded);

      if (normalizedEventName == 'chat.message.created') {
        final rawMessage = payload['message'] is Map
            ? Map<String, dynamic>.from(payload['message'] as Map)
            : payload;
        if (!rawMessage.containsKey('channel') &&
            payload.containsKey('channel')) {
          rawMessage['channel'] = payload['channel'];
        }
        final message = ChatMessageModel.fromJson(rawMessage);
        if (message.id == null || message.conversationId == null) {
          throw const FormatException(
            'Message event is missing id or conversation_id.',
          );
        }
        return ChatRealtimeMessageEvent(message);
      }

      final conversationId = _stringValue(payload['conversation_id']);
      final status = _normalizeStatus(_stringValue(payload['status']));
      if (conversationId.isEmpty || status == ChatConversationStatus.unknown) {
        throw const FormatException(
          'Status event is missing conversation_id or a supported status.',
        );
      }
      return ChatRealtimeConversationEvent(
        conversationId: conversationId,
        status: status,
        channel: ChatChannel.parse(payload['channel']),
        canSendMessage: _boolValue(payload['can_send_message']),
        canSelectOption: _boolValue(payload['can_select_option']),
        isClosed: _boolValue(payload['is_closed']),
        canStartNewConversation:
            _boolValue(payload['can_start_new_conversation']),
      );
    } catch (error, stackTrace) {
      if (kDebugMode) {
        debugPrint(
          '[Chat realtime] Could not parse $normalizedEventName: $error; payload=$data',
        );
        debugPrintStack(stackTrace: stackTrace);
      }
      return null;
    }
  }

  static String _stringValue(Object? value) => value?.toString().trim() ?? '';

  static bool? _boolValue(Object? value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    return switch (_stringValue(value).toLowerCase()) {
      'true' || '1' || 'yes' => true,
      'false' || '0' || 'no' => false,
      _ => null,
    };
  }

  static ChatConversationStatus _normalizeStatus(String value) {
    switch (value.toLowerCase()) {
      case 'bot':
        return ChatConversationStatus.chatFlow;
      case 'waiting_agent':
        return ChatConversationStatus.waiting;
      case 'open':
      case 'with_agent':
        return ChatConversationStatus.open;
      case 'closed':
        return ChatConversationStatus.closed;
      default:
        return ChatConversationStatus.unknown;
    }
  }
}

class ChatRealtimeService implements ChatRealtimeClient {
  ChatRealtimeService(this._secureStorage, this._sessionClock);

  final SecureStorage _secureStorage;
  final SessionClock _sessionClock;
  final StreamController<ChatRealtimeEvent> _events =
      StreamController<ChatRealtimeEvent>.broadcast();
  reverb.ReverbClient? _client;
  final Map<String, StreamSubscription<reverb.ChannelEvent>>
      _channelSubscriptions = {};
  final Map<String, int> _channelSubscriberCounts = {};
  final Map<String, StreamSubscription<reverb.ChannelEvent>>
      _userChannelSubscriptions = {};
  final Map<String, int> _userChannelSubscriberCounts = {};
  Future<void>? _connecting;

  @override
  Stream<ChatRealtimeEvent> get events => _events.stream;

  reverb.ReverbClient get _reverb {
    return _client ??= reverb.ReverbClient.instance(
      host: ApiEndpoints.reverbHost.isNotEmpty
          ? ApiEndpoints.reverbHost
          : Uri.parse(ApiEndpoints.baseUrl).host,
      port: ApiEndpoints.reverbPort,
      appKey: ApiEndpoints.reverbAppKey,
      authEndpoint:
          '${ApiEndpoints.baseUrl.replaceFirst(RegExp(r'/+$'), '')}/broadcasting/auth',
      authorizer: (channelName, socketId) async {
        if (!_sessionClock.authenticated) {
          throw StateError(
            'Cannot authorize chat channel before session validation.',
          );
        }
        final token = await _secureStorage.readToken();
        if (token == null || token.isEmpty) {
          throw StateError('Cannot authorize chat channel without a session.');
        }
        return {'Authorization': 'Bearer $token'};
      },
      // production
      // useTLS: ApiEndpoints.reverbScheme == 'https',
      onError: (error) {
        if (kDebugMode) {
          debugPrint('[Chat realtime] Reverb client error: $error');
        }
      },
    );
  }

  @override
  Stream<ChatRealtimeConnectionState> get connectionStates {
    return _reverb.onConnectionStateChange.map((state) {
      final mappedState = _mapConnectionState(state);
      if (kDebugMode) {
        debugPrint('[Chat realtime] Connection: ${mappedState.name}');
      }
      return mappedState;
    });
  }

  @override
  Future<void> subscribeUser(String userId) async {
    try {
      final channelName = 'private-App.Models.User.$userId';
      if (_userChannelSubscriptions.containsKey(userId) &&
          _reverb.connectionState == reverb.ConnectionState.connected) {
        _userChannelSubscriberCounts.update(
          userId,
          (count) => count + 1,
          ifAbsent: () => 1,
        );
        return;
      }

      await _connect();
      if (_reverb.connectionState != reverb.ConnectionState.connected) {
        if (kDebugMode) {
          debugPrint(
            '[Chat realtime] Realtime disconnected; skipping user channel subscription $channelName',
          );
        }
        return;
      }
      if (_userChannelSubscriptions.containsKey(userId)) {
        _userChannelSubscriberCounts.update(
          userId,
          (count) => count + 1,
          ifAbsent: () => 1,
        );
        return;
      }

      final channel = _reverb.subscribeToPrivateChannel(channelName);
      _userChannelSubscriptions[userId] = channel.stream.listen(
        (event) => _handleChannelEvent(channelName, event),
        onError: (Object error, StackTrace stackTrace) {
          if (kDebugMode) {
            debugPrint('[Chat realtime] User channel stream error: $error');
          }
        },
      );
      _userChannelSubscriberCounts[userId] = 1;
      if (kDebugMode) {
        debugPrint('[Chat realtime] Subscribed: $channelName');
      }
    } catch (error) {
      if (kDebugMode) {
        debugPrint(
          '[Chat realtime] Could not subscribe to user channel for $userId: $error',
        );
      }
    }
  }

  @override
  Future<void> unsubscribeUser(String userId) async {
    try {
      final channelName = 'private-App.Models.User.$userId';
      final subscription = _userChannelSubscriptions[userId];
      if (subscription == null) return;
      final subscriberCount = _userChannelSubscriberCounts[userId] ?? 1;
      if (subscriberCount > 1) {
        _userChannelSubscriberCounts[userId] = subscriberCount - 1;
        return;
      }

      await subscription.cancel();
      _userChannelSubscriptions.remove(userId);
      _userChannelSubscriberCounts.remove(userId);
      _reverb.unsubscribeFromChannel(channelName);
      if (kDebugMode) {
        debugPrint('[Chat realtime] Unsubscribed: $channelName');
      }
    } catch (error) {
      if (kDebugMode) {
        debugPrint(
          '[Chat realtime] Could not unsubscribe user channel for $userId: $error',
        );
      }
    }
  }

  @override
  Future<void> subscribeConversation(String conversationId) async {
    try {
      final nextChannelName = 'private-chat.conversation.$conversationId';
      if (_channelSubscriptions.containsKey(conversationId) &&
          _reverb.connectionState == reverb.ConnectionState.connected) {
        _channelSubscriberCounts.update(
          conversationId,
          (count) => count + 1,
          ifAbsent: () => 1,
        );
        return;
      }

      final setupTimer = Stopwatch()..start();
      if (kDebugMode) {
        debugPrint('[Reverb] subscription setup started: $nextChannelName');
      }

      await _connect();
      if (_reverb.connectionState != reverb.ConnectionState.connected) {
        if (kDebugMode) {
          debugPrint(
            '[Chat realtime] Realtime disconnected; skipping channel subscription $nextChannelName',
          );
        }
        return;
      }
      if (_channelSubscriptions.containsKey(conversationId)) {
        _channelSubscriberCounts.update(
          conversationId,
          (count) => count + 1,
          ifAbsent: () => 1,
        );
        return;
      }

      final channel = _reverb.subscribeToPrivateChannel(nextChannelName);
      _channelSubscriptions[conversationId] = channel.stream.listen(
        (event) => _handleChannelEvent(nextChannelName, event),
        onError: (Object error, StackTrace stackTrace) {
          if (kDebugMode) {
            debugPrint('[Chat realtime] Channel stream error: $error');
          }
        },
      );
      _channelSubscriberCounts[conversationId] = 1;
      if (kDebugMode) {
        debugPrint(
          '[Reverb] subscription setup completed: ${setupTimer.elapsedMilliseconds} ms',
        );
      }
    } catch (error) {
      if (kDebugMode) {
        debugPrint(
          '[Chat realtime] Could not subscribe to conversation $conversationId: $error',
        );
      }
    }
  }

  @override
  Future<void> unsubscribeConversation(String conversationId) async {
    try {
      final channelName = 'private-chat.conversation.$conversationId';
      final subscription = _channelSubscriptions[conversationId];
      if (subscription == null) return;
      final subscriberCount = _channelSubscriberCounts[conversationId] ?? 1;
      if (subscriberCount > 1) {
        _channelSubscriberCounts[conversationId] = subscriberCount - 1;
        return;
      }

      await subscription.cancel();
      _channelSubscriptions.remove(conversationId);
      _channelSubscriberCounts.remove(conversationId);
      _reverb.unsubscribeFromChannel(channelName);
      if (kDebugMode) {
        debugPrint('[Chat realtime] Unsubscribed: $channelName');
      }
    } catch (error) {
      if (kDebugMode) {
        debugPrint(
          '[Chat realtime] Could not unsubscribe conversation $conversationId: $error',
        );
      }
    }
  }

  Future<void> _connect() async {
    if (_reverb.connectionState == reverb.ConnectionState.connected) return;
    if (_connecting != null) return _connecting!;

    final connectionTimer = Stopwatch()..start();
    if (kDebugMode) {
      debugPrint('[Reverb] connection started');
    }

    Future<void> connectAttempt() async {
      try {
        if (_reverb.connectionState == reverb.ConnectionState.disconnected ||
            _reverb.connectionState == reverb.ConnectionState.error) {
          await _reverb.connect();
        }

        if (_reverb.connectionState == reverb.ConnectionState.connected) {
          return;
        }

        await _reverb.onConnectionStateChange
            .firstWhere(
              (state) => state == reverb.ConnectionState.connected,
              orElse: () => reverb.ConnectionState.disconnected,
            )
            .timeout(const Duration(seconds: 8));
      } catch (error) {
        if (kDebugMode) {
          debugPrint(
            '[Reverb] connection failed after ${connectionTimer.elapsedMilliseconds} ms: $error',
          );
        }
      }
    }

    _connecting = connectAttempt();
    try {
      await _connecting;
      if (kDebugMode &&
          _reverb.connectionState == reverb.ConnectionState.connected) {
        debugPrint(
          '[Reverb] connected: ${connectionTimer.elapsedMilliseconds} ms',
        );
      }
    } finally {
      _connecting = null;
    }
  }

  void _handleChannelEvent(
    String channelName,
    reverb.ChannelEvent event,
  ) {
    if (event.channelName != channelName) return;
    if (kDebugMode) {
      debugPrint(
        '[Chat realtime] Event received: ${event.eventName} on ${event.channelName}',
      );
    }

    final parsedEvent = ChatRealtimeEventParser.parse(
      eventName: event.eventName,
      data: event.data,
    );
    if (parsedEvent == null) return;

    if (kDebugMode) {
      switch (parsedEvent) {
        case ChatRealtimeMessageEvent(:final message):
          debugPrint(
            '[Chat realtime] Parsed message ${message.id} for conversation ${message.conversationId}',
          );
        case ChatRealtimeConversationEvent(
            :final conversationId,
            :final status
          ):
          debugPrint(
            '[Chat realtime] Parsed conversation $conversationId status ${status.name}',
          );
        case ChatRealtimeConversationStartedEvent(
            :final conversationId,
            :final channel
          ):
          debugPrint(
            '[Chat realtime] Parsed conversation start ${conversationId ?? 'unknown'} on ${channel.name}',
          );
        case ServiceRequestStatusRealtimeEvent(:final type, :final id, :final status):
          debugPrint(
            '[Chat realtime] Parsed service request $type $id status $status',
          );
      }
    }
    _events.add(parsedEvent);
  }

  ChatRealtimeConnectionState _mapConnectionState(
    reverb.ConnectionState state,
  ) {
    return switch (state) {
      reverb.ConnectionState.connecting =>
        ChatRealtimeConnectionState.connecting,
      reverb.ConnectionState.connected => ChatRealtimeConnectionState.connected,
      reverb.ConnectionState.disconnected =>
        ChatRealtimeConnectionState.disconnected,
      reverb.ConnectionState.reconnecting =>
        ChatRealtimeConnectionState.reconnecting,
      reverb.ConnectionState.error => ChatRealtimeConnectionState.error,
    };
  }

  Future<void> dispose() async {
    for (final userId in _userChannelSubscriptions.keys.toList()) {
      _userChannelSubscriberCounts[userId] = 1;
      await unsubscribeUser(userId);
    }
    for (final conversationId in _channelSubscriptions.keys.toList()) {
      _channelSubscriberCounts[conversationId] = 1;
      await unsubscribeConversation(conversationId);
    }
    _reverb.disconnect();
    await _events.close();
  }
}

final chatRealtimeClientProvider = Provider<ChatRealtimeClient>((ref) {
  final service = ChatRealtimeService(
    ref.watch(secureStorageProvider),
    ref.read(sessionClockProvider),
  );
  ref.onDispose(() {
    unawaited(service.dispose());
  });
  return service;
});
