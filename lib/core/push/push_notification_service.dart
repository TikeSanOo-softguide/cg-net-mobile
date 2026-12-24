import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../data/push/device_token_repository.dart';
import '../../pages/inbox/inbox_list/inbox_list_controller.dart';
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
  NotificationOpenTarget? _pendingOpenTarget;

  /// Must match `default_notification_channel_id` in AndroidManifest.xml
  /// and backend `FcmPush::ANDROID_CHANNEL_ID`. System default sound for all pushes.
  static const _channel = AndroidNotificationChannel(
    'cg_net_default',
    'CG-NET',
    description: 'Announcements, promotions and account updates',
    importance: Importance.high,
    playSound: true,
    enableVibration: true,
  );

  /// Sound while the app is open — default importance so it does not peek
  /// over the glass banner.
  static const _inAppSoundChannel = AndroidNotificationChannel(
    'cg_net_in_app',
    'In-app alerts',
    description: 'Plays the default sound when a notice is shown in the app',
    importance: Importance.defaultImportance,
    playSound: true,
    enableVibration: true,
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
    final messaging = FirebaseMessaging.instance;

    await _localNotifications.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (response) {
        _openLocalNotification(response.payload);
      },
    );
    await _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(_channel);

    // Listen before anything else that could fail.
    _subscriptions
      ..add(FirebaseMessaging.onMessage.listen(_showForeground))
      ..add(FirebaseMessaging.onMessageOpenedApp.listen(openFromMessage))
      ..add(messaging.onTokenRefresh.listen(_register));

    final settings = await messaging.requestPermission();
    debugPrint('[push] permission=${settings.authorizationStatus}');

    final initial = await messaging.getInitialMessage();
    if (initial != null) openFromMessage(initial);

    final localLaunch =
        await _localNotifications.getNotificationAppLaunchDetails();
    if (localLaunch?.didNotificationLaunchApp == true) {
      _openLocalNotification(localLaunch?.notificationResponse?.payload);
    }
  }

  /// Enables authenticated push and inbox calls after session validation.
  void activateAuthenticatedSession() {
    _ref.read(sessionClockProvider).authenticate();
    unawaited(syncToken());
    unawaited(_ref.read(inboxUnreadCountProvider.notifier).refresh());
  }

  NotificationOpenTarget? completeSessionBootstrap({
    required bool authenticated,
  }) {
    _sessionBootstrapCompleted = true;
    if (!authenticated) {
      _pendingOpenTarget = null;
      return null;
    }

    final target = _pendingOpenTarget;
    _pendingOpenTarget = null;
    return target;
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
  debugPrint('[push] received data=${message.data}');
  if (isInboxCampaignNotification(message.data)) {
    _ref.invalidate(inboxListControllerProvider);
  }

  final unreadCount = int.tryParse('${message.data['unread_count']}');
  if (unreadCount != null) {
    _ref.read(inboxUnreadCountProvider.notifier).setCount(unreadCount);
  }

  final config =
      _ref.read(appRouterProvider).routerDelegate.currentConfiguration;
  final last = config.isEmpty ? null : config.last;
  final currentUri =
      last is ImperativeRouteMatch ? last.matches.uri : config.uri;

  // The only case that stays quiet: the chat already on screen.
  if (isNotificationForActiveChat(
    currentUri: currentUri,
    conversationId: _dataString(
      message.data['conversation_id'] ?? message.data['conversationId'],
    ),
    channel: _dataString(message.data['channel']),
  )) {
    debugPrint('[push] suppressed, chat is open: $currentUri');
    return;
  }

  final language = _ref.read(languageCodeProvider)();
  final title = _localizedText(message.data, 'title', language) ??
      message.notification?.title;
  if (title == null || title.isEmpty) {
    debugPrint('[push] skipped, message has no title');
    return;
  }
  final body = _localizedText(message.data, 'body', language) ??
      message.notification?.body;

  unawaited(_showLocalNotification(message, title, body));
}

