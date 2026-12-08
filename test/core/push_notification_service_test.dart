import 'package:cg_net_mobile/core/push/push_notification_service.dart';
import 'package:cg_net_mobile/core/router/route_names/route_names.dart';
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
      RouteNames.inboxList,
    );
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
