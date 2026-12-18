import 'package:flutter_riverpod/flutter_riverpod.dart';

class InAppNotice {
  const InAppNotice({
    required this.id,
    required this.title,
    this.body,
    required this.receivedAt,
    this.notificationType,
    this.actionType,
    this.actionId,
    this.category,
    this.conversationId,
    this.channel,
  });

  final String id;
  final String title;
  final String? body;
  final DateTime receivedAt;
  final String? notificationType;
  final String? actionType;
  final String? actionId;
  final String? category;
  final String? conversationId;
  final String? channel;
}

/// The banner currently shown while the app is in the foreground.
final inAppNoticeProvider = StateProvider<InAppNotice?>((ref) => null);
