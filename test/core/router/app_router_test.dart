import 'package:cg_net_mobile/core/router/app_router/app_router.dart';
import 'package:cg_net_mobile/core/router/route_names/route_names.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('inbox detail route has a unique name and resolves to the inbox path',
      () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final router = container.read(appRouterProvider);

    expect(
      router.namedLocation(
        RouteNames.inboxDetail,
        pathParameters: {'id': 'campaign-announcement-42'},
      ),
      '/inbox/campaign-announcement-42',
    );
    expect(
      router.namedLocation(
        RouteNames.supportNewChat,
        queryParameters: {'channel': 'bot'},
      ),
      '/support/chat?channel=bot',
    );
    expect(
      router.namedLocation(
        RouteNames.supportChat,
        pathParameters: {'conversationId': 'conversation-42'},
        queryParameters: {'channel': 'staff'},
      ),
      '/support/chat/conversation-42?channel=staff',
    );
  });
}
