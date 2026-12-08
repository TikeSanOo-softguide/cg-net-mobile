import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/push/device_token_repository.dart';
import '../../pages/inbox/inbox_list/inbox_unread_count.dart';
import '../network/auth_interceptor/auth_interceptor.dart';
import '../network/session_clock.dart';
import '../router/app_router/app_router.dart';
import '../router/route_names/route_names.dart';
import '../storage/secure_storage/secure_storage.dart';
import 'in_app_notice.dart';
import 'notification_open.dart';

class PushNotificationService {
  PushNotificationService(this._ref);

  final Ref _ref;
  final _localNotifications = FlutterLocalNotificationsPlugin();
  final _subscriptions = <StreamSubscription<dynamic>>[];
  bool _started = false;
  bool _sessionBootstrapCompleted = false;
  String? _pendingOpenRoute;

  /// Must match `default_notification_channel_id` in AndroidManifest.xml.
  static const _channel = AndroidNotificationChannel(
    'cg_net_default',
    'CG-NET',
    description: 'Announcements, promotions and account updates',
    importance: Importance.high,
  );

  /// Firebase stays optional so platforms without a Firebase config file
  /// (iOS, web) still boot.
  static Future<bool> initializeFirebase() async {
    try {
      await Firebase.initializeApp();
      return true;
    } catch (error) {
      debugPrint('[push] Firebase unavailable: $error');
      return false;
    }
  }

  Future<void> start() async {
    if (_started || Firebase.apps.isEmpty) return;
    _started = true;

    // Only used to register the Android channel for background pushes;
    // foreground pushes are drawn by GlassNotificationHost.
    await _localNotifications.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
    await _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(_channel);

    final messaging = FirebaseMessaging.instance;
    await messaging.requestPermission();

    _subscriptions
      ..add(FirebaseMessaging.onMessage.listen(_showForeground))
      ..add(FirebaseMessaging.onMessageOpenedApp.listen(openFromMessage))
      ..add(messaging.onTokenRefresh.listen(_register));

    final initial = await messaging.getInitialMessage();
    if (initial != null) openFromMessage(initial);
  }

  /// Enables authenticated push and inbox calls after session validation.
  void activateAuthenticatedSession() {
    _ref.read(sessionClockProvider).authenticate();
    unawaited(syncToken());
    unawaited(_ref.read(inboxUnreadCountProvider.notifier).refresh());
  }

  String? completeSessionBootstrap({required bool authenticated}) {
    _sessionBootstrapCompleted = true;
    if (!authenticated) {
      _pendingOpenRoute = null;
      return null;
    }

    final route = _pendingOpenRoute;
    _pendingOpenRoute = null;
    return route;
  }

  /// Sends the current FCM token to the backend when the user is signed in.
  Future<void> syncToken() async {
    if (Firebase.apps.isEmpty ||
        !_ref.read(sessionClockProvider).authenticated) {
      return;
    }
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) await _register(token);
    } catch (error) {
      debugPrint('[push] token sync failed: $error');
    }
  }

  /// Call before clearing the auth token; the endpoint requires auth.
  Future<void> unregister() async {
    if (Firebase.apps.isEmpty) return;
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) {
        await _ref.read(deviceTokenRepositoryProvider).remove(token);
      }
    } catch (error) {
      debugPrint('[push] token removal failed: $error');
    }
  }

  Future<void> _register(String token) async {
    if (!_ref.read(sessionClockProvider).authenticated ||
        !await _ref.read(secureStorageProvider).hasToken()) {
      return;
    }
    try {
      await _ref.read(deviceTokenRepositoryProvider).register(token);
    } catch (error) {
      debugPrint('[push] token register failed: $error');
    }
  }

  void _showForeground(RemoteMessage message) {
    final language = _ref.read(languageCodeProvider)();
    final title = message.data['title_$language'] as String? ??
        message.notification?.title;
    if (title == null || title.isEmpty) return;
    final body = message.notification?.body;
    final now = DateTime.now();
    final unreadCount = int.tryParse(message.data['unread_count'] ?? '');
    if (unreadCount != null) {
      _ref.read(inboxUnreadCountProvider.notifier).setCount(unreadCount);
    }

    _ref.read(inAppNoticeProvider.notifier).state = InAppNotice(
      id: message.messageId ?? '${now.microsecondsSinceEpoch}',
      title: title,
      // The backend repeats the English title as the body.
      body: body == null || body == message.data['title_en'] ? null : body,
      receivedAt: now,
      actionType: message.data['action_type'] as String?,
    );
  }

  void openFromMessage(RemoteMessage message) {
    openNotification(actionType: message.data['action_type'] as String?);
  }

  void openInbox() => openNotification();

  void openNotification({String? actionType}) {
    final route = notificationOpenRoute(actionType);
    if (!_sessionBootstrapCompleted) {
      _pendingOpenRoute = route;
      return;
    }

    final router = _ref.read(appRouterProvider);
    if (_ref.read(sessionClockProvider).authenticated) {
      router.goNamed(route);
    } else {
      router.go(RoutePaths.login);
    }
  }

  void dispose() {
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
  }
}

final pushNotificationServiceProvider =
    Provider<PushNotificationService>((ref) {
  final service = PushNotificationService(ref);
  ref.onDispose(service.dispose);
  return service;
});
