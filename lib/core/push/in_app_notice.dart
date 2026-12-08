import 'package:flutter_riverpod/flutter_riverpod.dart';

class InAppNotice {
  const InAppNotice({
    required this.id,
    required this.title,
    this.body,
    required this.receivedAt,
    this.actionType,
  });

  final String id;
  final String title;
  final String? body;
  final DateTime receivedAt;
  final String? actionType;
}

/// The banner currently shown while the app is in the foreground.
final inAppNoticeProvider = StateProvider<InAppNotice?>((ref) => null);
