import 'package:cg_net_mobile/core/push/notification_open.dart';
import 'package:cg_net_mobile/core/router/route_names/route_names.dart';
import 'package:cg_net_mobile/models/user_model/user_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('pay bill and package notifications open history', () {
    expect(notificationOpensHistory('bill_payment'), isTrue);
    expect(notificationOpensHistory('package_order'), isTrue);
    expect(notificationOpenRoute('bill_payment'), RouteNames.history);
    expect(notificationOpenRoute('package_order'), RouteNames.history);
  });

  test('other notifications open inbox', () {
    expect(notificationOpensHistory('announcement'), isFalse);
    expect(notificationOpensHistory('promotion'), isFalse);
    expect(notificationOpensHistory(null), isFalse);
    expect(notificationOpenRoute('announcement'), RouteNames.inboxList);
    expect(notificationOpenRoute(null), RouteNames.inboxList);
  });

  test('generic backend push notifications preserve the current screen', () {
    expect(
      notificationOpenTarget(notificationType: 'admin_push'),
      isNull,
    );
  });

  test('campaign push categories are identified for inbox refresh', () {
    for (final category in ['announcement', 'system', 'promotion']) {
      expect(
        isInboxCampaignNotification({
          'type': 'user_notification',
          'category': category,
        }),
        isTrue,
      );
    }

    expect(
      isInboxCampaignNotification({
        'type': 'chat_conversation',
        'category': 'system',
      }),
      isFalse,
    );
    expect(
      isInboxCampaignNotification({
        'type': 'user_notification',
        'category': 'account',
      }),
      isFalse,
    );
  });

  test('suppresses a notification for the chat currently open', () {
    expect(
      isNotificationForActiveChat(
        currentUri: Uri.parse('/support/chat/42?channel=staff'),
        conversationId: '42',
        channel: 'staff',
      ),
      isTrue,
    );
    expect(
      isNotificationForActiveChat(
        currentUri: Uri.parse('/support/chat/42?channel=staff'),
        conversationId: '43',
        channel: 'staff',
      ),
      isFalse,
    );
    expect(
      isNotificationForActiveChat(
        currentUri: Uri.parse('/support/chat/42?channel=staff'),
        conversationId: '42',
        channel: 'bot',
      ),
      isFalse,
    );
  });

  test('matches a new chat route by channel', () {
    expect(
      isNotificationForActiveChat(
        currentUri: Uri.parse('/support/chat?channel=staff'),
        conversationId: '42',
        channel: 'staff',
      ),
      isTrue,
    );
    expect(
      isNotificationForActiveChat(
        currentUri: Uri.parse('/support/chat?channel=staff'),
        conversationId: '42',
        channel: 'bot',
      ),
      isFalse,
    );
    expect(
      isNotificationForActiveChat(
        currentUri: Uri.parse('/support?channel=staff'),
        conversationId: '42',
        channel: 'staff',
      ),
      isFalse,
    );
  });

  test('announcement, system, and promotion pushes open their detail', () {
    for (final category in ['announcement', 'system']) {
      final target = notificationOpenTarget(
        actionType: 'announcement',
        actionId: '42',
        category: category,
      )!;
      expect(target.routeName, RouteNames.inboxDetail);
      expect(target.backRouteName, RouteNames.inboxList);
      expect(
        target.pathParameters,
        {'id': 'campaign-announcement-42'},
      );
    }

    final promotion = notificationOpenTarget(
      actionType: 'promotion',
      actionId: '77',
      category: 'promotion',
    )!;
    expect(promotion.routeName, RouteNames.inboxDetail);
    expect(promotion.backRouteName, RouteNames.inboxList);
    expect(promotion.pathParameters, {'id': 'campaign-promotion-77'});
  });

  test('inbox campaign action id survives parsing and cache serialization', () {
    final message = InboxMessageModel.fromJson({
      'id': 5,
      'title': 'System notice',
      'body': 'Maintenance tonight',
      'category': 'system',
      'action_type': 'announcement',
      'action_id': '42',
      'created_at': '2026-12-18T03:00:00Z',
    });

    expect(message.actionId, '42');
    expect(message.copyWith(isRead: true).actionId, '42');
    expect(InboxMessageModel.fromJson(message.toJson()).actionId, '42');
  });

  test('chat notification opens its conversation and channel', () {
    final target = notificationOpenTarget(
      notificationType: 'chat_conversation',
      actionType: 'chat_message',
      conversationId: 'conversation-42',
      channel: 'staff',
    )!;

    expect(target.routeName, RouteNames.supportChat);
    expect(target.backRouteName, RouteNames.supportConversations);
    expect(target.pathParameters, {'conversationId': 'conversation-42'});
    expect(target.queryParameters, {'channel': 'staff'});
  });

  test('chat notification without valid routing data falls back to inbox', () {
    expect(
      notificationOpenTarget(
        notificationType: 'chat_conversation',
        actionType: 'chat_message',
        conversationId: 'conversation-42',
      )!
          .routeName,
      RouteNames.inboxList,
    );
    expect(
      notificationOpenTarget(
        notificationType: 'chat_conversation',
        actionType: 'chat_message',
        conversationId: 'conversation-42',
        channel: 'unknown',
      )!
          .routeName,
      RouteNames.inboxList,
    );
  });
}
