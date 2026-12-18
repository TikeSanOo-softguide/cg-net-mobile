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
