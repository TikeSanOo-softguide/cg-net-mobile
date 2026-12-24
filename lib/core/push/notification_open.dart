import '../router/route_names/route_names.dart';

class NotificationOpenTarget {
  const NotificationOpenTarget({
    required this.routeName,
    this.backRouteName,
    this.pathParameters = const {},
    this.queryParameters = const {},
  });

  final String routeName;
  final String? backRouteName;
  final Map<String, String> pathParameters;
  final Map<String, String> queryParameters;
}

bool notificationOpensHistory(String? actionType) {
  return switch (actionType) {
    'bill_payment' || 'package_order' => true,
    _ => false,
  };
}

bool isInboxCampaignNotification(Map<String, dynamic> data) {
  const categories = {'announcement', 'system', 'promotion'};
  return data['type'] == 'user_notification' &&
      categories.contains(data['category']);
}

bool isNotificationForActiveChat({
  required Uri currentUri,
  String? conversationId,
  String? channel,
}) {
  final pathSegments = currentUri.pathSegments;
  final chatPathSegments = Uri.parse(RoutePaths.supportNewChat).pathSegments;
  if (pathSegments.length < chatPathSegments.length ||
      pathSegments.length > chatPathSegments.length + 1) {
    return false;
  }
  for (var index = 0; index < chatPathSegments.length; index++) {
    if (pathSegments[index] != chatPathSegments[index]) return false;
  }

  final activeConversationId =
      pathSegments.length == chatPathSegments.length ? null : pathSegments.last;
  final notificationConversationId = conversationId?.trim();
  if (activeConversationId != null &&
      (notificationConversationId == null ||
          notificationConversationId.isEmpty ||
          activeConversationId != notificationConversationId)) {
    return false;
  }

  final activeChannel = (currentUri.queryParameters['channel'] ??
          currentUri.queryParameters['type'] ??
          'bot')
      .trim()
      .toLowerCase();
  final notificationChannel = channel?.trim().toLowerCase();
  if (notificationChannel != null &&
      notificationChannel.isNotEmpty &&
      notificationChannel != activeChannel) {
    return false;
  }

  return activeConversationId != null ||
      (notificationChannel != null && notificationChannel.isNotEmpty);
}

String? campaignDetailId({
  String? actionType,
  String? actionId,
  String? category,
}) {
  final id = actionId?.trim();
  if (id == null || id.isEmpty) return null;

  if (actionType == 'announcement' &&
      (category == 'announcement' || category == 'system')) {
    return 'campaign-announcement-$id';
  }
  if (actionType == 'promotion' && category == 'promotion') {
    return 'campaign-promotion-$id';
  }
  return null;
}

NotificationOpenTarget? notificationOpenTarget({
  String? notificationType,
  String? actionType,
  String? actionId,
  String? category,
  String? conversationId,
  String? channel,
}) {
  if (notificationType == 'admin_push') return null;

  final id = conversationId?.trim();
  final normalizedChannel = switch (channel?.trim().toLowerCase()) {
    'bot' => 'bot',
    'staff' => 'staff',
    _ => null,
  };
  if (id != null && id.isNotEmpty && normalizedChannel != null) {
    return NotificationOpenTarget(
      routeName: RouteNames.supportChat,
      backRouteName: RouteNames.supportConversations,
      pathParameters: {'conversationId': id},
      queryParameters: {'channel': normalizedChannel},
    );
  }

  final detailId = campaignDetailId(
    actionType: actionType,
    actionId: actionId,
    category: category,
  );
  if (detailId != null) {
    return NotificationOpenTarget(
      routeName: RouteNames.inboxDetail,
      backRouteName: RouteNames.inboxList,
      pathParameters: {'id': detailId},
    );
  }

  return NotificationOpenTarget(
    routeName: notificationOpensHistory(actionType)
        ? RouteNames.history
        : RouteNames.inboxList,
  );
}

String? notificationOpenRoute(String? actionType) {
  return notificationOpenTarget(actionType: actionType)?.routeName;
}
