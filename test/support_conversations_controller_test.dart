import 'dart:convert';

import 'package:cg_net_mobile/data/chat/chat_realtime_service.dart';
import 'package:cg_net_mobile/pages/support/support_chat/support_conversations_controller.dart';
import 'package:cg_net_mobile/data/chat/chat_repository.dart';
import 'package:cg_net_mobile/pages/support/support_chat/support_conversation_tile.dart';
import 'package:cg_net_mobile/pages/support/support_chat/support_conversations_page.dart';
import 'package:cg_net_mobile/core/storage/local_prefs/local_prefs.dart';
import 'package:cg_net_mobile/core/session/session_user_id.dart';
import 'package:cg_net_mobile/core/theme/app_colors/app_colors.dart';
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
          ChatMessageModel(
            id: '4',
            text: 'Already read',
            role: 'agent',
            isRead: true,
            readAt: DateTime.parse('2026-12-08T02:01:00Z'),
          ),
          const ChatMessageModel(
            id: '7',
            text: 'Read flag set',
            role: 'agent',
            isRead: true,
          ),
          ChatMessageModel(
            id: '8',
            text: 'Receipt timestamp set',
            role: 'agent',
            readAt: DateTime.parse('2026-12-08T02:02:00Z'),
          ),
          const ChatMessageModel(
            id: '5',
            text: 'Customer message',
            role: 'customer',
          ),
          const ChatMessageModel(
            id: '6',
            text: 'System message',
            role: 'system',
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
    expect(controller.state.lastMessages[SupportChatType.bot]?.text,
        'Latest bot reply');
    expect(controller.state.lastMessages[SupportChatType.staff]?.text,
        'Staff reply');
    expect(controller.state.unreadCounts, {
      SupportChatType.bot: 0,
      SupportChatType.staff: 1,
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

  test('marks viewed messages as read but keeps later messages unread',
      () async {
    final repository = _FakeChatRepository({
      ChatChannel.bot: const ChatConversationModel(
        id: 'bot-1',
        status: ChatConversationStatus.chatFlow,
        message: null,
        messages: [
          ChatMessageModel(id: 'bot-reply-1', text: 'Reply', role: 'system'),
        ],
      ),
      ChatChannel.staff: const ChatConversationModel(
        id: 'staff-1',
        status: ChatConversationStatus.open,
        message: null,
        messages: [
          ChatMessageModel(id: 'staff-reply-1', text: 'Reply', role: 'agent'),
        ],
      ),
    });
    final controller = SupportConversationsController(
      repository,
      userId: 'user-1',
    );
    addTearDown(controller.dispose);

    await controller.loadLastMessageTimes();
    expect(controller.state.unreadCounts[SupportChatType.staff], 1);

    controller.markViewed(SupportChatType.staff);
    expect(controller.state.unreadCounts[SupportChatType.staff], 0);

    await controller.loadLastMessageTimes();
    expect(controller.state.unreadCounts[SupportChatType.staff], 0);
    controller.clearActive(SupportChatType.staff);

    repository.conversations[ChatChannel.staff] = const ChatConversationModel(
      id: 'staff-1',
      status: ChatConversationStatus.open,
      message: null,
      messages: [
        ChatMessageModel(id: 'staff-reply-1', text: 'Reply', role: 'agent'),
        ChatMessageModel(id: 'staff-reply-2', text: 'New reply', role: 'agent'),
      ],
    );
    await controller.loadLastMessageTimes();
    expect(controller.state.unreadCounts[SupportChatType.staff], 1);
  });

  test('keeps a push-opened chat viewed when an unread refresh is in flight',
      () async {
    final repository = _FakeChatRepository({
      ChatChannel.bot: const ChatConversationModel(
        id: 'bot-1',
        status: ChatConversationStatus.chatFlow,
        message: null,
        messages: [],
      ),
      ChatChannel.staff: const ChatConversationModel(
        id: 'staff-1',
        status: ChatConversationStatus.open,
        message: null,
        messages: [
          ChatMessageModel(id: 'staff-reply-1', text: 'Reply', role: 'agent'),
        ],
      ),
    });
    final controller = SupportConversationsController(
      repository,
      userId: 'user-1',
    );
    addTearDown(controller.dispose);

    controller.markViewed(SupportChatType.staff);
    await controller.loadLastMessageTimes();

    expect(controller.state.unreadCounts[SupportChatType.staff], 0);
    controller.clearActive(SupportChatType.staff);
    await controller.loadLastMessageTimes();
    expect(controller.state.unreadCounts[SupportChatType.staff], 0);
  });

  testWidgets(
      'renders sender prefixes, truncates previews, and uses message time',
      (tester) async {
    const longUserMessage =
        'This is a user message that is intentionally much longer than sixty characters in the conversation preview';
    final lastMessageAt = DateTime.now().toUtc();
    final myanmarTime = lastMessageAt.add(
      const Duration(hours: 6, minutes: 30),
    );
    final expectedUserPreview =
        'You: ${String.fromCharCodes(longUserMessage.runes.take(60)).trimRight()}...';

    await tester.pumpWidget(
      EasyLocalization(
        supportedLocales: const [Locale('en')],
        path: 'assets/translations',
        fallbackLocale: const Locale('en'),
        child: Builder(
          builder: (context) => MaterialApp(
            locale: context.locale,
            supportedLocales: context.supportedLocales,
            localizationsDelegates: context.localizationDelegates,
            home: Scaffold(
              body: Column(
                children: [
                  SupportConversationTile(
                    conversation: SupportConversationItem(
                      type: SupportChatType.staff,
                      title: 'support.staff_chat_title',
                      preview: 'support.staff_chat_description',
                      lastMessage: const ChatMessageModel(
                        id: 'user-message',
                        text: longUserMessage,
                        role: 'customer',
                      ),
                      lastMessageAt: lastMessageAt,
                    ),
                    onTap: () {},
                  ),
                  SupportConversationTile(
                    conversation: SupportConversationItem(
                      type: SupportChatType.staff,
                      title: 'support.staff_chat_title',
                      preview: 'support.staff_chat_description',
                      lastMessage: const ChatMessageModel(
                        id: 'staff-message',
                        text: 'We can help with that.',
                        role: 'agent',
                      ),
                      lastMessageAt: lastMessageAt,
                    ),
                    onTap: () {},
                  ),
                  SupportConversationTile(
                    conversation: SupportConversationItem(
                      type: SupportChatType.staff,
                      title: 'support.staff_chat_title',
                      preview: 'support.staff_chat_description',
                      lastMessage: const ChatMessageModel(
                        id: 'yesterday-message',
                        text: 'Yesterday message',
                        role: 'agent',
                      ),
                      lastMessageAt: DateTime.now()
                          .toUtc()
                          .subtract(const Duration(days: 1)),
                    ),
                    onTap: () {},
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await pumpUntilFound(tester, find.text(expectedUserPreview));

    expect(find.text(expectedUserPreview), findsOneWidget);
    expect(find.text('Staff: We can help with that.'), findsOneWidget);
    expect(find.text('Yesterday'), findsOneWidget);
    expect(
        find.text(DateFormat('h:mm a').format(myanmarTime)), findsNWidgets(2));
  });

  testWidgets(
    'shows a compact search field and right-aligned message time',
    (tester) async {
      SharedPreferences.setMockInitialValues({});

      final unreadMessageTime = DateTime.now().toUtc().subtract(
            const Duration(days: 2),
          );

      const longUserMessage =
          'This is a user message that is intentionally much longer than sixty characters in the conversation preview';

      // Prepare SharedPreferences.
      final preferences = await SharedPreferences.getInstance();

      await preferences.setString(
        LocalPrefs.sessionUserIdKey,
        'user-1',
      );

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

      // Prepare fake repository.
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
            ChatMessageModel(
              id: 'bot-user-message',
              text: longUserMessage,
              role: 'customer',
              createdAt: DateTime.utc(2026, 12, 8, 4, 45),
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
            ChatMessageModel(
              id: '101',
              text: 'Unread staff message',
              role: 'agent',
              createdAt: unreadMessageTime,
            ),
          ],
        ),
      });

      // Create and keep the provider container alive.
      final container = ProviderContainer(
        overrides: [
          chatRepositoryProvider.overrideWithValue(repository),
          chatRealtimeClientProvider.overrideWithValue(
            _FakeChatRealtimeClient(),
          ),
          sharedPreferencesProvider.overrideWithValue(preferences),
          currentUserIdProvider.overrideWith((ref) => 'user-1'),
        ],
      );

      final subscription = container.listen(
        supportConversationsControllerProvider,
        (_, __) {},
        fireImmediately: true,
      );

      addTearDown(() {
        subscription.close();
        container.dispose();
      });

      // Load conversation data before mounting the page.
      await container
          .read(supportConversationsControllerProvider.notifier)
          .loadLastMessageTimes();

      final loadedState = container.read(
        supportConversationsControllerProvider,
      );

      // Verify controller data.
      expect(
        loadedState.lastMessages[SupportChatType.staff]?.text,
        'Unread staff message',
      );

      expect(
        loadedState.lastMessages[SupportChatType.bot]?.text,
        longUserMessage,
      );

      expect(
        loadedState.unreadCounts[SupportChatType.staff],
        1,
      );

      // Mount the page using the same provider container.
      await tester.pumpWidget(
        EasyLocalization(
          supportedLocales: const [Locale('en'), Locale('my')],
          path: 'assets/translations',
          fallbackLocale: const Locale('en'),
          startLocale: const Locale('en'),
          saveLocale: false,
          assetLoader: const _SupportConversationAssetLoader(),
          child: Builder(
            builder: (context) => UncontrolledProviderScope(
              container: container,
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
      await pumpUntilFound(
        tester,
        find.byType(SupportConversationsPage),
      );
      await pumpUntilFound(
        tester,
        find.text('Staff: Unread staff message'),
      );

      expect(
        find.byType(SupportConversationsPage),
        findsOneWidget,
      );

      // --------------------------------------------------
      // Staff conversation assertions.
      // --------------------------------------------------

      final myanmarTime = unreadMessageTime.add(
        const Duration(hours: 6, minutes: 30),
      );

      final messageTime = DateFormat('yyyy-MM-dd').format(myanmarTime);

      final staffPreviewFinder = find.text(
        'Staff: Unread staff message',
      );

      // Scroll until the staff conversation is built.
      await tester.scrollUntilVisible(
        staffPreviewFinder,
        200,
        scrollable: find.byType(Scrollable).first,
      );

      expect(
        staffPreviewFinder,
        findsOneWidget,
      );

      final staffTileFinder = find.ancestor(
        of: staffPreviewFinder,
        matching: find.byType(SupportConversationTile),
      );

      expect(
        staffTileFinder,
        findsOneWidget,
      );

      final timeFinder = find.descendant(
        of: staffTileFinder,
        matching: find.text(messageTime),
      );

      expect(
        timeFinder,
        findsOneWidget,
      );

      // Search field height.
      expect(
        tester.getSize(find.byType(TextField)).height,
        40,
      );

      // Message time should be right-aligned.
      final tileRect = tester.getRect(staffTileFinder);
      final timeRect = tester.getRect(timeFinder);

      expect(
        timeRect.center.dx,
        greaterThan(tileRect.center.dx),
      );

      // Staff title.
      expect(
        find.descendant(
          of: staffTileFinder,
          matching: find.text('support.staff_chat_title'.tr()),
        ),
        findsOneWidget,
      );

      // Unread count.
      final unreadCountFinder = find.descendant(
        of: staffTileFinder,
        matching: find.text('1'),
      );

      expect(
        unreadCountFinder,
        findsOneWidget,
      );

      expect(
        tester.widget<Text>(unreadCountFinder).style?.color,
        AppColors.onPrimary,
      );

      // Unread badge should appear below the timestamp.
      expect(
        tester.getTopLeft(unreadCountFinder).dy,
        greaterThan(
          tester.getBottomLeft(timeFinder).dy,
        ),
      );

      // --------------------------------------------------
      // Bot conversation assertions.
      // --------------------------------------------------

      final expectedBotPreview =
          'You: ${longUserMessage.substring(0, 60).trimRight()}...';

      final botPreviewFinder = find.text(
        expectedBotPreview,
      );

      // Scroll until the bot conversation is built.
      await tester.scrollUntilVisible(
        botPreviewFinder,
        200,
        scrollable: find.byType(Scrollable).first,
      );

      expect(
        botPreviewFinder,
        findsOneWidget,
      );

      final botTileFinder = find.ancestor(
        of: botPreviewFinder,
        matching: find.byType(SupportConversationTile),
      );

      expect(
        botTileFinder,
        findsOneWidget,
      );

      expect(
        find.descendant(
          of: botTileFinder,
          matching: find.text(expectedBotPreview),
        ),
        findsOneWidget,
      );

      // --------------------------------------------------
      // Myanmar localization assertions.
      // --------------------------------------------------

      final pageContext = tester.element(
        find.byType(SupportConversationsPage),
      );

      await tester.runAsync(
        () => pageContext.setLocale(const Locale('my')),
      );

      container.read(appLocaleProvider.notifier).state = 'my';

      await pumpUntilFound(
        tester,
        find.text('စကားဝိုင်းများ'),
      );

      expect(
        find.text('စကားဝိုင်းများ'),
        findsOneWidget,
      );

      expect(
        find.text('ချတ်ဘော့'),
        findsOneWidget,
      );

      expect(
        find.text('ဝန်ထမ်းနှင့် စကားပြောရန်'),
        findsOneWidget,
      );
    },
  );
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
    int limit = 30,
    int? beforeId,
  }) async {
    requestedChannels.add(channel);
    return conversations[channel]!;
  }
}

class _FakeChatRealtimeClient implements ChatRealtimeClient {
  @override
  Stream<ChatRealtimeEvent> get events => const Stream.empty();

  @override
  Stream<ChatRealtimeConnectionState> get connectionStates =>
      const Stream.empty();

  @override
  Future<void> subscribeUser(String userId) async {}

  @override
  Future<void> unsubscribeUser(String userId) async {}

  @override
  Future<void> subscribeConversation(String conversationId) async {}

  @override
  Future<void> unsubscribeConversation(String conversationId) async {}

  @override
  Future<bool> broadcastTyping(String conversationId) async => false;
}

class _SupportConversationAssetLoader extends AssetLoader {
  const _SupportConversationAssetLoader();

  @override
  Future<Map<String, dynamic>?> load(String path, Locale locale) async {
    if (locale.languageCode == 'my') {
      return const {
        'common': {
          'search': 'ရှာဖွေမည်',
          'filter_all': 'အားလုံး',
        },
        'support': {
          'chat_list_title': 'စကားဝိုင်းများ',
          'bot_chat_title': 'ချတ်ဘော့',
          'staff_chat_title': 'ဝန်ထမ်းနှင့် စကားပြောရန်',
          'bot_chat_description':
              'အလိုအလျောက် စကားပြောစနစ်မှတစ်ဆင့် အကူအညီရယူပါ။',
          'staff_chat_description':
              'ဝန်ဆောင်မှုအကူအညီများအတွက် ဝန်ထမ်းများထံ တိုက်ရိုက်ဆက်သွယ်မေးမြန်းနိုင်ပါသည်။',
          'filter_bot': 'ဘော့',
          'filter_staff': 'ဝန်ထမ်း',
          'staff_sender': 'ဝန်ထမ်း',
          'you': 'သင်',
        },
        'history': {'yesterday': 'မနေ့က'},
      };
    }

    return const {
      'common': {
        'search': 'Search',
        'filter_all': 'All',
      },
      'support': {
        'chat_list_title': 'Conversations',
        'bot_chat_title': 'Chat Bot',
        'staff_chat_title': 'Staff Chat',
        'bot_chat_description': 'Get help through the automated chat flow.',
        'staff_chat_description':
            'Chat with our support team for assistance with your services and inquiries.',
        'filter_bot': 'Bot',
        'filter_staff': 'Staff',
        'staff_sender': 'Staff',
        'you': 'You',
      },
      'history': {'yesterday': 'Yesterday'},
    };
  }
}