Future<void> _showLocalNotification(
  RemoteMessage message,
  String title,
  String? body,
) async {
  try {
    await _localNotifications.show(
      id: DateTime.now().microsecondsSinceEpoch.remainder(0x7fffffff),
      title: title,
      // The backend repeats the English title as the body.
      body: body == message.data['title_en'] ? null : body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _channel.id,
          _channel.name,
          channelDescription: _channel.description,
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: const DarwinNotificationDetails(
          presentBanner: true,
          presentList: true,
          presentSound: true,
        ),
      ),
      payload: jsonEncode({
        'type': message.data['type'],
        'action_type': message.data['action_type'],
        'action_id': message.data['action_id'],
        'category': message.data['category'],
        'conversation_id':
            message.data['conversation_id'] ?? message.data['conversationId'],
        'channel': message.data['channel'],
      }),
    );
  } catch (error) {
    debugPrint('[push] notification display failed: $error');
  }
}

  Future<void> _showCampaignNotification(
    RemoteMessage message,
    String title,
    String? body,
  ) async {
    final now = DateTime.now();
    try {
      await _localNotifications.show(
        id: now.microsecondsSinceEpoch.remainder(0x7fffffff),
        title: title,
        body: body,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'cg_net_default',
            'CG-NET',
            channelDescription: 'Announcements, promotions and account updates',
            importance: Importance.high,
            priority: Priority.high,
            playSound: true,
            enableVibration: true,
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBanner: true,
            presentList: true,
            presentSound: true,
          ),
        ),
        payload: jsonEncode({
          'type': message.data['type'],
          'action_type': message.data['action_type'],
          'action_id': message.data['action_id'],
          'category': message.data['category'],
        }),
      );
    } catch (error) {
      debugPrint('[push] campaign notification display failed: $error');
      _showInAppNotice(message, title, body, now);
    }
  }

  void _showInAppNotice(
    RemoteMessage message,
    String title,
    String? body,
    DateTime now,
  ) {
    _ref.read(inAppNoticeProvider.notifier).state = InAppNotice(
      id: message.messageId ?? '${now.microsecondsSinceEpoch}',
      title: title,
      // The backend repeats the English title as the body.
      body: body == null || body == message.data['title_en'] ? null : body,
      receivedAt: now,
      notificationType: _dataString(message.data['type']),
      actionType: _dataString(message.data['action_type']),
      actionId: _dataString(message.data['action_id']),
      category: _dataString(message.data['category']),
      conversationId: _dataString(
        message.data['conversation_id'] ?? message.data['conversationId'],
      ),
      channel: _dataString(message.data['channel']),
    );
    unawaited(_playForegroundSound());
  }

  String? _localizedText(
    Map<String, dynamic> data,
    String field,
    String language,
  ) {
    for (final value in [
      data['${field}_$language'],
      data['${field}_en'],
      data[field],
    ]) {
      if (value is String && value.trim().isNotEmpty) return value;
    }
    return null;
  }

  Future<void> _playForegroundSound() async {
    const id = 71001;
    try {
      await _localNotifications.show(
        id: id,
        title: ' ',
        body: ' ',
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'cg_net_in_app',
            'In-app alerts',
            channelDescription:
                'Plays the default sound when a notice is shown in the app',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
            playSound: true,
            enableVibration: true,
            channelShowBadge: false,
            timeoutAfter: 1500,
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: false,
            presentBanner: false,
            presentList: false,
            presentSound: true,
            presentBadge: false,
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 1200));
      await _localNotifications.cancel(id: id);
    } catch (error) {
      debugPrint('[push] foreground sound failed: $error');
    }
  }

  void openFromMessage(RemoteMessage message) {
    openNotification(
      notificationType: _dataString(message.data['type']),
      actionType: _dataString(message.data['action_type']),
      actionId: _dataString(message.data['action_id']),
      category: _dataString(message.data['category']),
      conversationId: _dataString(
        message.data['conversation_id'] ?? message.data['conversationId'],
      ),
      channel: _dataString(message.data['channel']),
    );
  }

  void openInbox() => openNotification();

  void openNotification({
    String? notificationType,
    String? actionType,
    String? actionId,
    String? category,
    String? conversationId,
    String? channel,
  }) {
    final target = notificationOpenTarget(
      notificationType: notificationType,
      actionType: actionType,
      actionId: actionId,
      category: category,
      conversationId: conversationId,
      channel: channel,
    );
    if (!_sessionBootstrapCompleted) {
      _pendingOpenTarget = target;
      return;
    }

    if (target == null) return;

    final router = _ref.read(appRouterProvider);
    if (_ref.read(sessionClockProvider).authenticated) {
      final backRouteName = target.backRouteName;
      if (backRouteName != null) {
        router.goNamed(backRouteName);
      }
      router.pushNamed(
        target.routeName,
        pathParameters: target.pathParameters,
        queryParameters: target.queryParameters,
      );
    } else {
      router.go(RoutePaths.login);
    }
  }

  void _openLocalNotification(String? payload) {
  if (payload == null || payload.isEmpty) return;
  if (payload == 'campaign_inbox') {
    openInbox();
    return;
  }

  try {
    final decoded = jsonDecode(payload);
    if (decoded is! Map) {
      debugPrint('[push] notification payload is not an object');
      openInbox();
      return;
    }
    openNotification(
      notificationType: _dataString(decoded['type']),
      actionType: _dataString(decoded['action_type']),
      actionId: _dataString(decoded['action_id']),
      category: _dataString(decoded['category']),
      conversationId: _dataString(decoded['conversation_id']),
      channel: _dataString(decoded['channel']),
    );
  } on FormatException catch (error) {
    debugPrint('[push] invalid notification payload: $error');
    openInbox();
  }
}

  String? _dataString(Object? value) {
    final text = value?.toString().trim();
    return text == null || text.isEmpty ? null : text;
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
