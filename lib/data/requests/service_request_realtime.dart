import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/session_clock.dart';
import '../../core/session/session_user_id.dart';
import '../../pages/requests/change_plan/change_plan_controller.dart';
import '../../pages/requests/change_wifi_password/change_wifi_password_controller.dart';
import '../../pages/requests/complaint/complaint_controller.dart';
import '../../pages/requests/installation_application/installation_application_controller.dart';
import '../../pages/requests/relocation/relocation_controller.dart';
import '../chat/chat_realtime_service.dart';

/// Keeps the signed-in user channel open so request status updates arrive
/// even when chat is not on screen.
final serviceRequestRealtimeProvider = Provider<void>((ref) {
  final authenticated = ref.watch(
    sessionClockProvider.select((session) => session.authenticated),
  );
  final userId = ref.watch(currentUserIdProvider);

  if (!authenticated || userId == null || userId.isEmpty) {
    return;
  }

  final realtime = ref.watch(chatRealtimeClientProvider);
  unawaited(realtime.subscribeUser(userId));
  final subscription = realtime.events.listen((event) {
    if (event is! ServiceRequestStatusRealtimeEvent) return;
    _apply(ref, event);
  });

  ref.onDispose(() {
    unawaited(subscription.cancel());
    unawaited(realtime.unsubscribeUser(userId));
  });
});

void _apply(Ref ref, ServiceRequestStatusRealtimeEvent event) {
  switch (event.type) {
    case 'relocation':
      ref
          .read(relocationControllerProvider.notifier)
          .applyRemoteStatus(event.id, event.status);
    case 'change_password':
      ref
          .read(changeWifiPasswordControllerProvider.notifier)
          .applyRemoteStatus(event.id, event.status);
    case 'change_plan':
      ref
          .read(changePlanControllerProvider.notifier)
          .applyRemoteStatus(event.id, event.status);
    case 'failure_report':
      ref
          .read(complaintControllerProvider.notifier)
          .applyRemoteStatus(event.id, event.status);
    case 'installation_application':
      ref
          .read(installationApplicationControllerProvider.notifier)
          .applyRemoteStatus(event.id, event.status);
  }
}
