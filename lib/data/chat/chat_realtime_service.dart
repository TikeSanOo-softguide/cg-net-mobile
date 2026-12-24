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

class ChatMessageReceipt {
  const ChatMessageReceipt({
    required this.id,
    required this.isRead,
    required this.readAt,
  });

  final String id;
  final bool isRead;
  final DateTime? readAt;
}

class ChatRealtimeReceiptsUpdatedEvent extends ChatRealtimeEvent {
  const ChatRealtimeReceiptsUpdatedEvent({
    required this.conversationId,
    required this.messages,
  });

  final String conversationId;
  final List<ChatMessageReceipt> messages;
}

class ChatRealtimeTypingEvent extends ChatRealtimeEvent {
  const ChatRealtimeTypingEvent({required this.conversationId});

  final String conversationId;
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
  Future<bool> broadcastTyping(String conversationId);
}

class ChatRealtimeEventParser {
  const ChatRealtimeEventParser._();

  static ChatRealtimeEvent? parse({
    required String eventName,
    required Object? data,
  }) {
    final normalizedEventName = eventName.replaceFirst(RegExp(r'^\.'), '');
    if (normalizedEventName == 'client-typing') {
      try {
        final decoded = data is String ? jsonDecode(data) : data;
        if (decoded is! Map) {
          throw const FormatException('Expected an object event payload.');
        }
        final payload = Map<String, dynamic>.from(decoded);
        final conversationId = _stringValue(payload['conversation_id']);
        if (conversationId.isEmpty) return null;
        return ChatRealtimeTypingEvent(conversationId: conversationId);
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

    if (normalizedEventName == 'service_request.status_changed' ||
        normalizedEventName == 'installation_application.status_changed') {
      try {
        final decoded = data is String ? jsonDecode(data) : data;
        if (decoded is! Map) {
          throw const FormatException('Expected an object event payload.');
        }
        final payload = Map<String, dynamic>.from(decoded);
        final type = normalizedEventName == 'installation_application.status_changed'
            ? 'installation_application'
            : (payload['type']?.toString() ?? '');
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

    if (normalizedEventName == 'chat.message.receipts.updated') {
      try {
        final decoded = data is String ? jsonDecode(data) : data;
        if (decoded is! Map) {
          throw const FormatException('Expected an object event payload.');
        }
        final payload = Map<String, dynamic>.from(decoded);
        final conversationId = _stringValue(payload['conversation_id']);
        final rawMessages = payload['messages'];
        if (conversationId.isEmpty || rawMessages is! List) {
          throw const FormatException(
            'Receipt event is missing conversation_id or messages.',
          );
        }
        final messages = <ChatMessageReceipt>[];
        for (final rawMessage in rawMessages) {
          if (rawMessage is! Map) continue;
          final message = Map<String, dynamic>.from(rawMessage);
          final id = _stringValue(message['id']);
          if (id.isEmpty) continue;
          messages.add(
            ChatMessageReceipt(
              id: id,
              isRead: _boolValue(message['is_read']) ?? false,
              readAt: message['read_at'] == null
                  ? null
                  : DateTime.tryParse(_stringValue(message['read_at'])),
            ),
          );
        }
        return ChatRealtimeReceiptsUpdatedEvent(
          conversationId: conversationId,
          messages: messages,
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
  StreamSubscription<reverb.ConnectionState>? _connectionWatch;
  final Map<String, StreamSubscription<reverb.ChannelEvent>>
      _channelSubscriptions = {};
  final Map<String, int> _channelSubscriberCounts = {};
  final Map<String, StreamSubscription<reverb.ChannelEvent>>
      _userChannelSubscriptions = {};
  final Map<String, int> _userChannelSubscriberCounts = {};
  Future<void>? _connecting;
  Future<void>? _rebindingUsers;
  Future<void>? _rebindingConversations;
  bool _userChannelsDirty = false;
  bool _conversationChannelsDirty = false;

  @override
  Stream<ChatRealtimeEvent> get events => _events.stream;

  reverb.ReverbClient get _reverb {
    if (_client != null) return _client!;
    _client = reverb.ReverbClient.instance(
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
      useTLS: ApiEndpoints.reverbUsesTls,
      onError: (error) {
        if (kDebugMode) {
          debugPrint('[Chat realtime] Reverb client error: $error');
        }
      },
    );
    _connectionWatch ??= _client!.onConnectionStateChange.listen((state) {
      if (state == reverb.ConnectionState.disconnected ||
          state == reverb.ConnectionState.error ||
          state == reverb.ConnectionState.reconnecting) {
        _userChannelsDirty = true;
        _conversationChannelsDirty = true;
        return;
      }
      if (state == reverb.ConnectionState.connected) {
        if (_userChannelsDirty) {
          unawaited(_rebindAllUserChannels());
        }
        if (_conversationChannelsDirty) {
          unawaited(_rebindAllConversationChannels());
        }
      }
    });
    return _client!;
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
    if (!_sessionClock.authenticated) return;

    _userChannelSubscriberCounts.update(
      userId,
      (count) => count + 1,
      ifAbsent: () => 1,
    );

    try {
      await _bindUserChannel(userId);
    } catch (error) {
      if (kDebugMode) {
        debugPrint(
          '[Chat realtime] Could not subscribe to user channel for $userId: $error',
        );
      }
    }
  }

  Future<void> _rebindAllUserChannels() async {
    final pending = _rebindingUsers;
    if (pending != null) {
      await pending;
      return;
    }

    final run = () async {
      final userIds = _userChannelSubscriberCounts.keys.toList(growable: false);
      for (final userId in userIds) {
        if (!_sessionClock.authenticated) break;
        if ((_userChannelSubscriberCounts[userId] ?? 0) <= 0) continue;
        await _tearDownUserChannel(userId);
        await _bindUserChannel(userId);
      }
      if (_reverb.connectionState == reverb.ConnectionState.connected) {
        _userChannelsDirty = false;
      }
    }();

    _rebindingUsers = run;
    try {
      await run;
    } finally {
      if (identical(_rebindingUsers, run)) {
        _rebindingUsers = null;
      }
    }
  }

  Future<void> _tearDownUserChannel(String userId) async {
    final channelName = 'private-App.Models.User.$userId';
    final subscription = _userChannelSubscriptions.remove(userId);
    await subscription?.cancel();
    try {
      _reverb.unsubscribeFromChannel(channelName);
    } catch (_) {}
  }

  Future<void> _bindUserChannel(String userId) async {
    final channelName = 'private-App.Models.User.$userId';
    final connected =
        _reverb.connectionState == reverb.ConnectionState.connected;
    if (_userChannelSubscriptions.containsKey(userId) &&
        connected &&
        !_userChannelsDirty) {
      return;
    }

    if (_userChannelSubscriptions.containsKey(userId)) {
      await _tearDownUserChannel(userId);
    }

    await _connect();
    if (_reverb.connectionState != reverb.ConnectionState.connected) {
      _userChannelsDirty = true;
      if (kDebugMode) {
        debugPrint(
          '[Chat realtime] Realtime disconnected; deferring user channel $channelName',
        );
      }
      return;
    }
    if ((_userChannelSubscriberCounts[userId] ?? 0) <= 0) return;
    if (_userChannelSubscriptions.containsKey(userId) && !_userChannelsDirty) {
      return;
    }
    if (_userChannelSubscriptions.containsKey(userId)) {
      await _tearDownUserChannel(userId);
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
    if (kDebugMode) {
      debugPrint('[Chat realtime] Subscribed: $channelName');
    }
  }

  @override
  Future<void> unsubscribeUser(String userId) async {
    try {
      final subscriberCount = _userChannelSubscriberCounts[userId] ?? 0;
      if (subscriberCount > 1) {
        _userChannelSubscriberCounts[userId] = subscriberCount - 1;
        return;
      }

      _userChannelSubscriberCounts.remove(userId);
      await _tearDownUserChannel(userId);
      if (kDebugMode) {
        debugPrint(
          '[Chat realtime] Unsubscribed: private-App.Models.User.$userId',
        );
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
    if (!_sessionClock.authenticated) return;

    _channelSubscriberCounts.update(
      conversationId,
      (count) => count + 1,
      ifAbsent: () => 1,
    );

    try {
      await _bindConversationChannel(conversationId);
    } catch (error) {
      if (kDebugMode) {
        debugPrint(
          '[Chat realtime] Could not subscribe to conversation $conversationId: $error',
        );
      }
    }
  }

  Future<void> _rebindAllConversationChannels() async {
    final pending = _rebindingConversations;
    if (pending != null) {
      await pending;
      return;
    }

    final run = () async {
      final conversationIds =
          _channelSubscriberCounts.keys.toList(growable: false);
      for (final conversationId in conversationIds) {
        if (!_sessionClock.authenticated) break;
        if ((_channelSubscriberCounts[conversationId] ?? 0) <= 0) continue;
        await _tearDownConversationChannel(conversationId);
        await _bindConversationChannel(conversationId);
      }
      if (_reverb.connectionState == reverb.ConnectionState.connected) {
        _conversationChannelsDirty = false;
      }
    }();

    _rebindingConversations = run;
    try {
      await run;
    } finally {
      if (identical(_rebindingConversations, run)) {
        _rebindingConversations = null;
      }
    }
  }

  Future<void> _tearDownConversationChannel(String conversationId) async {
    final channelName = 'private-chat.conversation.$conversationId';
    final subscription = _channelSubscriptions.remove(conversationId);
    await subscription?.cancel();
    try {
      _reverb.unsubscribeFromChannel(channelName);
    } catch (_) {}
  }

  Future<void> _bindConversationChannel(String conversationId) async {
    final channelName = 'private-chat.conversation.$conversationId';
    final connected =
        _reverb.connectionState == reverb.ConnectionState.connected;
    if (_channelSubscriptions.containsKey(conversationId) &&
        connected &&
        !_conversationChannelsDirty) {
      return;
    }

    if (_channelSubscriptions.containsKey(conversationId)) {
      await _tearDownConversationChannel(conversationId);
    }

    final setupTimer = Stopwatch()..start();
    if (kDebugMode) {
      debugPrint('[Reverb] subscription setup started: $channelName');
    }

    await _connect();
    if (_reverb.connectionState != reverb.ConnectionState.connected) {
      _conversationChannelsDirty = true;
      if (kDebugMode) {
        debugPrint(
          '[Chat realtime] Realtime disconnected; deferring channel $channelName',
        );
      }
      return;
    }
    if ((_channelSubscriberCounts[conversationId] ?? 0) <= 0) return;
    if (_channelSubscriptions.containsKey(conversationId) &&
        !_conversationChannelsDirty) {
      return;
    }
    if (_channelSubscriptions.containsKey(conversationId)) {
      await _tearDownConversationChannel(conversationId);
    }

    final channel = _reverb.subscribeToPrivateChannel(channelName);
    _channelSubscriptions[conversationId] = channel.stream.listen(
      (event) => _handleChannelEvent(channelName, event),
      onError: (Object error, StackTrace stackTrace) {
        if (kDebugMode) {
          debugPrint('[Chat realtime] Channel stream error: $error');
        }
      },
    );
    if (kDebugMode) {
      debugPrint(
        '[Reverb] subscription setup completed: ${setupTimer.elapsedMilliseconds} ms',
      );
    }
  }

  @override
  Future<void> unsubscribeConversation(String conversationId) async {
    try {
      final subscriberCount = _channelSubscriberCounts[conversationId] ?? 0;
      if (subscriberCount > 1) {
        _channelSubscriberCounts[conversationId] = subscriberCount - 1;
        return;
      }

      _channelSubscriberCounts.remove(conversationId);
      await _tearDownConversationChannel(conversationId);
      if (kDebugMode) {
        debugPrint(
          '[Chat realtime] Unsubscribed: private-chat.conversation.$conversationId',
        );
      }
    } catch (error) {
      if (kDebugMode) {
        debugPrint(
          '[Chat realtime] Could not unsubscribe conversation $conversationId: $error',
        );
      }
    }
  }

  @override
  Future<bool> broadcastTyping(String conversationId) async {
    final channelName = 'private-chat.conversation.$conversationId';
    if (_reverb.connectionState != reverb.ConnectionState.connected) {
      await _connect();
    }
    if (_reverb.connectionState != reverb.ConnectionState.connected) {
      return false;
    }

    if (!_channelSubscriptions.containsKey(conversationId)) {
      await subscribeConversation(conversationId);
    }
    if (!_channelSubscriptions.containsKey(conversationId) ||
        _reverb.connectionState != reverb.ConnectionState.connected) {
      return false;
    }

    final channel = _reverb.getChannel(channelName);
    if (channel is! reverb.PrivateChannel) {
      return false;
    }

    try {
      if (channel.state != reverb.ChannelState.subscribed &&
          !await _waitForChannelSubscription(channel)) {
        if (kDebugMode) {
          debugPrint(
            '[Chat realtime] Typing whisper skipped because $channelName did not subscribe.',
          );
        }
        return false;
      }
      if (!_channelSubscriptions.containsKey(conversationId) ||
          _reverb.connectionState != reverb.ConnectionState.connected) {
        return false;
      }

      channel.whisper('typing', {
        'conversation_id': conversationId,
        'sender_type': 'customer',
      });
      debugPrint('[typing] sent on $channelName state=${channel.state}');
      return true;
    } catch (error, stackTrace) {
      if (kDebugMode) {
        debugPrint(
          '[Chat realtime] Could not broadcast typing for $conversationId: $error',
        );
        debugPrintStack(stackTrace: stackTrace);
      }
      return false;
    }
  }

  Future<bool> _waitForChannelSubscription(
    reverb.PrivateChannel channel,
  ) async {
    if (channel.state == reverb.ChannelState.subscribed) return true;
    if (channel.state != reverb.ChannelState.subscribing) return false;

    final completer = Completer<bool>();
    void onStateChanged(reverb.ChannelState state) {
      if (completer.isCompleted) return;
      if (state == reverb.ChannelState.subscribed) {
        completer.complete(true);
      } else if (state == reverb.ChannelState.unsubscribed ||
          state == reverb.ChannelState.unsubscribing) {
        completer.complete(false);
      }
    }

    channel.addStateListener(onStateChanged);
    try {
      if (channel.state == reverb.ChannelState.subscribed) return true;
      return await completer.future.timeout(
        const Duration(seconds: 3),
        onTimeout: () => false,
      );
    } finally {
      channel.removeStateListener(onStateChanged);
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
        case ChatRealtimeReceiptsUpdatedEvent(
            :final conversationId,
            :final messages
          ):
          debugPrint(
            '[Chat realtime] Parsed ${messages.length} receipts for conversation $conversationId',
          );
        case ChatRealtimeTypingEvent(:final conversationId):
          debugPrint(
            '[Chat realtime] Parsed typing event for conversation $conversationId',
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
        case ServiceRequestStatusRealtimeEvent(
            :final type,
            :final id,
            :final status
          ):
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
    await _connectionWatch?.cancel();
    _connectionWatch = null;
    for (final userId in _userChannelSubscriberCounts.keys.toList()) {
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
