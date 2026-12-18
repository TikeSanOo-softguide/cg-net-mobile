import 'package:cg_net_mobile/core/push/notification_open.dart';
import 'package:cg_net_mobile/core/push/push_notification_service.dart';
import 'package:cg_net_mobile/core/router/route_names/route_names.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('defers a notification Inbox navigation until session bootstrap', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final push = container.read(pushNotificationServiceProvider);

    push.openInbox();

    expect(
      push.completeSessionBootstrap(authenticated: true),
      isA<NotificationOpenTarget>().having(
        (target) => target.routeName,
        'routeName',
        RouteNames.inboxList,
      ),
    );
  });

  test('preserves chat target until session bootstrap completes', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final push = container.read(pushNotificationServiceProvider);

    push.openFromMessage(
      const RemoteMessage(
        data: {
          'action_type': 'chat_message',
          'conversation_id': 'conversation-42',
          'channel': 'staff',
        },
      ),
    );

    final target = push.completeSessionBootstrap(authenticated: true);
    expect(target?.routeName, RouteNames.supportChat);
    expect(target?.backRouteName, RouteNames.supportConversations);
    expect(target?.pathParameters, {'conversationId': 'conversation-42'});
    expect(target?.queryParameters, {'channel': 'staff'});
  });

  test('preserves campaign detail target until session bootstrap completes',
      () {
    TestWidgetsFlutterBinding.ensureInitialized();
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final push = container.read(pushNotificationServiceProvider);

    push.openFromMessage(
      const RemoteMessage(
        data: {
          'type': 'user_notification',
          'category': 'system',
          'action_type': 'announcement',
          'action_id': '42',
        },
      ),
    );

    final target = push.completeSessionBootstrap(authenticated: true);
    expect(target?.routeName, RouteNames.inboxDetail);
    expect(target?.backRouteName, RouteNames.inboxList);
    expect(target?.pathParameters, {'id': 'campaign-announcement-42'});
  });

  test('does not queue navigation for backend admin pushes', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final push = container.read(pushNotificationServiceProvider);

    push.openFromMessage(
      const RemoteMessage(data: {'type': 'admin_push'}),
    );

    final target = push.completeSessionBootstrap(authenticated: true);
    expect(target, isNull);
  });

  test('discards a notification Inbox navigation when signed out', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final push = container.read(pushNotificationServiceProvider);

    push.openInbox();

    expect(push.completeSessionBootstrap(authenticated: false), isNull);
    expect(push.completeSessionBootstrap(authenticated: true), isNull);
  });
}
