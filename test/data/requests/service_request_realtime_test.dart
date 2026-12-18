import 'package:cg_net_mobile/core/network/session_clock.dart';
import 'package:cg_net_mobile/core/session/session_user_id.dart';
import 'package:cg_net_mobile/data/chat/chat_realtime_service.dart';
import 'package:cg_net_mobile/data/requests/service_request_realtime.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('user channel subscription waits for validated session', () async {
    final realtime = _FakeChatRealtimeClient();
    final container = ProviderContainer(
      overrides: [
        currentUserIdProvider.overrideWith((ref) => '32'),
        chatRealtimeClientProvider.overrideWithValue(realtime),
      ],
    );
    addTearDown(container.dispose);
    final subscription = container.listen(
      serviceRequestRealtimeProvider,
      (_, __) {},
    );
    addTearDown(subscription.close);

    expect(realtime.subscribedUsers, isEmpty);

    container.read(sessionClockProvider).authenticate();
    await Future<void>.delayed(Duration.zero);

    expect(realtime.subscribedUsers, ['32']);

    container.read(sessionClockProvider).clearAuthentication();
    await Future<void>.delayed(Duration.zero);

    expect(realtime.unsubscribedUsers, ['32']);
  });
}

class _FakeChatRealtimeClient implements ChatRealtimeClient {
  final subscribedUsers = <String>[];
  final unsubscribedUsers = <String>[];

  @override
  Stream<ChatRealtimeEvent> get events => const Stream.empty();

  @override
  Stream<ChatRealtimeConnectionState> get connectionStates =>
      const Stream.empty();

  @override
  Future<void> subscribeUser(String userId) async {
    subscribedUsers.add(userId);
  }

  @override
  Future<void> unsubscribeUser(String userId) async {
    unsubscribedUsers.add(userId);
  }

  @override
  Future<void> subscribeConversation(String conversationId) async {}

  @override
  Future<void> unsubscribeConversation(String conversationId) async {}

  @override
  Future<bool> broadcastTyping(String conversationId) async => true;
}
