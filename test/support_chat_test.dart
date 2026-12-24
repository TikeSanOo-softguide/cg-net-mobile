import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cg_net_mobile/core/network/api_exception.dart';
import 'package:cg_net_mobile/core/theme/app_colors/app_colors.dart';
import 'package:cg_net_mobile/data/chat/chat_repository.dart';
import 'package:cg_net_mobile/data/chat/chat_realtime_service.dart';
import 'package:cg_net_mobile/data/chat/chat_transcript_cache.dart';
import 'package:cg_net_mobile/models/user_model/user_model.dart';
import 'package:cg_net_mobile/pages/profile/profile/profile_controller.dart';
import 'package:cg_net_mobile/pages/support/support_chat/support_chat_controller.dart';
import 'package:cg_net_mobile/pages/support/support_chat/support_chat_page.dart';
import 'package:cg_net_mobile/core/storage/local_prefs/local_prefs.dart';
import 'package:cg_net_mobile/core/session/session_user_id.dart';
import 'package:cg_net_mobile/core/storage/secure_storage/secure_storage.dart';
import 'package:cg_net_mobile/data/profile/profile_repository.dart';
import 'package:cg_net_mobile/pages/support/support_chat/support_conversations_controller.dart';
import 'package:dio/dio.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/pump_localized.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });

  group('ChatTranscriptCache', () {
    test('stores bot and staff transcripts separately', () async {
      SharedPreferences.setMockInitialValues({
        LocalPrefs.sessionUserIdKey: 'user-1',
      });
      final preferences = await SharedPreferences.getInstance();
      final botCache = ChatTranscriptCache(preferences, ownerId: 'user-1');
      final staffCache = ChatTranscriptCache(
        preferences,
        channel: ChatChannel.staff,
        ownerId: 'user-1',
      );

      await botCache.save({'conversationId': 'bot-1'});
      await staffCache.save({'conversationId': 'staff-1'});

      expect(botCache.read(), {'conversationId': 'bot-1'});
      expect(staffCache.read(), {'conversationId': 'staff-1'});
    });

    test('does not read unscoped legacy chat cache data', () async {
      SharedPreferences.setMockInitialValues({
        LocalPrefs.chatCacheKey: '{"conversationId":"legacy-bot"}',
      });
      final preferences = await SharedPreferences.getInstance();

      expect(
        ChatTranscriptCache(preferences, ownerId: null).read(),
        isNull,
      );
      expect(
        ChatTranscriptCache(
          preferences,
          channel: ChatChannel.staff,
          ownerId: null,
        ).read(),
        isNull,
      );
    });

    test('does not read or write when there is no owner ID', () async {
      SharedPreferences.setMockInitialValues({});
      final preferences = await SharedPreferences.getInstance();
      final cache = ChatTranscriptCache(preferences, ownerId: null);

      expect(cache.read(), isNull);
      await cache.save({'conversationId': 'unowned-chat'});

      expect(
        preferences.getKeys().where(
              (key) => key.startsWith(LocalPrefs.botChatCacheKey),
            ),
        isEmpty,
      );
    });

    test('keeps transcripts isolated by signed-in user', () async {
      SharedPreferences.setMockInitialValues({
        LocalPrefs.sessionUserIdKey: 'user-1',
      });
      final preferences = await SharedPreferences.getInstance();
      final cache = ChatTranscriptCache(preferences, ownerId: 'user-1');
      final otherCache = ChatTranscriptCache(preferences, ownerId: 'user-2');

      await cache.save({'conversationId': 'user-1-chat'});
      await preferences.setString(LocalPrefs.sessionUserIdKey, 'user-2');
      await cache.save({'conversationId': 'late-user-1-chat'});
      expect(cache.read(), {'conversationId': 'late-user-1-chat'});
      expect(otherCache.read(), isNull);

      await otherCache.save({'conversationId': 'user-2-chat'});
      expect(otherCache.read(), {'conversationId': 'user-2-chat'});
      expect(cache.read(), {'conversationId': 'late-user-1-chat'});
    });
  });

  group('ChatRepository', () {
    test('sends the Laravel message request and parses its persisted reply',
        () async {
      late RequestOptions request;
      final dio = _dio((options) {
        request = options;
        return _jsonResponse(
          201,
          '''
          {"success":true,"data":{"conversation_id":12,"message":{"id":43,"conversation_id":12,"client_message_id":"client-1","sender_type":"customer","message":"Hello","is_read":true,"read_at":"2026-10-07T01:02:00.000Z","reply_to_message_id":42,"reply_to_message":{"id":42,"sender_type":"agent","message":"Previous question","created_at":"2026-10-06T23:45:00.000Z"},"created_at":"2026-10-07T01:00:00.000Z"}}}
          ''',
        );
      });

      final message = await ChatRepository(dio).sendMessage(
        conversationId: '12',
        text: ' Hello ',
        clientMessageId: 'client-1',
        replyToMessageId: '42',
      );

      expect(request.method, 'POST');
      expect(request.path, '/chat/messages');
      expect(request.data, {
        'conversation_id': 12,
        'message': 'Hello',
        'client_message_id': 'client-1',
        'reply_to_message_id': 42,
      });
      expect(message.id, '43');
      expect(message.text, 'Hello');
      expect(message.role, 'customer');
      expect(message.conversationId, '12');
      expect(message.createdAt, DateTime.parse('2026-10-07T01:00:00.000Z'));
      expect(message.isRead, isTrue);
      expect(message.readAt, DateTime.parse('2026-10-07T01:02:00.000Z'));
      expect(message.replyToMessageId, '42');
      expect(message.replyToText, 'Previous question');
      expect(message.replyToSenderType, 'agent');
      expect(
        message.replyToCreatedAt,
        DateTime.parse('2026-10-06T23:45:00.000Z'),
      );
    });

    test('marks chat messages read through the last visible message', () async {
      late RequestOptions request;
      final dio = _dio((options) {
        request = options;
        return _jsonResponse(200, '{"success":true,"marked_read":2}');
      });

      await ChatRepository(dio).markMessagesRead(
        conversationId: '12',
        lastReadMessageId: '43',
      );

      expect(request.method, 'POST');
      expect(request.path, '/chat/conversations/12/read');
      expect(request.data, {'last_read_message_id': 43});
    });

    test('sends image-only messages as multipart form data', () async {
      late RequestOptions request;
      final imageBytes = Uint8List.fromList([1, 2, 3]);
      final dio = _dio((options) {
        request = options;
        return _jsonResponse(
          201,
          '''
          {"success":true,"data":{"conversation_id":12,"message":{"id":44,"conversation_id":12,"client_message_id":"client-image-1","sender_type":"customer","message":"","attachment_path":"support-chat/photo.png","created_at":"2026-10-07T01:00:00.000Z"}}}
          ''',
        );
      });

      final message = await ChatRepository(dio).sendMessage(
        conversationId: '12',
        text: '',
        clientMessageId: 'client-image-1',
        imageBytes: imageBytes,
        imageFileName: 'photo.png',
        replyToMessageId: '42',
      );

      final formData = request.data as FormData;
      expect(request.method, 'POST');
      expect(request.path, '/chat/messages');
      expect(Map.fromEntries(formData.fields), {
        'conversation_id': '12',
        'client_message_id': 'client-image-1',
        'reply_to_message_id': '42',
      });
      expect(formData.files.single.key, 'image');
      expect(formData.files.single.value.filename, 'photo.png');
      expect(formData.files.single.value.length, imageBytes.length);
      expect(
        Uri.parse(message.attachmentUrl!).path,
        '/storage/support-chat/photo.png',
      );
    });

    test('loads persisted history from current in server order and shape',
        () async {
      late RequestOptions request;
      final dio = _dio((options) {
        request = options;
        return _jsonResponse(
          200,
          '''
          {"success":true,"data":{"conversation_id":12,"channel":"staff","status":"with_agent","can_send_message":true,"can_select_option":false,"is_closed":false,"can_start_new_conversation":false,"agent":{"id":4,"name":"Support"},"messages":[
            {"id":2,"sender_type":"agent","message":"Reply","created_at":"2026-10-07T01:00:00.000Z"},
              {"id":1,"sender_type":"customer","message":"Question","flow_options":[{"id":4,"label":"Personal"},{"id":5,"label":"Business"}],"created_at":"2026-10-07T01:00:00.000Z"},
            {"id":1,"sender_type":"customer","message":"Question","created_at":"2026-10-07T01:00:00.000Z"}
          ]}}
          ''',
        );
      });

      final conversation = await ChatRepository(dio).fetchCurrentConversation(
        channel: ChatChannel.staff,
      );
      final state = SupportChatState.fromConversation(conversation);

      expect(request.method, 'GET');
      expect(request.path, '/chat/current');
      expect(request.queryParameters['channel'], 'staff');
      expect(conversation.channel, ChatChannel.staff);
      expect(conversation.canSendMessage, isTrue);
      expect(conversation.canSelectOption, isFalse);
      expect(conversation.isClosedFlag, isFalse);
      expect(conversation.canStartNewConversation, isFalse);
      expect(conversation.agent?['name'], 'Support');
      expect(state.canSendMessage, isTrue);
      expect(state.canSelectOption, isFalse);
      expect(state.isClosed, isFalse);
      expect(state.canStartNewConversation, isFalse);
      expect(conversation.status, ChatConversationStatus.open);
      expect(state.messages.map((message) => message.id), ['1', '2']);
      expect(
          state.messages.map((message) => message.text), ['Question', 'Reply']);
      expect(state.messages.map((message) => message.isMine), [true, false]);
      expect(
        state.messages.first.flowOptions.map((option) => option.label),
        ['Personal', 'Business'],
      );
      expect(state.messages.first.sentAt,
          DateTime.parse('2026-10-07T01:00:00.000Z'));
    });

    test('parses historical step metadata and options from flow messages',
        () async {
      final dio = _dio((_) => _jsonResponse(
            200,
            '''
            {"success":true,"data":{"conversation_id":12,"status":"chat_flow","step":{"message":"Please select your issue.","options":[{"id":"30","label":"Connection"},{"id":"31","label":"Speed"}]},"messages":[
              {"id":11,"conversation_id":12,"sender_type":"system","message":"How can we help you?","step":{"id":10,"name":"Category","message":"How can we help you?","options":[{"id":"1","label":"Personal"},{"id":"2","label":"Business"}]},"created_at":"2026-10-07T00:00:00.000Z"},
              {"id":12,"conversation_id":12,"sender_type":"customer","message":"Personal","selected_option":{"id":"1","label":"Personal"},"step":{"id":10,"name":"Category","message":"How can we help you?","options":[{"id":"1","label":"Personal"},{"id":"2","label":"Business"}]},"created_at":"2026-10-07T00:00:01.000Z"},
              {"id":13,"conversation_id":12,"sender_type":"system","message":"Please select your issue.","selected_option":{"id":"1","label":"Personal"},"step":{"id":20,"name":"Issue","message":"Please select your issue.","options":[{"id":"30","label":"Connection"},{"id":"31","label":"Speed"}]},"created_at":"2026-10-07T00:00:02.000Z"},
              {"id":14,"conversation_id":12,"sender_type":"customer","message":"Connection","selected_option":{"id":"30","label":"Connection"},"step":{"id":20,"name":"Issue","message":"Please select your issue.","options":[{"id":"30","label":"Connection"},{"id":"31","label":"Speed"}]},"created_at":"2026-10-07T00:00:03.000Z"},
              {"id":15,"conversation_id":12,"sender_type":"system","message":"We will check your connection.","selected_option":{"id":"30","label":"Connection"},"step":{"id":20,"name":"Issue","message":"Please select your issue.","options":[{"id":"30","label":"Connection"},{"id":"31","label":"Speed"}]},"created_at":"2026-10-07T00:00:04.000Z"}
            ]}}
            ''',
          ));

      final conversation = await ChatRepository(dio).fetchCurrentConversation();
      final state = SupportChatState.fromConversation(conversation);

      expect(state.messages.length, 5);
      expect(state.messages[2].flowOptions.map((option) => option.label),
          ['Connection', 'Speed']);
      expect(state.messages[2].selectedOption?.label, 'Personal');
      expect(state.messages.last.flowOptions, isEmpty);
    });

    test('parses options as List of Strings or List of Maps safely', () async {
      final stringDio = _dio((_) => _jsonResponse(
            200,
            '{"success":true,"data":{"id":"50","status":"chat_flow","message":"Welcome","options":["Personal","Business","Back to main"]}}',
          ));
      final mapDio = _dio((_) => _jsonResponse(
            200,
            '{"success":true,"data":{"id":"50","status":"chat_flow","message":"Welcome","options":[{"id":"1","label":"Personal"},{"id":"2","label":"Business"}]}}',
          ));

      final stringConv =
          await ChatRepository(stringDio).fetchCurrentConversation();
      final mapConv = await ChatRepository(mapDio).fetchCurrentConversation();

      expect(stringConv.options.map((o) => o.label),
          ['Personal', 'Business', 'Back to main']);
      expect(stringConv.options.map((o) => o.id),
          ['Personal', 'Business', 'Back to main']);

      expect(mapConv.options.map((o) => o.label), ['Personal', 'Business']);
      expect(mapConv.options.map((o) => o.id), ['1', '2']);
    });

    test('selects localized option labels for the active Flutter locale', () {
      final option = ChatFlowOption.fromJson({
        'id': '1',
        'label': {'en': 'Personal', 'my': 'ကိုယ်ရေး', 'zh': '个人'},
      });

      expect(option.label, 'Personal');
      expect(option.labelForLocale('en'), 'Personal');
      expect(option.labelForLocale('my'), 'ကိုယ်ရေး');
      expect(option.labelForLocale('zh'), '个人');
    });

    test('selects option labels from locale-suffixed backend fields', () {
      final option = ChatFlowOption.fromJson({
        'id': '1',
        'label': 'Personal',
        'label_my': 'ကိုယ်ရေး',
        'labels': {'zh': '个人'},
      });

      expect(option.labelForLocale('my'), 'ကိုယ်ရေး');
      expect(option.labelForLocale('zh'), '个人');
    });

    test('leaves an empty option label for the localized UI fallback', () {
      const option = ChatFlowOption(id: 'empty', label: '');

      expect(option.labelForLocale('my'), isEmpty);
    });

    // test('maps 404 responses to a not-found API failure', () async {
    //   final error = ApiException.fromDio(
    //     DioException(
    //       requestOptions: RequestOptions(path: '/chat/current'),
    //       response: Response(
    //         requestOptions: RequestOptions(path: '/chat/current'),
    //         statusCode: 404,
    //         data: {'message': 'Not found'},
    //       ),
    //       type: DioExceptionType.badResponse,
    //     ),
    //   );

    //   expect(error.failure, ApiFailure.notFound);
    //   expect(error.messageKey, 'api.not_found');
    // });

    test('refreshes a specified conversation through current', () async {
      late RequestOptions request;
      final dio = _dio((options) {
        request = options;
        return _jsonResponse(
          200,
          '{"success":true,"data":{"conversation_id":12,"status":"closed","messages":[]}}',
        );
      });

      final conversation = await ChatRepository(dio)
          .fetchCurrentConversation(conversationId: '12');

      expect(request.method, 'GET');
      expect(request.path, '/chat/current');
      expect(request.queryParameters, {
        'conversation_id': 12,
        'language': 'en',
        'channel': 'bot',
        'limit': 30,
      });
      expect(conversation.status, ChatConversationStatus.closed);
    });

    test('defaults current requests to the bot channel', () async {
      late RequestOptions request;
      final dio = _dio((options) {
        request = options;
        return _jsonResponse(
          200,
          '{"success":true,"data":{"conversation_id":12,"status":"bot","messages":[]}}',
        );
      });

      final conversation = await ChatRepository(dio).fetchCurrentConversation();

      expect(request.queryParameters['channel'], 'bot');
      expect(conversation.channel, ChatChannel.bot);
    });

    test('navigates an existing conversation to the main menu', () async {
      late RequestOptions request;
      final dio = _dio((options) {
        request = options;
        return _jsonResponse(
          200,
          '''
          {"success":true,"data":{"conversation_id":12,"status":"bot",
            "step":{"id":3,"message":"Choose an option.","options":[{"id":4,"label":"Internet"}]},
            "messages":[{"id":7,"conversation_id":12,"sender_type":"system",
              "message":"Previous step","created_at":"2026-10-07T01:00:00.000Z"}]}}
          ''',
        );
      });

      final conversation = await ChatRepository(dio).navigateToMainMenu(
        conversationId: '12',
        language: 'zh',
      );

      expect(request.method, 'POST');
      expect(request.path, '/chat/navigate');
      expect(request.data, {
        'conversation_id': 12,
        'action': 'main_menu',
        'language': 'zh',
      });
      expect(conversation.status, ChatConversationStatus.chatFlow);
      expect(conversation.message, 'Choose an option.');
      expect(conversation.options.single.label, 'Internet');
      expect(conversation.messages.single.text, 'Previous step');
    });

    test('selects a step option using the scoped integer Laravel payload',
        () async {
      late RequestOptions request;
      final dio = _dio((options) {
        request = options;
        return _jsonResponse(
          200,
          '{"success":true,"data":{"conversation_id":12,"status":"bot","step":{"message":"Next step","options":[{"id":8,"label":"Billing"}]},"messages":[]}}',
        );
      });

      final result = await ChatRepository(dio).selectOption(
        conversationId: '12',
        optionId: '8',
      );

      expect(request.method, 'POST');
      expect(request.path, '/chat/select-option');
      expect(request.data, {
        'conversation_id': 12,
        'option_id': 8,
        'language': 'en',
      });
      expect(result.conversation.id, '12');
      expect(result.conversation.message, 'Next step');
      expect(result.conversation.options.single.label, 'Billing');
      expect(result.action, isNull);
      expect(result.url, isNull);
    });

    test('passes the selected language and preserves a backend URL action',
        () async {
      late RequestOptions request;
      final dio = _dio((options) {
        request = options;
        return _jsonResponse(
          200,
          '''
          {"success":true,"data":{
            "conversation_id":12,
            "status":"bot",
            "action":"go_to_url",
            "url":"https://example.test/details?source=chat",
            "step":{"message":"Choose an option.","options":[]},
            "messages":[
              {"id":89,"conversation_id":12,"sender_type":"customer","message":"View details","created_at":"2026-10-07T01:00:00.000Z"},
              {"id":90,"conversation_id":12,"sender_type":"system","message":"Opening details.","created_at":"2026-10-07T01:00:01.000Z"}
            ]
          }}
          ''',
        );
      });

      final result = await ChatRepository(dio).selectOption(
        conversationId: '12',
        optionId: '8',
        language: 'my',
      );

      expect(request.data, {
        'conversation_id': 12,
        'option_id': 8,
        'language': 'my',
      });
      expect(result.action, ChatFlowOptionAction.goToUrl);
      expect(result.url, 'https://example.test/details?source=chat');
      expect(result.conversation.messages.map((message) => message.text), [
        'View details',
        'Opening details.',
      ]);
      expect(result.conversation.message, 'Choose an option.');
    });

    test('sends the requested locale when starting the Chat Flow', () async {
      late RequestOptions request;
      final dio = _dio((options) {
        request = options;
        return _jsonResponse(
          200,
          '{"success":true,"data":{"conversation_id":12,"status":"bot","step":{"message":"မင်္ဂလာပါ","options":[{"id":1,"label":"ဝန်ထမ်းနှင့် စကားပြောမည်","action":"transfer_agent"}]},"messages":[]}}',
        );
      });

      final conversation =
          await ChatRepository(dio).startConversation(language: 'my');

      expect(request.method, 'POST');
      expect(request.path, '/chat/start');
      expect(request.data, {'language': 'my', 'channel': 'bot'});
      expect(conversation.message, 'မင်္ဂလာပါ');
      expect(conversation.options.single.label, 'ဝန်ထမ်းနှင့် စကားပြောမည်');
    });

    test('starts a staff conversation with the staff channel', () async {
      late RequestOptions request;
      final dio = _dio((options) {
        request = options;
        return _jsonResponse(
          201,
          '{"success":true,"data":{"conversation_id":120,"channel":"staff","status":"with_agent","can_send_message":true,"can_select_option":false,"is_closed":false,"can_start_new_conversation":false,"messages":[]}}',
        );
      });

      final conversation = await ChatRepository(dio).startConversation(
        channel: ChatChannel.staff,
      );

      expect(request.method, 'POST');
      expect(request.path, '/chat/start');
      expect(request.data, {'language': 'en', 'channel': 'staff'});
      expect(conversation.channel, ChatChannel.staff);
      expect(conversation.canSendMessage, isTrue);
      expect(conversation.canSelectOption, isFalse);
    });

    test('rejects a response returned from the wrong chat channel', () async {
      final dio = _dio((_) => _jsonResponse(
            200,
            '{"success":true,"data":{"conversation_id":120,"channel":"bot","status":"with_agent","messages":[]}}',
          ));

      expect(
        () => ChatRepository(dio).fetchCurrentConversation(
          channel: ChatChannel.staff,
        ),
        throwsA(isA<ApiException>()),
      );
    });

    test('closes the specified conversation', () async {
      late RequestOptions request;
      final dio = _dio((options) {
        request = options;
        return _jsonResponse(200, '{"success":true}');
      });

      await ChatRepository(dio).closeConversation(conversationId: '12');

      expect(request.method, 'POST');
      expect(request.path, '/chat/close');
      expect(request.data, {'conversation_id': 12});
    });

    test('classifies Laravel conflicts as closed only for closed status',
        () async {
      final waitingDio = _dio((_) => _jsonResponse(
            409,
            '{"success":false,"data":{"status":"waiting_agent"}}',
          ));

      final waitingError = await _sendFailure(waitingDio);

      expect(waitingError.failure, ApiFailure.validation);
    });
  });

  group('ChatRealtimeEventParser', () {
    test('parses the Laravel conversation status event contract', () {
      final event = ChatRealtimeEventParser.parse(
        eventName: 'chat.conversation.status_changed',
        data: '''
          {"conversation_id":12,"status":"open","previous_status":"waiting_agent",
           "agent":{"id":4,"username":"agent"},"can_send_message":true,
           "can_select_option":false,"is_closed":false,
           "can_start_new_conversation":false}
        ''',
      );

      expect(event, isA<ChatRealtimeConversationEvent>());
      final statusEvent = event! as ChatRealtimeConversationEvent;
      expect(statusEvent.conversationId, '12');
      expect(statusEvent.status, ChatConversationStatus.open);
      expect(statusEvent.channel, ChatChannel.bot);
      expect(statusEvent.canSendMessage, isTrue);
      expect(statusEvent.canSelectOption, isFalse);
    });

    test('parses the Laravel ChatMessageResource broadcast payload', () {
      final event = ChatRealtimeEventParser.parse(
        eventName: 'chat.message.created',
        data: '''
          {"message":{"id":101,"conversation_id":12,"client_message_id":null,
           "sender_type":"agent","message":"How can I help?",
           "attachment_path":null,"option_id":null,"flow_options":[],
           "created_at":"2026-10-07T01:00:00.000Z"}}
        ''',
      );

      expect(event, isA<ChatRealtimeMessageEvent>());
      final messageEvent = event! as ChatRealtimeMessageEvent;
      expect(messageEvent.message.id, '101');
      expect(messageEvent.message.conversationId, '12');
      expect(messageEvent.message.role, 'agent');
      expect(messageEvent.message.channel, ChatChannel.bot);
      expect(messageEvent.message.text, 'How can I help?');
      expect(messageEvent.message.createdAt,
          DateTime.parse('2026-10-07T01:00:00.000Z'));
    });

    test('parses temporary client typing events', () {
      final event = ChatRealtimeEventParser.parse(
        eventName: 'client-typing',
        data: '{"conversation_id":"12"}',
      );

      expect(event, isA<ChatRealtimeTypingEvent>());
      expect((event! as ChatRealtimeTypingEvent).conversationId, '12');
    });

    test('parses message receipt updates with both read fields', () {
      final event = ChatRealtimeEventParser.parse(
        eventName: '.chat.message.receipts.updated',
        data:
            '{"conversation_id":12,"messages":[{"id":43,"is_read":true,"read_at":"2026-10-07T01:02:00.000Z"}]}',
      );

      expect(event, isA<ChatRealtimeReceiptsUpdatedEvent>());
      final receiptsEvent = event! as ChatRealtimeReceiptsUpdatedEvent;
      expect(receiptsEvent.conversationId, '12');
      expect(receiptsEvent.messages.single.id, '43');
      expect(receiptsEvent.messages.single.isRead, isTrue);
      expect(
        receiptsEvent.messages.single.readAt,
        DateTime.parse('2026-10-07T01:02:00.000Z'),
      );
    });

    test('parses conversation.started with its channel', () {
      final event = ChatRealtimeEventParser.parse(
        eventName: 'conversation.started',
        data: '{"conversation_id":12,"channel":"staff"}',
      );

      expect(event, isA<ChatRealtimeConversationStartedEvent>());
      final startedEvent = event! as ChatRealtimeConversationStartedEvent;
      expect(startedEvent.conversationId, '12');
      expect(startedEvent.channel, ChatChannel.staff);

      final missingChannelEvent = ChatRealtimeEventParser.parse(
        eventName: 'conversation.started',
        data: '{"conversation_id":13}',
      )! as ChatRealtimeConversationStartedEvent;
      expect(missingChannelEvent.channel, ChatChannel.bot);
    });

    test('parses a service request status change', () {
      final event = ChatRealtimeEventParser.parse(
        eventName: 'service_request.status_changed',
        data:
            '{"type":"relocation","id":12,"status":"approved","ticket_number":"REL-1"}',
      );

      expect(event, isA<ServiceRequestStatusRealtimeEvent>());
      final statusEvent = event! as ServiceRequestStatusRealtimeEvent;
      expect(statusEvent.type, 'relocation');
      expect(statusEvent.id, '12');
      expect(statusEvent.status, 'approved');
      expect(statusEvent.ticketNumber, 'REL-1');
    });

    test('parses legacy installation application status change', () {
      final event = ChatRealtimeEventParser.parse(
        eventName: 'installation_application.status_changed',
        data:
            '{"id":9,"status":"approved","ticket_number":"INS-1"}',
      );

      expect(event, isA<ServiceRequestStatusRealtimeEvent>());
      final statusEvent = event! as ServiceRequestStatusRealtimeEvent;
      expect(statusEvent.type, 'installation_application');
      expect(statusEvent.id, '9');
      expect(statusEvent.status, 'approved');
      expect(statusEvent.ticketNumber, 'INS-1');
    });

    test('returns no event for malformed payload without a UI stream error',
        () {
      expect(
        ChatRealtimeEventParser.parse(
          eventName: 'chat.message.created',
          data: '{"message":{"sender_type":"agent"}}',
        ),
        isNull,
      );
    });
  });

  group('SupportChatPage staff mode', () {
    testWidgets('loads the staff conversation ID from the route', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        LocalPrefs.sessionUserIdKey: 'user-route-chat',
      });
      final preferences = await SharedPreferences.getInstance();
      final repository = _FakeChatRepository(
        const ChatConversationModel(
          id: 'staff-route-chat',
          status: ChatConversationStatus.open,
          message: null,
          channel: ChatChannel.staff,
          canSendMessage: true,
        ),
      );
      final controller = SupportChatController(
        repository,
        _FakeRealtimeClient(),
        userId: 'user-route-chat',
        preferences: preferences,
        channel: ChatChannel.staff,
      );

      await _pumpChatPage(
        tester,
        controller,
        conversationId: 'staff-route-chat',
      );
      await tester.pumpAndSettle();

      expect(repository.lastRefreshConversationId, 'staff-route-chat');
      expect(repository.lastRefreshChannel, 'staff');
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders a 2,000-word message in the current chat',
        (tester) async {
      final longMessage = List.filled(2000, 'message').join(' ');
      SharedPreferences.setMockInitialValues({
        LocalPrefs.sessionUserIdKey: 'user-long-message',
      });
      final preferences = await SharedPreferences.getInstance();
      final previousMessageTime = DateTime.now().subtract(
        const Duration(minutes: 1),
      );
      final repository = _FakeChatRepository(
        ChatConversationModel(
          id: 'staff-long-message',
          status: ChatConversationStatus.open,
          message: null,
          channel: ChatChannel.staff,
          canSendMessage: true,
          messages: [
            ChatMessageModel(
              id: 'previous-message',
              conversationId: 'staff-long-message',
              text: 'Previous message',
              role: 'customer',
              channel: ChatChannel.staff,
              createdAt: previousMessageTime,
            ),
          ],
        ),
      );
      final controller = SupportChatController(
        repository,
        _FakeRealtimeClient(),
        userId: 'user-long-message',
        preferences: preferences,
        channel: ChatChannel.staff,
      );

      await _pumpChatPage(tester, controller);

      repository.current = ChatConversationModel(
        id: 'staff-long-message',
        status: ChatConversationStatus.open,
        message: null,
        channel: ChatChannel.staff,
        canSendMessage: true,
        messages: [
          ChatMessageModel(
            id: 'previous-message',
            conversationId: 'staff-long-message',
            text: 'Previous message',
            role: 'customer',
            channel: ChatChannel.staff,
            createdAt: previousMessageTime,
          ),
          ChatMessageModel(
            id: 'long-message',
            conversationId: 'staff-long-message',
            text: longMessage,
            role: 'customer',
            channel: ChatChannel.staff,
            createdAt: DateTime.now(),
          ),
        ],
      );
      await controller.refreshStaffConversation();
      await tester.pumpAndSettle();

      final messageFinder = find.text(longMessage);
      expect(messageFinder, findsOneWidget);
      expect(tester.getSize(messageFinder).height, greaterThan(0));
      expect(tester.takeException(), isNull);
      final chatList = find.byType(ListView);
      final scrollable = tester.state<ScrollableState>(
        find.descendant(
          of: chatList,
          matching: find.byType(Scrollable),
        ),
      );
      expect(scrollable.position.pixels, 0);
      expect(scrollable.position.maxScrollExtent, greaterThan(0));
    });

    testWidgets('shows the correct empty, historical, and closed staff states',
        (tester) async {
      final pendingMessage = Completer<ChatMessageModel>();
      final repository = _FakeChatRepository(
        const ChatConversationModel(
          id: null,
          status: ChatConversationStatus.unknown,
          message: null,
          channel: ChatChannel.staff,
          canStartNewConversation: true,
        ),
        onSendMessage: (_) => pendingMessage.future,
      )..onStartConversation = () async => const ChatConversationModel(
            id: 'staff-13',
            status: ChatConversationStatus.waiting,
            message: null,
            channel: ChatChannel.staff,
            messages: [
              ChatMessageModel(
                id: 'wait-1',
                conversationId: 'staff-13',
                text: 'We will get back to you as soon as possible...',
                role: 'system',
                channel: ChatChannel.staff,
              ),
            ],
          );
      SharedPreferences.setMockInitialValues({
        LocalPrefs.sessionUserIdKey: 'user-7',
      });
      final preferences = await SharedPreferences.getInstance();
      final realtime = _FakeRealtimeClient();
      final controller = SupportChatController(
        repository,
        realtime,
        userId: 'user-7',
        preferences: preferences,
        channel: ChatChannel.staff,
      );

      await _pumpChatPage(tester, controller);

      expect(find.text('Start new conversation'), findsOneWidget);
      expect(
        find.text(
          'Hello! Welcome to our support team. Tap Start new conversation to get help.',
        ),
        findsOneWidget,
      );
      expect(find.byType(TextField), findsNothing);
      expect(find.text('Retry'), findsNothing);
      expect(repository.startCount, 0);
      expect(realtime.subscribedUserIds, ['user-7']);
      final introductionBeforeStart = controller.state.messages.singleWhere(
        (message) => message.id == 'staff-introduction',
      );

      await tester.tap(find.text('Start new conversation'));
      await tester.pump();
      await tester.pump();
      expect(repository.startCount, 1);
      expect(repository.lastStartChannel, 'staff');
      expect(
        find.text('We will get back to you as soon as possible...'),
        findsOneWidget,
      );
      expect(
        find.text(
          'Hello! Welcome to our support team. Tap Start new conversation to get help.',
        ),
        findsOneWidget,
      );
      final introductionAfterStart = controller.state.messages.singleWhere(
        (message) => message.id == 'staff-introduction',
      );
      expect(
        introductionAfterStart.sentAt,
        introductionBeforeStart.sentAt,
      );
      final cachedStaffMessages = ChatTranscriptCache(
        preferences,
        channel: ChatChannel.staff,
        ownerId: 'user-7',
      ).read()!['messages'] as List;
      expect(
        cachedStaffMessages
            .whereType<Map>()
            .any((message) => message['id'] == 'staff-introduction'),
        isTrue,
      );

      repository.current = const ChatConversationModel(
        id: '12',
        status: ChatConversationStatus.open,
        message: null,
        channel: ChatChannel.staff,
        canSendMessage: true,
        messages: [
          ChatMessageModel(
            id: '1',
            conversationId: '12',
            text: 'Choose a bot option',
            role: 'system',
            channel: ChatChannel.staff,
            flowOptions: [
              ChatFlowOption(id: '4', label: 'Bot option'),
            ],
          ),
        ],
      );
      await controller.loadCurrentConversation(startIfMissing: false);
      await tester.pump();
      expect(find.text('Choose a bot option'), findsOneWidget);
      expect(find.text('Bot option'), findsNothing);
      expect(await controller.selectOption('4'), isNull);
      expect(repository.selectCount, 0);

      repository.current = const ChatConversationModel(
        id: '12',
        status: ChatConversationStatus.closed,
        message: null,
        channel: ChatChannel.staff,
        isClosedFlag: true,
        canStartNewConversation: true,
      );
      await controller.loadCurrentConversation(startIfMissing: false);
      await tester.pump();
      expect(find.text('Conversation closed'), findsOneWidget);
      expect(find.text('Start new conversation'), findsOneWidget);

      final requestsBeforeOtherChannelEvent = repository.fetchCount;
      realtime.addEvent(const ChatRealtimeConversationStartedEvent(
        channel: ChatChannel.bot,
        conversationId: 'bot-12',
      ));
      expect(repository.fetchCount, requestsBeforeOtherChannelEvent);

      repository.current = ChatConversationModel(
        id: 'staff-admin-started',
        status: ChatConversationStatus.open,
        message: null,
        channel: ChatChannel.staff,
        canSendMessage: true,
        canSelectOption: false,
        isClosedFlag: false,
        canStartNewConversation: false,
        messages: [
          ChatMessageModel(
            id: '40',
            conversationId: 'staff-admin-started',
            text: 'Previous message',
            role: 'customer',
            channel: ChatChannel.staff,
            createdAt: DateTime.utc(2026, 10, 6, 16),
            isRead: true,
            readAt: DateTime.utc(2026, 10, 6, 17),
          ),
          ChatMessageModel(
            id: '41',
            conversationId: 'staff-admin-started',
            text: 'An agent is here.',
            role: 'agent',
            channel: ChatChannel.staff,
            createdAt: DateTime.utc(2026, 10, 6, 18),
          ),
        ],
      );
      realtime.addEvent(const ChatRealtimeConversationStartedEvent(
        channel: ChatChannel.staff,
        conversationId: 'staff-admin-started',
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(controller.state.conversationId, 'staff-admin-started');
      expect(controller.state.canSendMessage, isTrue);
      expect(repository.lastRefreshConversationId, isNull);
      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('Start new conversation'), findsNothing);
      expect(find.text('Conversation closed'), findsNothing);
      expect(find.text('Previous message'), findsOneWidget);
      expect(find.textContaining('2026/10/06'), findsOneWidget);
      expect(find.textContaining('2026/10/07'), findsOneWidget);
      expect(find.text('Last read'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Last read')).dy,
        lessThan(tester.getTopLeft(find.text('An agent is here.')).dy),
      );
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Image &&
              widget.image is AssetImage &&
              widget.width == 22 &&
              (widget.image as AssetImage).assetName ==
                  'assets/images/support/customer_service.png',
        ),
        findsAtLeastNWidgets(1),
      );

      final olderMessages = List.generate(
        30,
        (index) => ChatMessageModel(
          id: 'older-$index',
          conversationId: 'staff-admin-started',
          text: 'Older message $index',
          role: 'agent',
          channel: ChatChannel.staff,
          createdAt: DateTime.utc(2026, 10, 6, index),
        ),
      );
      repository.current = ChatConversationModel(
        id: 'staff-admin-started',
        status: ChatConversationStatus.open,
        message: null,
        channel: ChatChannel.staff,
        canSendMessage: true,
        messages: olderMessages,
      );
      await controller.refreshStaffConversation();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      final chatList = find.byType(ListView);
      final chatScrollable = tester.state<ScrollableState>(
        find.descendant(
          of: chatList,
          matching: find.byType(Scrollable),
        ),
      );
      chatScrollable.position.jumpTo(chatScrollable.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(
        chatScrollable.position.pixels,
        greaterThan(80),
      );

      final incomingMessages = List.generate(
        7,
        (index) => ChatMessageModel(
          id: 'incoming-$index',
          conversationId: 'staff-admin-started',
          text: 'Incoming message $index',
          role: 'agent',
          channel: ChatChannel.staff,
          createdAt: DateTime.utc(2026, 10, 8, index),
        ),
      );
      repository.current = ChatConversationModel(
        id: 'staff-admin-started',
        status: ChatConversationStatus.open,
        message: null,
        channel: ChatChannel.staff,
        canSendMessage: true,
        messages: [...olderMessages, ...incomingMessages],
      );
      await controller.refreshStaffConversation();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('7'), findsOneWidget);
      await tester.tap(find.text('7'));
      await tester.pumpAndSettle();
      expect(find.text('New messages'), findsOneWidget);

      final providerContainer = ProviderScope.containerOf(
        tester.element(find.byType(SupportChatPage)),
      );
      providerContainer.read(profileControllerProvider.notifier).state =
          const UserProfileModel(
        id: 'user-7',
        fullName: 'Customer Name',
        phone: '',
        accountNumber: '',
        username: 'mobile-user',
      );
      await tester.pump();
      final requestsBeforeHelpSelection = repository.fetchCount;
      providerContainer
          .read(supportHelpTabSelectionRevisionProvider.notifier)
          .state++;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(repository.fetchCount, requestsBeforeHelpSelection + 1);

      final requestsBeforeResume = repository.fetchCount;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(repository.fetchCount, requestsBeforeResume + 1);
      expect(repository.lastRefreshChannel, 'staff');
      expect(repository.lastRefreshConversationId, isNull);

      final input = find.byType(TextField);
      await tester.tap(input);
      await tester.pump();
      expect(tester.widget<TextField>(input).focusNode!.hasFocus, isTrue);
      await tester.tapAt(const Offset(20, 100));
      await tester.pump();
      expect(tester.widget<TextField>(input).focusNode!.hasFocus, isFalse);
      await tester.tap(input);
      await tester.pump();
      await tester.enterText(input, 'Widget message');
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pumpAndSettle();

      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byIcon(Icons.access_time), findsOneWidget);
      expect(
        tester.widget<Icon>(find.byIcon(Icons.access_time)).color,
        AppColors.textMuted,
      );
      expect(
        controller.state.messages.any(
          (message) =>
              message.id?.startsWith('local-') == true &&
              message.status == ChatMessageStatus.sending,
        ),
        isTrue,
      );
      expect(tester.widget<TextField>(input).controller?.text, isEmpty);
      await tester.enterText(input, 'Next message');

      pendingMessage.complete(_message(
        id: 'widget-confirmed',
        text: 'Widget message',
        role: 'customer',
        time: '2026-10-09T01:00:00.000Z',
      ));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.access_time), findsNothing);
      expect(find.byIcon(Icons.done), findsOneWidget);
      expect(
        tester.widget<Icon>(find.byIcon(Icons.done)).color,
        AppColors.primary,
      );
      expect(
        controller.state.messages.any(
          (message) => message.id?.startsWith('local-') == true,
        ),
        isFalse,
      );
      expect(tester.widget<TextField>(input).controller?.text, 'Next message');

      await tester.scrollUntilVisible(
        find.text('An agent is here.'),
        300,
        scrollable: find.descendant(
          of: chatList,
          matching: find.byType(Scrollable),
        ),
      );
      await tester.pumpAndSettle();
      await tester.longPress(find.text('An agent is here.'));
      await tester.pump();
      expect(find.text('Replying to'), findsOneWidget);
      chatScrollable.position.jumpTo(0);
      await tester.pumpAndSettle();

      controller.state = controller.state.copyWith(
        messages: controller.state.messages
            .map(
              (message) => message.id == 'widget-confirmed'
                  ? ChatMessage(
                      id: message.id,
                      conversationId: message.conversationId,
                      senderType: message.senderType,
                      text: message.text,
                      isMine: message.isMine,
                      sentAt: message.sentAt,
                      status: message.status,
                      fileName: message.fileName,
                      imageBytes: message.imageBytes,
                      imageUrl: message.imageUrl,
                      isRead: false,
                      readAt: DateTime(2026, 10, 7, 1, 2),
                      replyToMessageId: 'reply-previous',
                      replyToText: 'Quoted context',
                      replyToSenderType: 'customer',
                      replyToCreatedAt: DateTime(2026, 10, 7, 1, 2),
                    )
                  : message,
            )
            .toList(),
      );
      await tester.pump();
      expect(find.byIcon(Icons.done), findsOneWidget);

      controller.state = controller.state.copyWith(
        messages: controller.state.messages
            .map(
              (message) => message.id == 'widget-confirmed'
                  ? message.withReceipt(
                      isRead: true,
                      readAt: DateTime(2026, 10, 7, 1, 2),
                    )
                  : message,
            )
            .toList(),
      );
      await tester.pump();
      expect(find.byIcon(Icons.done_all), findsOneWidget);
      expect(find.text('mobile-user'), findsOneWidget);
      expect(find.text('1:02 AM'), findsOneWidget);
      expect(find.text('Quoted context'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('mobile-user')).dy,
        equals(tester.getTopLeft(find.text('1:02 AM')).dy),
      );
      expect(
        tester.getTopLeft(find.text('1:02 AM')).dy,
        lessThan(tester.getTopLeft(find.text('Quoted context')).dy),
      );
      expect(
        tester.getTopLeft(find.text('Quoted context')).dy,
        lessThan(tester.getTopLeft(find.text('Widget message')).dy),
      );

      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pump();

      final sentAt = DateTime(2026, 10, 7);
      final longUserText =
          List.filled(30, 'This is a long user message.').join(' ');
      final longBotText =
          List.filled(30, 'This is a long bot message.').join(' ');
      controller.state = SupportChatState(
        status: ChatConversationStatus.open,
        conversationId: 'staff-admin-started',
        canSendMessageFlag: true,
        messages: [
          ChatMessage(
            id: 'short-user',
            text: 'yy',
            isMine: true,
            sentAt: sentAt,
          ),
          ChatMessage(
            id: 'long-user',
            text: longUserText,
            isMine: true,
            sentAt: sentAt.add(const Duration(seconds: 1)),
          ),
          ChatMessage(
            id: 'short-bot',
            text: 'ok',
            isMine: false,
            sentAt: sentAt.add(const Duration(seconds: 2)),
          ),
          ChatMessage(
            id: 'long-bot',
            text: longBotText,
            isMine: false,
            sentAt: sentAt.add(const Duration(seconds: 3)),
          ),
        ],
      );
      await tester.pump();

      final screenWidth =
          tester.view.physicalSize.width / tester.view.devicePixelRatio;
      final shortUserBubble = find.ancestor(
        of: find.text('yy'),
        matching: find.byType(ConstrainedBox),
      );
      final longUserBubble = find.ancestor(
        of: find.text(longUserText),
        matching: find.byType(ConstrainedBox),
      );
      final shortBotBubble = find.ancestor(
        of: find.text('ok'),
        matching: find.byType(ConstrainedBox),
      );
      final longBotBubble = find.ancestor(
        of: find.text(longBotText),
        matching: find.byType(ConstrainedBox),
      );
      expect(find.text('yy'), findsOneWidget);
      expect(find.text(longUserText), findsOneWidget);
      expect(find.text('ok'), findsOneWidget);
      expect(find.text(longBotText), findsOneWidget);
      expect(
        tester.getSize(shortUserBubble.first).width,
        lessThan(screenWidth * 0.78),
      );
      expect(
        tester.getSize(longUserBubble.first).width,
        lessThanOrEqualTo(screenWidth * 0.78),
      );
      expect(
        tester.getSize(shortBotBubble.first).width,
        lessThan(screenWidth * 0.78),
      );
      expect(
        tester.getSize(longBotBubble.first).width,
        lessThanOrEqualTo(screenWidth * 0.78),
      );

      controller.state = SupportChatState(
        status: ChatConversationStatus.open,
        conversationId: 'staff-admin-started',
        canSendMessageFlag: true,
        messages: [
          ChatMessage(
            id: 'legacy-image',
            text: 'legacy.png',
            isMine: true,
            sentAt: sentAt,
            imageUrl: 'https://example.test/legacy.png',
          ),
          ChatMessage(
            id: 'image-caption',
            text: 'Attached caption',
            isMine: true,
            sentAt: sentAt.add(const Duration(seconds: 1)),
            imageUrl: 'https://example.test/photo.png',
          ),
          ChatMessage(
            id: 'image-filename',
            text: 'photo.png',
            isMine: true,
            sentAt: sentAt.add(const Duration(seconds: 2)),
            fileName: 'photo.png',
            imageUrl: 'https://example.test/photo.png',
          ),
        ],
      );
      await tester.pump();

      expect(find.text('legacy.png'), findsNothing);
      expect(find.text('photo.png'), findsNothing);
      expect(find.text('Attached caption'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 500));
    });
  });

  group('SupportChatController', () {
    test('marks visible agent messages read with both receipt fields',
        () async {
      final repository = _FakeChatRepository(
        ChatConversationModel(
          id: '12',
          status: ChatConversationStatus.open,
          message: null,
          messages: [
            const ChatMessageModel(id: '40', text: 'Reply', role: 'agent'),
            ChatMessageModel(
              id: '41',
              text: 'Already read',
              role: 'agent',
              isRead: true,
              readAt: DateTime.utc(2026, 10, 7, 1, 2),
            ),
          ],
        ),
      );

      final controller = await _controller(repository);
      await Future<void>.delayed(Duration.zero);

      expect(repository.markReadCount, 1);
      expect(repository.lastReadConversationId, '12');
      expect(repository.lastReadMessageId, '40');
      final message =
          controller.state.messages.firstWhere((item) => item.id == '40');
      expect(message.isRead, isTrue);
      expect(message.readAt, isNotNull);
    });

    test('marks visible messages read using each historical conversation ID',
        () async {
      final repository = _FakeChatRepository(
        ChatConversationModel(
          id: '12',
          status: ChatConversationStatus.open,
          message: null,
          channel: ChatChannel.staff,
          messages: const [
            ChatMessageModel(
              id: '40',
              conversationId: '11',
              text: 'Closing message',
              role: 'agent',
            ),
            ChatMessageModel(
              id: '41',
              conversationId: '12',
              text: 'Current message',
              role: 'agent',
            ),
          ],
        ),
      );

      final controller = await _controller(repository);
      await Future<void>.delayed(Duration.zero);

      expect(repository.markReadRequests, [
        '11:40',
        '12:41',
      ]);
      expect(
          controller.state.messages.every((message) => message.isRead), isTrue);
    });

    test('applies live receipt updates to the user message', () async {
      final realtime = _FakeRealtimeClient();
      final repository = _FakeChatRepository(
        const ChatConversationModel(
          id: '12',
          status: ChatConversationStatus.open,
          message: null,
          messages: [
            ChatMessageModel(id: '42', text: 'Question', role: 'customer'),
          ],
        ),
      );
      final controller = await _controller(repository, realtime: realtime);
      final readAt = DateTime.utc(2026, 10, 7, 1, 2);

      realtime.addEvent(
        ChatRealtimeReceiptsUpdatedEvent(
          conversationId: '12',
          messages: [
            ChatMessageReceipt(id: '42', isRead: true, readAt: readAt),
          ],
        ),
      );
      await Future<void>.delayed(Duration.zero);

      final message =
          controller.state.messages.firstWhere((item) => item.id == '42');
      expect(message.isRead, isTrue);
      expect(message.readAt, readAt);
    });
    test('recreates account-scoped providers and restores only that account',
        () async {
      SharedPreferences.setMockInitialValues({
        '${LocalPrefs.botChatCacheKey}:user-a':
            '{"conversationId":"chat-a","status":"open"}',
      });
      final preferences = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [
          currentUserIdProvider.overrideWith((ref) => 'user-a'),
          sharedPreferencesProvider.overrideWithValue(preferences),
          chatRepositoryProvider.overrideWithValue(
            _FakeChatRepository(_conversation(ChatConversationStatus.unknown)),
          ),
          chatRealtimeClientProvider.overrideWithValue(_FakeRealtimeClient()),
        ],
      );
      addTearDown(container.dispose);
      final subscription = container.listen(
        supportChatControllerProvider(ChatChannel.bot),
        (_, __) {},
      );
      addTearDown(subscription.close);

      final userAController = container
          .read(supportChatControllerProvider(ChatChannel.bot).notifier);
      expect(userAController.state.conversationId, 'chat-a');

      container.read(currentUserIdProvider.notifier).state = 'user-b';
      final userBController = container
          .read(supportChatControllerProvider(ChatChannel.bot).notifier);
      expect(identical(userBController, userAController), isFalse);
      expect(userBController.state.conversationId, isNull);

      container.read(currentUserIdProvider.notifier).state = 'user-a';
      final restoredController = container
          .read(supportChatControllerProvider(ChatChannel.bot).notifier);
      expect(restoredController.state.conversationId, 'chat-a');
    });

    test('does not load or persist a transcript without a user ID', () async {
      SharedPreferences.setMockInitialValues({});
      final preferences = await SharedPreferences.getInstance();
      final repository = _FakeChatRepository(
        _conversation(ChatConversationStatus.unknown),
      );
      final controller = SupportChatController(
        repository,
        _FakeRealtimeClient(),
        userId: null,
        preferences: preferences,
      );
      addTearDown(controller.dispose);

      await controller.loadCurrentConversation();
      await controller.startConversation();

      expect(repository.fetchCount, 0);
      expect(repository.startCount, 0);
      expect(controller.state.messages, isEmpty);
      expect(
        preferences.getKeys().where(
              (key) => key.startsWith(LocalPrefs.botChatCacheKey),
            ),
        isEmpty,
      );
    });

    test('closes the active conversation and unsubscribes realtime', () async {
      final repository = _FakeChatRepository(
        _conversation(
          ChatConversationStatus.open,
          message: 'Current prompt',
          options: const [ChatFlowOption(id: '1', label: 'Option')],
        ),
      );
      final realtime = _FakeRealtimeClient();
      String? unsubscribedConversationId;
      realtime.onUnsubscribeConversation = (conversationId) async {
        unsubscribedConversationId = conversationId;
      };
      final controller = await _controller(repository, realtime: realtime);

      expect(await controller.closeConversation(), isTrue);

      expect(repository.closeCount, 1);
      expect(repository.lastCloseConversationId, '12');
      expect(controller.state.status, ChatConversationStatus.closed);
      expect(controller.state.flowMessage, isNull);
      expect(controller.state.options, isEmpty);
      expect(controller.state.isClosingConversation, isFalse);
      expect(unsubscribedConversationId, '12');
    });

    test('keeps the conversation open and exposes a close API error', () async {
      final repository = _FakeChatRepository(
        _conversation(ChatConversationStatus.waiting),
      )..onCloseConversation = (_) async {
          throw const ApiException(ApiFailure.offline);
        };
      final controller = await _controller(repository);

      expect(await controller.closeConversation(), isFalse);

      expect(controller.state.status, ChatConversationStatus.waiting);
      expect(controller.state.isClosingConversation, isFalse);
      expect(controller.state.errorMessage, 'api.offline');
    });

    test(
        'auto-starts conversation on initial load if no active conversation exists',
        () async {
      final noConversation = const ChatConversationModel(
        id: null,
        status: ChatConversationStatus.unknown,
        message: null,
        canStartNewConversation: true,
      );
      final repository = _FakeChatRepository(noConversation);
      final controller = await _controller(repository);

      expect(repository.startCount, 1);
      expect(controller.state.status, ChatConversationStatus.chatFlow);
      expect(controller.state.conversationId, '100');
      expect(controller.state.flowMessage, 'Welcome to Support!');
      expect(
        controller.state.options.map((o) => o.label),
        ['Personal', 'Business'],
      );
    });

    test('uses the staff channel and server capabilities', () async {
      final repository = _FakeChatRepository(
        const ChatConversationModel(
          id: null,
          status: ChatConversationStatus.unknown,
          message: null,
          canStartNewConversation: true,
        ),
      )..onStartConversation = () async => const ChatConversationModel(
            id: 'staff-100',
            status: ChatConversationStatus.chatFlow,
            message: null,
            channel: ChatChannel.staff,
            canSendMessage: true,
            canSelectOption: false,
            isClosedFlag: false,
            canStartNewConversation: false,
          );
      final controller = SupportChatController(
        repository,
        _FakeRealtimeClient(),
        userId: 'test-user',
        channel: ChatChannel.staff,
      );
      addTearDown(controller.dispose);

      await controller.loadCurrentConversation(startIfMissing: false);
      expect(repository.lastRefreshChannel, 'staff');
      expect(repository.startCount, 0);

      await controller.startConversation();

      expect(repository.lastStartChannel, 'staff');
      expect(controller.state.canSendMessage, isTrue);
      expect(controller.state.canSelectOption, isFalse);
      expect(controller.state.canStartNewConversation, isFalse);
      expect(controller.state.composerEnabled, isTrue);
      expect(await controller.sendText('Staff message'), isTrue);
      expect(repository.sendCount, 1);
    });

    test('ignores realtime events from another channel', () async {
      final repository = _FakeChatRepository(
        const ChatConversationModel(
          id: 'staff-12',
          status: ChatConversationStatus.waiting,
          message: null,
          channel: ChatChannel.staff,
          canStartNewConversation: false,
        ),
      );
      final realtime = _FakeRealtimeClient();
      final controller = SupportChatController(
        repository,
        realtime,
        userId: 'test-user',
        channel: ChatChannel.staff,
      );
      addTearDown(controller.dispose);
      await controller.loadCurrentConversation(startIfMissing: false);

      realtime.addEvent(const ChatRealtimeConversationEvent(
        conversationId: 'staff-12',
        status: ChatConversationStatus.closed,
        channel: ChatChannel.bot,
      ));
      realtime.addMessage(const ChatMessageModel(
        id: 'bot-message',
        conversationId: 'staff-12',
        text: 'Bot message',
        role: 'agent',
        channel: ChatChannel.bot,
      ));

      expect(controller.state.status, ChatConversationStatus.waiting);
      expect(controller.state.isClosed, isFalse);
      expect(controller.state.messages, isEmpty);
    });

    test('ignores other-channel conversation.started events', () async {
      final repository = _FakeChatRepository(
        const ChatConversationModel(
          id: 'staff-closed',
          status: ChatConversationStatus.closed,
          message: null,
          channel: ChatChannel.staff,
          isClosedFlag: true,
          canStartNewConversation: true,
        ),
      );
      final realtime = _FakeRealtimeClient();
      final controller = SupportChatController(
        repository,
        realtime,
        userId: 'test-user',
        channel: ChatChannel.staff,
      );
      addTearDown(controller.dispose);
      await controller.loadCurrentConversation(startIfMissing: false);
      final requestCount = repository.fetchCount;

      realtime.addEvent(const ChatRealtimeConversationStartedEvent(
        channel: ChatChannel.bot,
        conversationId: 'bot-12',
      ));
      await Future<void>.delayed(Duration.zero);

      expect(repository.fetchCount, requestCount);
      expect(controller.state.conversationId, 'staff-closed');
    });

    test('refreshes staff current when a staff message event arrives',
        () async {
      final repository = _FakeChatRepository(
        const ChatConversationModel(
          id: 'staff-closed',
          status: ChatConversationStatus.closed,
          message: null,
          channel: ChatChannel.staff,
          isClosedFlag: true,
          canStartNewConversation: true,
        ),
      );
      final realtime = _FakeRealtimeClient();
      final controller = SupportChatController(
        repository,
        realtime,
        userId: 'test-user',
        channel: ChatChannel.staff,
      );
      addTearDown(controller.dispose);
      await controller.loadCurrentConversation(startIfMissing: false);
      final requestCount = repository.fetchCount;
      repository.current = const ChatConversationModel(
        id: 'staff-new',
        status: ChatConversationStatus.open,
        message: null,
        channel: ChatChannel.staff,
        canSendMessage: true,
        canStartNewConversation: false,
      );

      realtime.addMessage(const ChatMessageModel(
        id: 'staff-message',
        conversationId: 'staff-new',
        text: 'Agent reply',
        role: 'agent',
        channel: ChatChannel.staff,
      ));
      await Future<void>.delayed(Duration.zero);

      expect(repository.fetchCount, requestCount + 1);
      expect(repository.lastRefreshConversationId, isNull);
      expect(controller.state.conversationId, 'staff-new');
      expect(controller.state.canSendMessage, isTrue);
    });

    test('a staff current 404 clears only the staff cache and stays idle',
        () async {
      SharedPreferences.setMockInitialValues({
        LocalPrefs.sessionUserIdKey: 'user-1',
        '${LocalPrefs.botChatCacheKey}:user-1':
            '{"conversationId":"bot-12","status":"open"}',
        '${LocalPrefs.staffChatCacheKey}:user-1':
            '{"conversationId":"missing-staff","status":"waiting"}',
      });
      final preferences = await SharedPreferences.getInstance();
      final repository = _FakeChatRepository(
        const ChatConversationModel(
          id: null,
          status: ChatConversationStatus.unknown,
          message: null,
          channel: ChatChannel.staff,
        ),
      )..onFetchCurrent = () async {
          throw const ApiException(
            ApiFailure.unknown,
            statusCode: 404,
          );
        };
      final controller = SupportChatController(
        repository,
        _FakeRealtimeClient(),
        userId: 'user-1',
        preferences: preferences,
        channel: ChatChannel.staff,
      );
      addTearDown(controller.dispose);

      await controller.loadCurrentConversation();

      expect(repository.lastRefreshConversationId, 'missing-staff');
      expect(repository.lastRefreshChannel, 'staff');
      expect(repository.startCount, 0);
      expect(controller.state.conversationId, isNull);
      expect(controller.state.canStartNewConversation, isTrue);
      expect(controller.state.errorMessage, isNull);
      expect(
        preferences.getString('${LocalPrefs.staffChatCacheKey}:user-1'),
        isNull,
      );
      expect(
        preferences.getString('${LocalPrefs.botChatCacheKey}:user-1'),
        '{"conversationId":"bot-12","status":"open"}',
      );
    });

    test('can leave an empty conversation idle instead of auto-starting',
        () async {
      final repository = _FakeChatRepository(
        const ChatConversationModel(
          id: null,
          status: ChatConversationStatus.unknown,
          message: null,
        ),
      );
      final controller = SupportChatController(
        repository,
        _FakeRealtimeClient(),
        userId: 'test-user',
      );
      addTearDown(controller.dispose);

      await controller.loadCurrentConversation(startIfMissing: false);

      expect(repository.startCount, 0);
      expect(controller.state.status, ChatConversationStatus.unknown);
      expect(controller.state.conversationId, isNull);
      expect(controller.state.isLoading, isFalse);
    });

    test('does not start a conversation when the current request fails',
        () async {
      final repository = _FakeChatRepository(
        _conversation(ChatConversationStatus.unknown),
      );
      repository.onFetchCurrent = () async {
        throw const ApiException(ApiFailure.unknown);
      };
      final controller = await _controller(repository);

      expect(repository.startCount, 0);
      expect(controller.state.errorMessage, 'api.unknown');
    });

    test('finishes loading while Reverb subscription is still pending',
        () async {
      final subscription = Completer<void>();
      final realtime = _FakeRealtimeClient()
        ..onSubscribeConversation = (_) => subscription.future;
      final controller = SupportChatController(
        _FakeChatRepository(
          _conversation(
            ChatConversationStatus.open,
            messages: [
              _message(
                id: '1',
                text: 'Existing reply',
                role: 'agent',
                time: '2026-10-07T01:00:00.000Z',
              ),
            ],
          ),
        ),
        realtime,
        userId: 'test-user',
      );
      addTearDown(controller.dispose);

      await controller.loadCurrentConversation();

      expect(controller.state.isLoading, isFalse);
      expect(controller.state.messages, isNotEmpty);
      expect(controller.state.errorMessage, isNull);

      subscription.complete();
    });

    test(
        'unsubscribes a conversation whose subscription finishes after dispose',
        () async {
      final subscription = Completer<void>();
      final realtime = _FakeRealtimeClient()
        ..onSubscribeConversation = (_) => subscription.future;
      final controller = SupportChatController(
        _FakeChatRepository(_conversation(ChatConversationStatus.open)),
        realtime,
        userId: 'user-1',
      );

      await controller.loadCurrentConversation();
      controller.dispose();
      subscription.complete();
      await Future<void>.delayed(Duration.zero);

      expect(
        realtime.unsubscribedConversationIds.where((id) => id == '12'),
        hasLength(2),
      );
    });

    test('unsubscribes a staff user channel whose subscribe finishes late',
        () async {
      final subscription = Completer<void>();
      final realtime = _FakeRealtimeClient()
        ..onSubscribeUser = (_) => subscription.future;
      final controller = SupportChatController(
        _FakeChatRepository(_conversation(ChatConversationStatus.unknown)),
        realtime,
        userId: 'user-1',
        channel: ChatChannel.staff,
      );

      final subscribing = controller.subscribeStaffUserChannel();
      await Future<void>.delayed(Duration.zero);
      controller.dispose();
      subscription.complete();
      await subscribing;

      expect(realtime.unsubscribedUserIds, ['user-1', 'user-1']);
    });

    test('finishes loading while stale Reverb unsubscribe is still pending',
        () async {
      final noConversation = const ChatConversationModel(
        id: null,
        status: ChatConversationStatus.unknown,
        message: null,
        canStartNewConversation: true,
      );
      final repository = _FakeChatRepository(
        _conversation(ChatConversationStatus.open),
      );
      final unsubscribe = Completer<void>();
      final realtime = _FakeRealtimeClient()
        ..onUnsubscribeConversation = (_) => unsubscribe.future;
      final controller = await _controller(repository, realtime: realtime);
      repository.current = noConversation;

      await controller.loadCurrentConversation();

      expect(controller.state.isLoading, isFalse);
      expect(controller.state.isChatFlow, isTrue);
      expect(controller.state.errorMessage, isNull);

      unsubscribe.complete();
    });

    test('shows the current-conversation failure without starting a new chat',
        () async {
      final repository = _FakeChatRepository(
        _conversation(ChatConversationStatus.unknown),
      );
      repository.onFetchCurrent = () async {
        throw const ApiException(ApiFailure.unknown);
      };
      final controller = await _controller(repository);

      expect(controller.state.errorMessage, 'api.unknown');
      expect(repository.startCount, 0);
      expect(controller.state.isLoading, isFalse);
    });

    test(
        'tapping Start New Conversation creates a new conversation and replaces active state',
        () async {
      final closedConversation = _conversation(
        ChatConversationStatus.closed,
        messages: [
          _message(
            id: '1',
            text: 'Old chat msg',
            role: 'customer',
            time: '2026-10-07T01:00:00.000Z',
          )
        ],
      );
      final repository = _FakeChatRepository(closedConversation);
      final controller = await _controller(repository);

      expect(controller.state.isClosed, isTrue);
      expect(controller.state.messages, hasLength(1));

      await controller.startConversation();

      expect(repository.startCount, 1);
      expect(controller.state.isChatFlow, isTrue);
      expect(controller.state.conversationId, '100');
      expect(controller.state.messages.map((message) => message.text), [
        'Old chat msg',
        'Welcome to Support!',
      ]);
      expect(controller.state.flowMessage, 'Welcome to Support!');
    });

    test(
        'rebuilding or re-querying active state does not create duplicate conversations',
        () async {
      final repo = _FakeChatRepository(
        const ChatConversationModel(
          id: '12',
          status: ChatConversationStatus.chatFlow,
          message: 'Active flow',
        ),
      );
      final controller = await _controller(repo);
      expect(repo.startCount, 0);

      await controller.loadCurrentConversation();
      expect(repo.startCount, 0);
    });

    test('keeps active flow options when current refresh omits them', () async {
      final repo = _FakeChatRepository(
        _conversation(
          ChatConversationStatus.chatFlow,
          options: const [
            ChatFlowOption(id: '4', label: 'Personal'),
            ChatFlowOption(id: '5', label: 'Business'),
          ],
        ),
      );
      final controller = await _controller(repo);
      repo.current = const ChatConversationModel(
        id: '12',
        status: ChatConversationStatus.chatFlow,
        message: 'Active step',
      );

      await controller.loadCurrentConversation();

      expect(repo.lastRefreshConversationId, '12');
      expect(
        controller.state.options.map((option) => option.label),
        ['Personal', 'Business'],
      );
    });

    test('restores current options from persisted matching flow history',
        () async {
      final repository = _FakeChatRepository(
        ChatConversationModel(
          id: '12',
          status: ChatConversationStatus.chatFlow,
          message: 'Active step',
          messages: [
            _message(
              id: '22',
              text: 'Active step',
              role: 'system',
              time: '2026-10-07T01:00:00.000Z',
              flowOptions: const [
                ChatFlowOption(id: '4', label: 'Personal'),
                ChatFlowOption(id: '5', label: 'Business'),
              ],
            ),
          ],
        ),
      );
      final controller = await _controller(repository);

      expect(
        controller.state.options.map((option) => option.label),
        ['Personal', 'Business'],
      );
    });

    test('retains the latest flow options as read-only history after flow mode',
        () async {
      const options = [
        ChatFlowOption(id: '4', label: 'Personal'),
        ChatFlowOption(id: '5', label: 'Business'),
      ];
      final repository = _FakeChatRepository(
        _conversation(
          ChatConversationStatus.waiting,
          messages: [
            _message(
              id: '22',
              text: 'You are now waiting for an agent.',
              role: 'system',
              time: '2026-10-07T01:00:00.000Z',
              flowOptions: options,
            ),
          ],
        ),
      );
      final controller = await _controller(repository);

      expect(
        controller.state.messages.single.flowOptions
            .map((option) => option.label),
        ['Personal', 'Business'],
      );
    });

    test('retains each flow selection and bot step from the server response',
        () async {
      final repository = _FakeChatRepository(
        _conversation(
          ChatConversationStatus.chatFlow,
          messages: [
            _message(
              id: '1',
              text: 'How can we help?',
              role: 'system',
              time: '2026-10-07T01:00:00.000Z',
            ),
          ],
          options: const [
            ChatFlowOption(id: '4', label: 'Personal'),
            ChatFlowOption(id: '5', label: 'Business'),
          ],
        ),
      );
      repository.onSelectOption = (_) async => _conversation(
            ChatConversationStatus.chatFlow,
            messages: [
              _message(
                id: '1',
                text: 'How can we help?',
                role: 'system',
                time: '2026-10-07T01:00:00.000Z',
              ),
              _message(
                id: '2',
                text: 'Internet',
                role: 'customer',
                time: '2026-10-07T01:01:00.000Z',
                flowOptions: const [
                  ChatFlowOption(id: '4', label: 'Personal'),
                  ChatFlowOption(id: '5', label: 'Business'),
                ],
              ),
              _message(
                id: '3',
                text: 'Tell us your issue.',
                role: 'system',
                time: '2026-10-07T01:02:00.000Z',
              ),
            ],
            options: const [
              ChatFlowOption(id: '6', label: 'More options'),
            ],
          );
      final controller = await _controller(repository);

      await controller.selectOption('4');

      expect(repository.lastOptionConversationId, '12');
      expect(repository.lastOptionId, '4');
      expect(controller.state.messages.map((message) => message.text), [
        'How can we help?',
        'Internet',
        'Tell us your issue.',
      ]);
      expect(
        controller.state.messages[1].flowOptions.map((option) => option.label),
        ['Personal', 'Business'],
      );
      expect(
        controller.state.options.map((option) => option.label),
        ['More options'],
      );
    });

    test('returns to main menu and merges persisted history without duplicates',
        () async {
      const staleOptions = [ChatFlowOption(id: '8', label: 'Nested option')];
      const mainMenuOptions = [ChatFlowOption(id: '4', label: 'Internet')];
      final firstMessage = _message(
        id: '1',
        text: 'How can we help?',
        role: 'system',
        time: '2026-10-07T01:00:00.000Z',
      );
      final nestedMessage = _message(
        id: '2',
        text: 'Tell us your issue.',
        role: 'system',
        time: '2026-10-07T01:01:00.000Z',
        flowOptions: staleOptions,
      );
      final repository = _FakeChatRepository(
        _conversation(
          ChatConversationStatus.chatFlow,
          message: 'Tell us your issue.',
          messages: [firstMessage, nestedMessage],
          options: staleOptions,
        ),
      );
      repository.current = _conversation(
        ChatConversationStatus.chatFlow,
        message: 'How can we help?',
        messages: [firstMessage, nestedMessage],
        options: mainMenuOptions,
      );
      final navigationResult = Completer<ChatConversationModel>();
      repository.onNavigateToMainMenu = (_, __) => navigationResult.future;
      final controller = await _controller(repository);

      final navigation = controller.navigateToMainMenu(language: 'my');
      expect(controller.state.isNavigatingToMainMenu, isTrue);
      expect(await controller.navigateToMainMenu(language: 'my'), isFalse);
      expect(repository.navigateCount, 1);

      navigationResult.complete(repository.current);
      expect(await navigation, isTrue);

      expect(repository.navigateCount, 1);
      expect(repository.lastNavigateConversationId, '12');
      expect(repository.lastNavigateLanguage, 'my');
      expect(controller.state.flowMessage, 'How can we help?');
      expect(controller.state.options, mainMenuOptions);
      expect(
          controller.state.messages.map((message) => message.id), ['1', '2']);
      expect(controller.state.messages.map((message) => message.text), [
        'How can we help?',
        'Tell us your issue.',
      ]);
      expect(controller.state.isNavigatingToMainMenu, isFalse);
      expect(controller.state.errorMessage, isNull);

      await controller.loadCurrentConversation(language: 'my');
      expect(
          controller.state.messages.map((message) => message.id), ['1', '2']);
      expect(controller.state.options, mainMenuOptions);
    });

    test(
        'preserves chat state and shows an error when main-menu navigation fails',
        () async {
      final repository = _FakeChatRepository(
        _conversation(
          ChatConversationStatus.chatFlow,
          message: 'Nested step',
          options: const [ChatFlowOption(id: '8', label: 'Nested option')],
        ),
      )..onNavigateToMainMenu = (_, __) async {
          throw const ApiException(ApiFailure.offline);
        };
      final controller = await _controller(repository);

      expect(await controller.navigateToMainMenu(), isFalse);
      expect(controller.state.flowMessage, 'Nested step');
      expect(controller.state.options.single.label, 'Nested option');
      expect(controller.state.isNavigatingToMainMenu, isFalse);
      expect(controller.state.errorMessage, 'api.offline');
    });

    test('hides options after a non-step action response', () async {
      const options = [
        ChatFlowOption(id: '4', label: 'Personal'),
        ChatFlowOption(id: '5', label: 'Business'),
      ];
      final repository = _FakeChatRepository(
        _conversation(
          ChatConversationStatus.chatFlow,
          messages: [
            _message(
              id: '1',
              text: 'Choose a category.',
              role: 'system',
              time: '2026-10-07T01:00:00.000Z',
              flowOptions: options,
            ),
          ],
          options: options,
        ),
      );
      repository.selectAction = ChatFlowOptionAction.replyText;
      repository.onSelectOption = (_) async => _conversation(
            ChatConversationStatus.chatFlow,
            message: 'Here is the requested information.',
            options: options,
          );
      final controller = await _controller(repository);

      await controller.selectOption('4');

      expect(controller.state.options, isEmpty);
      expect(controller.state.messages[0].flowOptions, isNotEmpty);
      expect(controller.state.messages.last.text,
          'Here is the requested information.');
      expect(controller.state.messages.last.flowOptions, isEmpty);
    });

    test('keeps the current step and hides URL-action replies', () async {
      const options = [
        ChatFlowOption(id: '4', label: 'View details'),
        ChatFlowOption(id: '5', label: 'Continue'),
      ];
      final repository = _FakeChatRepository(
        _conversation(
          ChatConversationStatus.chatFlow,
          message: 'Choose an option.',
          messages: [
            _message(
              id: '1',
              text: 'Choose an option.',
              role: 'system',
              time: '2026-10-07T01:00:00.000Z',
              flowOptions: options,
            ),
          ],
          options: options,
        ),
      )
        ..selectAction = ChatFlowOptionAction.goToUrl
        ..selectUrl = 'https://example.test/details';
      repository.onSelectOption = (_) async => _conversation(
            ChatConversationStatus.waiting,
            message: 'A reply that should not be shown.',
            messages: [
              _message(
                id: '1',
                text: 'Choose an option.',
                role: 'system',
                time: '2026-10-07T01:00:00.000Z',
              ),
              _message(
                id: '2',
                text: 'View details',
                role: 'customer',
                time: '2026-10-07T01:01:00.000Z',
              ),
              _message(
                id: '3',
                text: 'A reply that should not be shown.',
                role: 'system',
                time: '2026-10-07T01:02:00.000Z',
              ),
            ],
            options: const [
              ChatFlowOption(id: '6', label: 'A different step'),
            ],
          );
      final controller = await _controller(repository);

      final result = await controller.selectOption('4');

      expect(result?.action, ChatFlowOptionAction.goToUrl);
      expect(result?.url, 'https://example.test/details');
      expect(controller.state.status, ChatConversationStatus.chatFlow);
      expect(controller.state.flowMessage, 'Choose an option.');
      expect(controller.state.options.map((option) => option.label), [
        'View details',
        'Continue',
      ]);
      expect(controller.state.messages.map((message) => message.text), [
        'Choose an option.',
        'View details',
      ]);
      expect(controller.state.messages.first.flowOptions, options);
      expect(controller.state.isSubmittingOption, isFalse);
    });

    test('replaces the optimistic message with the persisted server message',
        () async {
      final persisted = _message(
        id: '73',
        text: 'Persisted message',
        role: 'customer',
        time: '2026-10-07T01:00:00.000Z',
      );
      final repository = _FakeChatRepository(
        _conversation(ChatConversationStatus.open),
        onSendMessage: (_) async => persisted,
      );
      final controller = await _controller(repository);

      expect(await controller.sendText('  Hello  '), isTrue);
      expect(repository.sendCount, 1);
      expect(repository.lastText, 'Hello');
      expect(repository.lastConversationId, '12');
      expect(repository.lastClientMessageId, isNotEmpty);
      expect(controller.state.messages, hasLength(1));
      expect(controller.state.messages.single.id, '73');
      expect(controller.state.messages.single.text, 'Persisted message');
      expect(controller.state.messages.single.isMine, isTrue);
      expect(controller.state.messages.single.sentAt, persisted.createdAt);
      expect(controller.state.messages.single.status, ChatMessageStatus.sent);
      expect(controller.state.isSendingMessage, isFalse);
    });

    test('keeps sending state cleared when a reload finishes after sending',
        () async {
      final preflight = Completer<ChatConversationModel>();
      final reload = Completer<ChatConversationModel>();
      final pendingMessage = Completer<ChatMessageModel>();
      final repository = _FakeChatRepository(
        _conversation(ChatConversationStatus.open),
        onSendMessage: (_) => pendingMessage.future,
      );
      final controller = await _controller(repository);
      var fetchCount = 0;
      repository.onFetchCurrent = () {
        fetchCount++;
        if (fetchCount == 1) return preflight.future;
        return reload.future;
      };

      final sending = controller.sendText('Hello');
      expect(controller.state.isSendingMessage, isTrue);
      preflight.complete(_conversation(ChatConversationStatus.open));
      await Future<void>.delayed(Duration.zero);
      expect(repository.sendCount, 1);

      final reloading = controller.loadCurrentConversation();
      expect(controller.state.isSendingMessage, isTrue);

      pendingMessage.complete(_message(
        id: '75',
        text: 'Hello',
        role: 'customer',
        time: '2026-10-07T01:00:00.000Z',
      ));
      expect(await sending, isTrue);
      expect(controller.state.isSendingMessage, isFalse);
      expect(controller.state.messages, hasLength(1));
      expect(controller.state.messages.single.id, '75');
      expect(controller.state.messages.single.status, ChatMessageStatus.sent);

      reload.complete(_conversation(ChatConversationStatus.open));
      await reloading;
      expect(controller.state.isSendingMessage, isFalse);
    });

    test('keeps a local sending bubble when reloaded mid-send', () async {
      final preflight = Completer<ChatConversationModel>();
      final pendingMessage = Completer<ChatMessageModel>();
      final repository = _FakeChatRepository(
        _conversation(ChatConversationStatus.open),
        onSendMessage: (_) => pendingMessage.future,
      );
      final controller = await _controller(repository);
      var fetchCount = 0;
      repository.onFetchCurrent = () {
        if (fetchCount++ == 0) return preflight.future;
        return Future.value(_conversation(ChatConversationStatus.open));
      };

      final sending = controller.sendText('Hello');
      preflight.complete(_conversation(ChatConversationStatus.open));
      await Future<void>.delayed(Duration.zero);
      expect(repository.sendCount, 1);
      expect(
          controller.state.messages.single.status, ChatMessageStatus.sending);

      await controller.loadCurrentConversation();

      expect(controller.state.messages, hasLength(1));
      expect(controller.state.messages.single.id, startsWith('local-'));
      expect(
          controller.state.messages.single.status, ChatMessageStatus.sending);

      pendingMessage.complete(_message(
        id: '77',
        text: 'Hello',
        role: 'customer',
        time: '2026-10-07T01:00:00.000Z',
      ));
      expect(await sending, isTrue);
      expect(controller.state.messages, hasLength(1));
      expect(controller.state.messages.single.id, '77');
      expect(controller.state.messages.single.status, ChatMessageStatus.sent);
    });

    test('clears sending state when preflight returns 404', () async {
      final repository = _FakeChatRepository(
        _conversation(ChatConversationStatus.open),
      );
      final controller = await _controller(repository);
      var fetchCount = 0;
      repository.onFetchCurrent = () async {
        if (fetchCount++ == 0) {
          throw const ApiException(
            ApiFailure.unknown,
            statusCode: 404,
          );
        }
        return _conversation(ChatConversationStatus.open);
      };

      expect(await controller.sendText('Hello'), isFalse);
      expect(fetchCount, 2);
      expect(repository.sendCount, 0);
      expect(controller.state.isSendingMessage, isFalse);
      expect(controller.state.messages, isEmpty);
    });

    test('clears sending state when send reports a closed conversation',
        () async {
      final repository = _FakeChatRepository(
        _conversation(ChatConversationStatus.open),
        onSendMessage: (_) async {
          throw const ApiException(
            ApiFailure.unknown,
            responseData: {'status': 'closed'},
          );
        },
      );
      final controller = await _controller(repository);
      var fetchCount = 0;
      repository.onFetchCurrent = () async {
        return fetchCount++ == 0
            ? _conversation(ChatConversationStatus.open)
            : _conversation(ChatConversationStatus.closed);
      };

      expect(await controller.sendText('Hello'), isFalse);
      expect(controller.state.isClosed, isTrue);
      expect(controller.state.isSendingMessage, isFalse);
      expect(controller.state.messages, isEmpty);
    });

    test('resets sending after unexpected failure and retries with same ID',
        () async {
      var sendAttempt = 0;
      final repository = _FakeChatRepository(
        _conversation(ChatConversationStatus.open),
        onSendMessage: (text) async {
          if (sendAttempt++ == 0) {
            throw StateError('unexpected transport failure');
          }
          return _message(
            id: '76',
            text: text,
            role: 'customer',
            time: '2026-10-07T01:00:00.000Z',
          );
        },
      );
      final controller = await _controller(repository);

      expect(await controller.sendText('Hello'), isFalse);
      final failedClientMessageId = repository.lastClientMessageId;
      expect(controller.state.isSendingMessage, isFalse);
      expect(controller.state.errorMessage, 'api.unknown');
      expect(controller.state.messages, hasLength(1));
      expect(
        controller.state.messages.single.status,
        ChatMessageStatus.failed,
      );

      expect(
        await controller.sendText(
          'Hello',
          retryMessageId: controller.state.messages.single.id,
        ),
        isTrue,
      );
      expect(repository.lastClientMessageId, failedClientMessageId);
      expect(controller.state.isSendingMessage, isFalse);
      expect(controller.state.messages, hasLength(1));
      expect(controller.state.messages.single.status, ChatMessageStatus.sent);
    });

    test('allows consecutive sends and clears state after each', () async {
      var messageId = 0;
      final repository = _FakeChatRepository(
        _conversation(ChatConversationStatus.open),
        onSendMessage: (text) async => _message(
          id: '${++messageId}',
          text: text,
          role: 'customer',
          time: '2026-10-07T01:00:00.000Z',
        ),
      );
      final controller = await _controller(repository);

      expect(await controller.sendText('First'), isTrue);
      expect(controller.state.isSendingMessage, isFalse);
      expect(await controller.sendText('Second'), isTrue);
      expect(controller.state.isSendingMessage, isFalse);
      expect(repository.sendCount, 2);
      expect(controller.state.messages.map((message) => message.text), [
        'First',
        'Second',
      ]);
    });

    test('sends the selected reply ID and retains its preview', () async {
      SharedPreferences.setMockInitialValues({
        LocalPrefs.sessionUserIdKey: 'reply-user',
      });
      final preferences = await SharedPreferences.getInstance();
      final repository = _FakeChatRepository(
        _conversation(ChatConversationStatus.open),
        onSendMessage: (text) async => _message(
          id: '78',
          text: text,
          role: 'customer',
          time: '2026-10-07T01:00:00.000Z',
        ),
      );
      final controller = SupportChatController(
        repository,
        _FakeRealtimeClient(),
        userId: 'reply-user',
        preferences: preferences,
      );
      addTearDown(controller.dispose);
      await controller.loadCurrentConversation();
      final replyTarget = ChatMessage(
        id: '42',
        text: 'Previous question',
        isMine: false,
        senderType: 'agent',
        sentAt: DateTime.parse('2026-10-07T00:59:00.000Z'),
      );

      expect(
        await controller.sendText(
          'My reply',
          replyToMessage: replyTarget,
        ),
        isTrue,
      );
      expect(repository.lastReplyToMessageId, '42');
      expect(controller.state.messages.single.replyToMessageId, '42');
      expect(controller.state.messages.single.replyToText, 'Previous question');
      expect(controller.state.messages.single.replyToSenderType, 'agent');
      expect(
        controller.state.messages.single.replyToCreatedAt,
        replyTarget.sentAt,
      );
      await Future<void>.delayed(Duration.zero);
      final cachedMessages = ChatTranscriptCache(
        preferences,
        ownerId: 'reply-user',
      ).read()!['messages'] as List;
      expect(
        (cachedMessages.single as Map)['replyToCreatedAt'],
        '2026-10-07T00:59:00.000Z',
      );
    });

    test('does not cache sending or failed local messages', () async {
      SharedPreferences.setMockInitialValues({
        LocalPrefs.sessionUserIdKey: 'cache-user',
      });
      final preferences = await SharedPreferences.getInstance();
      final pendingMessage = Completer<ChatMessageModel>();
      final repository = _FakeChatRepository(
        _conversation(ChatConversationStatus.open),
        onSendMessage: (_) => pendingMessage.future,
      );
      final controller = SupportChatController(
        repository,
        _FakeRealtimeClient(),
        userId: 'cache-user',
        preferences: preferences,
      );
      addTearDown(controller.dispose);
      await controller.loadCurrentConversation();
      final cache = ChatTranscriptCache(
        preferences,
        ownerId: 'cache-user',
      );

      final sending = controller.sendText('Hello');
      await Future<void>.delayed(Duration.zero);
      var cachedMessages = cache.read()!['messages'] as List;
      expect(
        cachedMessages.whereType<Map>().any(
              (message) => '${message['id']}'.startsWith('local-'),
            ),
        isFalse,
      );

      pendingMessage.completeError(const ApiException(ApiFailure.offline));
      expect(await sending, isFalse);
      await Future<void>.delayed(Duration.zero);
      cachedMessages = cache.read()!['messages'] as List;
      expect(
        cachedMessages.whereType<Map>().any(
              (message) => '${message['id']}'.startsWith('local-'),
            ),
        isFalse,
      );
    });

    test('marks the optimistic message failed after an API send failure',
        () async {
      final realtime = _FakeRealtimeClient();
      final repository = _FakeChatRepository(
        _conversation(ChatConversationStatus.open),
        onSendMessage: (_) async {
          throw const ApiException(ApiFailure.offline);
        },
      );
      final controller = await _controller(repository, realtime: realtime);

      expect(await controller.sendText('Hello'), isFalse);
      expect(controller.state.messages, hasLength(1));
      expect(controller.state.messages.single.id, startsWith('local-'));
      expect(
        controller.state.messages.single.status,
        ChatMessageStatus.failed,
      );
      expect(controller.state.errorMessage, 'api.offline');
      expect(controller.state.isSendingMessage, isFalse);

      realtime.addMessage(ChatMessageModel(
        id: 'later',
        text: 'Later',
        role: 'agent',
        conversationId: '12',
        createdAt: DateTime.now().add(const Duration(minutes: 1)),
      ));
      expect(
        controller.state.messages.map((message) => message.status),
        [ChatMessageStatus.sent, ChatMessageStatus.failed],
      );
    });

    test('sends an image without requiring message text', () async {
      final repository = _FakeChatRepository(
        _conversation(ChatConversationStatus.open),
        onSendMessage: (_) async => ChatMessageModel(
          id: '1',
          text: '',
          role: 'customer',
          createdAt: DateTime.parse('2026-10-07T01:00:00.000Z'),
          attachmentUrl: 'https://api.example.test/storage/photo.png',
        ),
      );
      final controller = await _controller(repository);
      final imageBytes = Uint8List.fromList([1, 2, 3]);

      expect(
        await controller.sendText(
          '',
          imageBytes: imageBytes,
          imageFileName: 'photo.png',
        ),
        isTrue,
      );
      expect(repository.lastText, '');
      expect(repository.lastImageBytes, same(imageBytes));
      expect(repository.lastImageFileName, 'photo.png');
      expect(controller.state.messages.single.text, isEmpty);
      expect(controller.state.messages.single.imageBytes, [imageBytes]);
      expect(
        controller.state.messages.single.imageUrl,
        'https://api.example.test/storage/photo.png',
      );
    });

    test('does not send an empty message', () async {
      final repository = _FakeChatRepository(
        _conversation(ChatConversationStatus.open),
      );
      final controller = await _controller(repository);

      expect(await controller.sendText(' \n '), isFalse);
      expect(repository.sendCount, 0);
      expect(controller.state.messages, isEmpty);
    });

    test('disables sending outside OPEN state', () async {
      for (final status in [
        ChatConversationStatus.chatFlow,
        ChatConversationStatus.waiting,
        ChatConversationStatus.closed,
        ChatConversationStatus.unknown,
      ]) {
        final repository = _FakeChatRepository(_conversation(status));
        final controller = await _controller(repository);

        expect(await controller.sendText('Hello'), isFalse, reason: '$status');
        expect(repository.sendCount, 0, reason: '$status');
      }
    });

    test('shows a sending state and rejects a concurrent duplicate', () async {
      final pending = Completer<ChatMessageModel>();
      final repository = _FakeChatRepository(
        _conversation(ChatConversationStatus.open),
        onSendMessage: (_) => pending.future,
      );
      final controller = await _controller(repository);

      final sending = controller.sendText('Hello');
      expect(controller.state.isSendingMessage, isTrue);
      expect(controller.state.composerEnabled, isFalse);
      expect(controller.state.messages, hasLength(1));
      expect(controller.state.messages.single.id, startsWith('local-'));
      expect(
        controller.state.messages.single.status,
        ChatMessageStatus.sending,
      );
      expect(await controller.sendText('Hello'), isFalse);
      expect(repository.sendCount, 1);

      pending.complete(_message(
        id: '74',
        text: 'Hello',
        role: 'customer',
        time: '2026-10-07T01:00:00.000Z',
      ));
      expect(await sending, isTrue);
      expect(controller.state.isSendingMessage, isFalse);
    });

    test('keeps sending messages last until the send resolves', () async {
      final pending = Completer<ChatMessageModel>();
      final realtime = _FakeRealtimeClient();
      final repository = _FakeChatRepository(
        _conversation(ChatConversationStatus.open),
        onSendMessage: (_) => pending.future,
      );
      final controller = await _controller(repository, realtime: realtime);

      final sending = controller.sendText('First');
      realtime.addEvent(const ChatRealtimeConversationEvent(
        conversationId: '12',
        status: ChatConversationStatus.open,
        canSendMessage: true,
        canSelectOption: false,
        isClosed: false,
        canStartNewConversation: false,
      ));

      expect(controller.state.isSendingMessage, isTrue);
      expect(await controller.sendText('Second'), isFalse);
      expect(repository.sendCount, 1);

      final laterTime = DateTime.now().add(const Duration(minutes: 1));
      realtime.addMessage(ChatMessageModel(
        id: 'later',
        text: 'Later',
        role: 'agent',
        conversationId: '12',
        createdAt: laterTime,
      ));
      expect(
        controller.state.messages.map((message) => message.text),
        ['Later', 'First'],
      );
      expect(
        controller.state.messages.last.status,
        ChatMessageStatus.sending,
      );

      pending.complete(ChatMessageModel(
        id: 'first',
        text: 'First',
        role: 'customer',
        conversationId: '12',
        createdAt: laterTime.subtract(const Duration(minutes: 1)),
      ));
      expect(await sending, isTrue);
      expect(
        controller.state.messages.map((message) => message.text),
        ['First', 'Later'],
      );
      expect(
        controller.state.messages.every(
          (message) => message.status == ChatMessageStatus.sent,
        ),
        isTrue,
      );
    });

    test('ignores repeated server message IDs when refreshing history',
        () async {
      final conversation = _conversation(
        ChatConversationStatus.open,
        messages: [
          _message(
            id: '8',
            text: 'First',
            role: 'customer',
            time: '2026-10-07T01:00:00.000Z',
          ),
          _message(
            id: '8',
            text: 'Duplicate',
            role: 'customer',
            time: '2026-10-07T01:00:00.000Z',
          ),
          _message(
            id: '9',
            text: 'Next',
            role: 'agent',
            time: '2026-10-07T01:01:00.000Z',
          ),
        ],
      );
      final repository = _FakeChatRepository(conversation);
      final controller = await _controller(repository);

      await controller.loadCurrentConversation();

      expect(
          controller.state.messages.map((message) => message.id), ['8', '9']);
      expect(controller.state.messages.first.text, 'First');
    });

    test('appends realtime messages and ignores duplicate server IDs',
        () async {
      final realtime = _FakeRealtimeClient();
      final controller = await _controller(
        _FakeChatRepository(_conversation(ChatConversationStatus.open)),
        realtime: realtime,
      );

      realtime.addMessage(_message(
        id: '100',
        text: 'Admin response',
        role: 'agent',
        time: '2026-10-07T01:00:00.000Z',
      ));
      realtime.addMessage(_message(
        id: '100',
        text: 'Duplicate',
        role: 'agent',
        time: '2026-10-07T01:00:00.000Z',
      ));

      expect(controller.state.messages, hasLength(1));
      expect(controller.state.messages.single.text, 'Admin response');
      expect(controller.state.messages.single.isMine, isFalse);
    });

    test('broadcasts and displays typing only for the active staff chat',
        () async {
      final realtime = _FakeRealtimeClient();
      final repository = _FakeChatRepository(
        const ChatConversationModel(
          id: '12',
          status: ChatConversationStatus.open,
          message: null,
          channel: ChatChannel.staff,
          canSendMessage: true,
        ),
      );
      final controller = SupportChatController(
        repository,
        realtime,
        userId: 'test-user',
        channel: ChatChannel.staff,
      );
      addTearDown(controller.dispose);
      await controller.loadCurrentConversation();

      await controller.broadcastTyping();
      await controller.broadcastTyping();
      expect(realtime.broadcastTypingConversationIds, ['12']);

      realtime.addEvent(
        const ChatRealtimeTypingEvent(conversationId: 'other'),
      );
      expect(controller.state.isOtherTyping, isFalse);
      realtime.addEvent(
        const ChatRealtimeTypingEvent(conversationId: '12'),
      );
      expect(controller.state.isOtherTyping, isTrue);
    });

    test('applies status events only to the active conversation', () async {
      final repository = _FakeChatRepository(
        _conversation(
          ChatConversationStatus.waiting,
          options: const [ChatFlowOption(id: '1', label: 'Old option')],
        ),
      );
      final realtime = _FakeRealtimeClient();
      final controller = await _controller(repository, realtime: realtime);

      realtime.addEvent(const ChatRealtimeConversationEvent(
        conversationId: 'another-conversation',
        status: ChatConversationStatus.open,
      ));
      realtime.addEvent(const ChatRealtimeConversationEvent(
        conversationId: '12',
        status: ChatConversationStatus.closed,
        canSendMessage: false,
        canSelectOption: false,
        isClosed: true,
        canStartNewConversation: true,
      ));

      expect(controller.state.status, ChatConversationStatus.closed);
      expect(controller.state.canSelectOption, isFalse);
      expect(controller.state.canStartNewConversation, isTrue);
    });

    test('refreshes capabilities when a realtime status event omits them',
        () async {
      final repository = _FakeChatRepository(
        _conversation(ChatConversationStatus.waiting),
      );
      final realtime = _FakeRealtimeClient();
      final controller = await _controller(repository, realtime: realtime);

      realtime.addEvent(const ChatRealtimeConversationEvent(
        conversationId: '12',
        status: ChatConversationStatus.closed,
      ));
      await Future<void>.delayed(Duration.zero);

      expect(repository.lastRefreshConversationId, '12');
      expect(controller.state.status, ChatConversationStatus.waiting);
      expect(controller.state.isClosed, isFalse);
    });

    test('increments reconnect revision after a dropped connection recovers',
        () async {
      final repository =
          _FakeChatRepository(_conversation(ChatConversationStatus.open));
      final realtime = _FakeRealtimeClient();
      final controller = await _controller(repository, realtime: realtime);

      realtime.addConnectionState(ChatRealtimeConnectionState.connected);
      realtime.addConnectionState(ChatRealtimeConnectionState.disconnected);
      realtime.addConnectionState(ChatRealtimeConnectionState.connected);

      expect(controller.state.realtimeReconnectRevision, 1);
    });

    test('refreshes the transcript and options after a stale option response',
        () async {
      final repository = _FakeChatRepository(
        _conversation(ChatConversationStatus.chatFlow),
      );
      repository.onSelectOption = (_) async {
        throw const ApiException(
          ApiFailure.unknown,
          responseData: {'code': 'stale_chat_option'},
        );
      };
      repository.onFetchCurrent = () async => _conversation(
            ChatConversationStatus.chatFlow,
            messages: [
              _message(
                id: '3',
                text: 'Latest step',
                role: 'system',
                time: '2026-10-07T01:00:00.000Z',
              ),
            ],
          );
      final controller = await _controller(repository);

      await controller.selectOption('4');

      expect(repository.lastRefreshConversationId, '12');
      expect(controller.state.messages.single.text, 'Latest step');
      expect(controller.state.errorMessage, 'support.option_expired');
    });

    test('refreshes and shows CLOSED when Laravel rejects a closed chat',
        () async {
      final repository = _FakeChatRepository(
        _conversation(ChatConversationStatus.open),
      );
      final controller = await _controller(repository);
      repository.current = _conversation(ChatConversationStatus.closed);

      expect(await controller.sendText('Hello'), isFalse);
      expect(repository.lastRefreshConversationId, '12');
      expect(controller.state.isClosed, isTrue);
      expect(controller.state.messages, isEmpty);
      expect(controller.state.isSendingMessage, isFalse);
    });
  });
}

