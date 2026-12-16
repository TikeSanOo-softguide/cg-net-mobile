import 'dart:convert';

import 'package:cg_net_mobile/pages/support/support_chat/support_conversations_controller.dart';
import 'package:cg_net_mobile/data/chat/chat_repository.dart';
import 'package:cg_net_mobile/pages/support/support_chat/support_conversation_tile.dart';
import 'package:cg_net_mobile/pages/support/support_chat/support_conversations_page.dart';
import 'package:cg_net_mobile/core/storage/local_prefs/local_prefs.dart';
import 'package:cg_net_mobile/core/session/session_user_id.dart';
import 'package:cg_net_mobile/core/locale/app_locale_provider.dart';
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

  const conversations = [
    SupportConversationItem(
      type: SupportChatType.bot,
      title: 'Support Chat Bot',
      preview: 'Automated chat flow',
    ),
    SupportConversationItem(
      type: SupportChatType.staff,
      title: 'Staff chat',
      preview: 'Start a new conversation',
    ),
  ];
  const localizedSearchText = {
    SupportChatType.bot: 'Support Chat Bot Automated chat flow',
    SupportChatType.staff: 'Staff chat Start a new conversation',
  };

  test('filters bot and staff chat entries and searches their display text',
      () {
    const state = SupportConversationsState();

    expect(
      state
          .copyWith(filter: SupportConversationFilter.bot)
          .filterConversations(
            conversations,
            localizedSearchText: localizedSearchText,
          )
          .map((item) => item.type),
      const [SupportChatType.bot],
    );
    expect(
      state
          .copyWith(filter: SupportConversationFilter.staff)
          .filterConversations(
            conversations,
            localizedSearchText: localizedSearchText,
          )
          .map((item) => item.type),
      const [SupportChatType.staff],
    );
    expect(
      state
          .copyWith(searchQuery: 'AUTOMATED')
          .filterConversations(
            conversations,
            localizedSearchText: localizedSearchText,
          )
          .map((item) => item.type),
      const [SupportChatType.bot],
    );
  });

  test('loads latest message timestamps from each channel', () async {
    final botLatest = DateTime.parse('2026-12-08T01:00:00Z');
    final staffLatest = DateTime.parse('2026-12-08T02:00:00Z');
    final repository = _FakeChatRepository({
      ChatChannel.bot: ChatConversationModel(
        id: '1',
        status: ChatConversationStatus.chatFlow,
        message: null,
        messages: [
          ChatMessageModel(
            id: '2',
            text: 'Latest bot reply',
            role: 'system',
            createdAt: botLatest,
          ),
          ChatMessageModel(
            id: '1',
            text: 'Earlier bot reply',
            role: 'system',
            createdAt: botLatest.subtract(const Duration(minutes: 1)),
          ),
        ],
      ),
      ChatChannel.staff: ChatConversationModel(
        id: '2',
        status: ChatConversationStatus.open,
        message: null,
        messages: [
          ChatMessageModel(
            id: '3',
            text: 'Staff reply',
            role: 'agent',
            createdAt: staffLatest,
          ),
        ],
      ),
    });
    final controller = SupportConversationsController(
      repository,
      userId: 'user-1',
    );
    addTearDown(controller.dispose);

    await controller.loadLastMessageTimes();

    expect(repository.requestedChannels, containsAll(ChatChannel.values));
    expect(controller.state.lastMessageTimes, {
      SupportChatType.bot: botLatest,
      SupportChatType.staff: staffLatest,
    });
  });

  test('does not request chat history without a user ID', () async {
    final repository = _FakeChatRepository({});
    final controller = SupportConversationsController(
      repository,
      userId: null,
    );
    addTearDown(controller.dispose);

    await controller.loadLastMessageTimes();

    expect(repository.requestedChannels, isEmpty);
    expect(controller.state.lastMessageTimes, isEmpty);
  });

  testWidgets('shows a compact search field and right-aligned message time',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(LocalPrefs.sessionUserIdKey, 'user-1');
    await preferences.setString(
      '${LocalPrefs.staffChatCacheKey}:user-1',
      jsonEncode({
        'messages': [
          {
            'id': 'staff-introduction',
            'sentAt': '2026-12-08T02:15:00.000Z',
          },
        ],
      }),
    );
    final repository = _FakeChatRepository({
      ChatChannel.bot: ChatConversationModel(
        id: 'bot-1',
        status: ChatConversationStatus.chatFlow,
        message: null,
        channel: ChatChannel.bot,
        messages: [
          ChatMessageModel(
            id: 'bot-message',
            text: 'Recent message',
            role: 'system',
            createdAt: DateTime.utc(2026, 12, 8, 4, 30),
          ),
        ],
      ),
      ChatChannel.staff: ChatConversationModel(
        id: 'staff-1',
        status: ChatConversationStatus.waiting,
        message: null,
        channel: ChatChannel.staff,
        messages: [
          ChatMessageModel(
            id: 'staff-waiting',
            text: 'We will get back to you soon.',
            role: 'system',
            createdAt: DateTime.utc(2026, 12, 8, 3),
          ),
        ],
      ),
    });

    await tester.pumpWidget(
      EasyLocalization(
        supportedLocales: const [Locale('en'), Locale('my')],
        path: 'assets/translations',
        fallbackLocale: const Locale('en'),
        child: Builder(
          builder: (context) => ProviderScope(
            overrides: [
              chatRepositoryProvider.overrideWithValue(repository),
              sharedPreferencesProvider.overrideWithValue(preferences),
              currentUserIdProvider.overrideWith((ref) => 'user-1'),
            ],
            child: MaterialApp(
              locale: context.locale,
              supportedLocales: context.supportedLocales,
              localizationsDelegates: context.localizationDelegates,
              home: const SupportConversationsPage(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await pumpUntilFound(tester, find.byType(SupportConversationTile));

    final myanmarNow = DateTime.now().toUtc().add(
          const Duration(hours: 6, minutes: 30),
        );
    final currentTime = DateFormat('h:mm a').format(myanmarNow);
    final timeFinder = find.text(currentTime);
    final tileFinder = find.ancestor(
      of: timeFinder.first,
      matching: find.byType(SupportConversationTile),
    );
    final tileRect = tester.getRect(tileFinder.first);
    final timeRect = tester.getRect(timeFinder.first);
    expect(tester.getSize(find.byType(TextField)).height, 40);
    expect(timeRect.center.dx, greaterThan(tileRect.center.dx));

    final staffTileFinder = find.ancestor(
      of: find.text('Staff Chat'),
      matching: find.byType(SupportConversationTile),
    );
    expect(staffTileFinder, findsOneWidget);
    expect(
      find.descendant(
        of: staffTileFinder,
        matching: find.text('Staff Chat'),
      ),
      findsOneWidget,
    );

    final pageContext = tester.element(find.byType(SupportConversationsPage));
    final providerContainer = ProviderScope.containerOf(pageContext);
    await tester.runAsync(
      () => pageContext.setLocale(const Locale('my')),
    );
    providerContainer.read(appLocaleProvider.notifier).state = 'my';
    await tester.pumpAndSettle();

    expect(find.text('စကားဝိုင်းများ'), findsOneWidget);
    expect(find.text('ချတ်ဘော့'), findsOneWidget);
    expect(find.text('ဝန်ထမ်းနှင့် စကားပြောရန်'), findsOneWidget);
  });
}

class _FakeChatRepository extends ChatRepository {
  _FakeChatRepository(this.conversations) : super(Dio());

  final Map<ChatChannel, ChatConversationModel> conversations;
  final List<ChatChannel> requestedChannels = [];

  @override
  Future<ChatConversationModel> fetchCurrentConversation({
    String? conversationId,
    String language = 'en',
    ChatChannel channel = ChatChannel.bot,
  }) async {
    requestedChannels.add(channel);
    return conversations[channel]!;
  }
}