Future<ApiException> _sendFailure(Dio dio) async {
  try {
    await ChatRepository(dio).sendMessage(
      conversationId: '12',
      text: 'Hello',
      clientMessageId: 'client-1',
    );
  } on ApiException catch (error) {
    return error;
  }
  throw StateError('Expected the Laravel request to fail.');
}

Future<void> _pumpChatPage(
    WidgetTester tester, SupportChatController controller,
    {String? conversationId}) async {
  await tester.pumpWidget(
    EasyLocalization(
      supportedLocales: const [Locale('en')],
      path: 'assets/translations',
      fallbackLocale: const Locale('en'),
      assetLoader: const _TestTranslationLoader(),
      child: Builder(
        builder: (context) => ProviderScope(
          overrides: [
            supportChatControllerProvider(ChatChannel.staff)
                .overrideWith((ref) => controller),
            supportConversationsControllerProvider.overrideWith(
              (ref) => SupportConversationsController(
                _FakeChatRepository(
                  _conversation(ChatConversationStatus.unknown),
                ),
                userId: 'test-user',
              ),
            ),
            profileRepositoryProvider
                .overrideWithValue(_TestProfileRepository()),
          ],
          child: MaterialApp(
            locale: context.locale,
            supportedLocales: context.supportedLocales,
            localizationsDelegates: context.localizationDelegates,
            home: SupportChatPage(
              chatType: SupportChatType.staff,
              conversationId: conversationId,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
  await tester.pump();
  await tester.pumpAndSettle(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 500));
  await pumpUntilFound(tester, find.byType(SupportChatPage));
}

class _TestProfileRepository extends ProfileRepository {
  _TestProfileRepository() : super(Dio(), SecureStorage());

  @override
  Future<UserProfileModel?> readCachedProfile() async => null;

  @override
  Future<UserProfileModel> fetchProfile() async => const UserProfileModel(
        id: '',
        fullName: '',
        phone: '',
        accountNumber: '',
        username: '',
      );
}

class _TestTranslationLoader extends AssetLoader {
  const _TestTranslationLoader();

  @override
  Future<Map<String, dynamic>?> load(String path, Locale locale) async {
    final file = File('$path/${locale.languageCode}.json');
    return Map<String, dynamic>.from(
      jsonDecode(file.readAsStringSync()) as Map,
    );
  }
}

ChatConversationModel _conversation(
  ChatConversationStatus status, {
  String? message,
  List<ChatMessageModel> messages = const [],
  List<ChatFlowOption> options = const [],
}) {
  return ChatConversationModel(
    id: '12',
    status: status,
    message: message,
    messages: messages,
    options: options,
    canSendMessage: status == ChatConversationStatus.open,
    canSelectOption: status == ChatConversationStatus.chatFlow,
    isClosedFlag: status == ChatConversationStatus.closed,
    canStartNewConversation: status == ChatConversationStatus.closed,
  );
}

ChatMessageModel _message({
  required String id,
  required String text,
  required String role,
  required String time,
  String conversationId = '12',
  List<ChatFlowOption> flowOptions = const [],
}) {
  return ChatMessageModel(
    id: id,
    text: text,
    role: role,
    createdAt: DateTime.parse(time),
    conversationId: conversationId,
    flowOptions: flowOptions,
  );
}

Future<SupportChatController> _controller(
  _FakeChatRepository repository, {
  _FakeRealtimeClient? realtime,
}) async {
  final controller = SupportChatController(
    repository,
    realtime ?? _FakeRealtimeClient(),
    userId: 'test-user',
  );
  addTearDown(controller.dispose);
  await controller.loadCurrentConversation();
  await Future<void>.delayed(Duration.zero);
  return controller;
}

class _FakeChatRepository extends ChatRepository {
  _FakeChatRepository(
    this.current, {
    this.onSendMessage,
  }) : super(Dio());

  ChatConversationModel current;
  final Future<ChatMessageModel> Function(String text)? onSendMessage;
  Future<void> Function(String conversationId)? onCloseConversation;
  Future<ChatConversationModel> Function()? onStartConversation;
  Future<ChatConversationModel> Function(String optionId)? onSelectOption;
  Future<ChatConversationModel> Function()? onFetchCurrent;
  Future<ChatConversationModel> Function(
    String conversationId,
    String language,
  )? onNavigateToMainMenu;
  ChatFlowOptionAction? selectAction = ChatFlowOptionAction.goToStep;

  int sendCount = 0;
  int fetchCount = 0;
  int markReadCount = 0;
  int closeCount = 0;
  int startCount = 0;
  int selectCount = 0;
  int navigateCount = 0;
  String? lastStartChannel;
  String? lastRefreshChannel;
  String? lastText;
  Uint8List? lastImageBytes;
  String? lastImageFileName;
  String? lastCloseConversationId;
  String? lastConversationId;
  String? lastClientMessageId;
  String? lastReplyToMessageId;
  String? lastReadConversationId;
  String? lastReadMessageId;
  final List<String> markReadRequests = [];
  String? lastRefreshConversationId;
  String? lastOptionConversationId;
  String? lastOptionId;
  String? lastNavigateConversationId;
  String? lastNavigateLanguage;
  String? selectUrl;

  @override
  Future<ChatConversationModel> fetchCurrentConversation({
    String? conversationId,
    String language = 'en',
    ChatChannel channel = ChatChannel.bot,
    int limit = 30,
    int? beforeId,
  }) async {
    fetchCount++;
    lastRefreshConversationId = conversationId;
    lastRefreshChannel = channel.name;
    if (onFetchCurrent != null) {
      return onFetchCurrent!();
    }
    return current;
  }

  @override
  Future<void> markMessagesRead({
    required String conversationId,
    required String lastReadMessageId,
  }) async {
    markReadCount++;
    lastReadConversationId = conversationId;
    this.lastReadMessageId = lastReadMessageId;
    markReadRequests.add('$conversationId:$lastReadMessageId');
  }

  @override
  Future<ChatConversationModel> startConversation({
    String language = 'en',
    ChatChannel channel = ChatChannel.bot,
  }) async {
    startCount++;
    lastStartChannel = channel.name;
    if (onStartConversation != null) {
      return onStartConversation!();
    }
    return ChatConversationModel(
      id: '100',
      status: ChatConversationStatus.chatFlow,
      message: 'Welcome to Support!',
      channel: channel,
      canSelectOption: true,
      messages: [
        ChatMessageModel(
          id: '101',
          conversationId: '100',
          text: 'Welcome to Support!',
          role: 'system',
          channel: channel,
          createdAt: DateTime.parse('2026-10-07T01:00:00.000Z'),
        ),
      ],
      options: [
        const ChatFlowOption(id: '1', label: 'Personal'),
        const ChatFlowOption(id: '2', label: 'Business'),
      ],
    );
  }

  @override
  Future<ChatOptionSelectionResult> selectOption({
    required String conversationId,
    required String optionId,
    String language = 'en',
  }) async {
    selectCount++;
    lastOptionConversationId = conversationId;
    lastOptionId = optionId;
    final selectedConversation = onSelectOption != null
        ? await onSelectOption!(optionId)
        : ChatConversationModel(
            id: '100',
            status: ChatConversationStatus.chatFlow,
            message: 'Selected: $optionId',
            options: const [ChatFlowOption(id: '3', label: 'More options')],
          );
    return ChatOptionSelectionResult(
      conversation: selectedConversation,
      action: selectAction,
      url: selectUrl,
    );
  }

  @override
  Future<ChatConversationModel> navigateToMainMenu({
    required String conversationId,
    String language = 'en',
  }) async {
    navigateCount++;
    lastNavigateConversationId = conversationId;
    lastNavigateLanguage = language;
    return onNavigateToMainMenu?.call(conversationId, language) ?? current;
  }

  @override
  Future<ChatMessageModel> sendMessage({
    required String conversationId,
    required String text,
    required String clientMessageId,
    Uint8List? imageBytes,
    String? imageFileName,
    String? replyToMessageId,
  }) async {
    sendCount++;
    lastConversationId = conversationId;
    lastText = text;
    lastClientMessageId = clientMessageId;
    lastImageBytes = imageBytes;
    lastImageFileName = imageFileName;
    lastReplyToMessageId = replyToMessageId;
    return onSendMessage?.call(text) ??
        _message(
          id: '1',
          text: text,
          role: 'customer',
          time: '2026-10-07T01:00:00.000Z',
        );
  }

  @override
  Future<void> closeConversation({
    required String conversationId,
  }) async {
    closeCount++;
    lastCloseConversationId = conversationId;
    await onCloseConversation?.call(conversationId);
  }
}

class _FakeRealtimeClient implements ChatRealtimeClient {
  final StreamController<ChatRealtimeEvent> _events =
      StreamController<ChatRealtimeEvent>.broadcast(sync: true);
  final StreamController<ChatRealtimeConnectionState> _connectionStates =
      StreamController<ChatRealtimeConnectionState>.broadcast(sync: true);

  @override
  Stream<ChatRealtimeEvent> get events => _events.stream;

  @override
  Stream<ChatRealtimeConnectionState> get connectionStates =>
      _connectionStates.stream;

  Future<void> Function(String conversationId)? onSubscribeConversation;
  Future<void> Function(String conversationId)? onUnsubscribeConversation;
  final List<String> broadcastTypingConversationIds = [];
  Future<void> Function(String userId)? onSubscribeUser;
  final List<String> subscribedUserIds = [];
  final List<String> unsubscribedUserIds = [];
  final List<String> unsubscribedConversationIds = [];

  @override
  Future<void> subscribeUser(String userId) async {
    subscribedUserIds.add(userId);
    await onSubscribeUser?.call(userId);
  }

  @override
  Future<void> unsubscribeUser(String userId) async {
    unsubscribedUserIds.add(userId);
  }

  @override
  Future<void> subscribeConversation(String conversationId) async {
    await onSubscribeConversation?.call(conversationId);
  }

  @override
  Future<void> unsubscribeConversation(String conversationId) async {
    unsubscribedConversationIds.add(conversationId);
    await onUnsubscribeConversation?.call(conversationId);
  }

  @override
  Future<bool> broadcastTyping(String conversationId) async {
    broadcastTypingConversationIds.add(conversationId);
    return true;
  }

  void addMessage(ChatMessageModel message) {
    _events.add(ChatRealtimeMessageEvent(message));
  }

  void addEvent(ChatRealtimeEvent event) {
    _events.add(event);
  }

  void addConnectionState(ChatRealtimeConnectionState state) {
    _connectionStates.add(state);
  }
}

Dio _dio(ResponseBody Function(RequestOptions options) respond) {
  final dio = Dio(BaseOptions(baseUrl: 'https://api.example.test/api'));
  dio.httpClientAdapter = _ResponseAdapter(respond);
  return dio;
}

ResponseBody _jsonResponse(int statusCode, String body) {
  return ResponseBody.fromString(
    body,
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

class _ResponseAdapter implements HttpClientAdapter {
  _ResponseAdapter(this.respond);

  final ResponseBody Function(RequestOptions options) respond;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return respond(options);
  }

  @override
  void close({bool force = false}) {}
}
