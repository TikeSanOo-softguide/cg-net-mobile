import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'components/form_keyboard_dismiss/form_keyboard_dismiss.dart';
import 'components/glass_notification_banner/glass_notification_banner.dart';
import 'components/network_status_host/network_status_host.dart';
import 'core/device/device_identity.dart';
import 'core/device/device_identity_store.dart';
import 'core/network/api_endpoints/api_endpoints.dart';
import 'core/network/network_monitor.dart';
import 'core/network/network_recovery_controller.dart';
import 'core/network/session_clock.dart';
import 'core/session/session_user_id.dart';
import 'core/storage/secure_storage/secure_storage.dart';
import 'core/push/push_notification_service.dart';
import 'data/requests/service_request_realtime.dart';
import 'pages/inbox/inbox_list/inbox_unread_count.dart';
import 'core/router/app_router/app_router.dart';
import 'core/storage/local_prefs/local_prefs.dart';
import 'core/theme/app_theme/app_theme.dart';

Future<void> main() async {
  if (kReleaseMode) {
    debugPrint = (String? message, {int? wrapWidth}) {};
  }
  WidgetsFlutterBinding.ensureInitialized();
  ApiEndpoints.validate();
  SystemChrome.setSystemUIOverlayStyle(AppTheme.systemOverlayPrimary);
  await EasyLocalization.ensureInitialized();
  await PushNotificationService.initializeFirebase();

  final prefs = await SharedPreferences.getInstance();
  final secureStorage = SecureStorage();
  final storedUserId = prefs.getString(LocalPrefs.sessionUserIdKey)?.trim();
  final initialUserId = await secureStorage.hasToken() &&
          storedUserId != null &&
          storedUserId.isNotEmpty
      ? storedUserId
      : null;
  final savedLanguageRaw = prefs.getString(LocalPrefs.languageKey) ?? 'en';
  final savedLanguage = savedLanguageRaw == 'mm' ? 'my' : savedLanguageRaw;
  final device = await DeviceIdentityStore(secureStorage).load();

  runApp(
    EasyLocalization(
      supportedLocales: const [
        Locale('en'),
        Locale('my'),
        Locale('zh'),
      ],
      path: 'assets/translations',
      fallbackLocale: const Locale('en'),
      startLocale: Locale(savedLanguage),
      child: ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          deviceIdentityProvider.overrideWithValue(device),
          currentUserIdProvider.overrideWith((ref) => initialUserId),
        ],
        child: const CgNetApp(),
      ),
    ),
  );
}

class CgNetApp extends ConsumerStatefulWidget {
  const CgNetApp({super.key});

  @override
  ConsumerState<CgNetApp> createState() => _CgNetAppState();
}

class _CgNetAppState extends ConsumerState<CgNetApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ref.read(pushNotificationServiceProvider).start();
    // Keep lightweight reconnect polling ready for queued retry actions.
    ref.read(networkRecoveryControllerProvider);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (ref.read(sessionClockProvider).authenticated) {
        ref.read(inboxUnreadCountProvider.notifier).refresh();
      }
      ref.read(networkMonitorProvider.notifier).recheck();
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(serviceRequestRealtimeProvider);
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: 'Chen Guang',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      routerConfig: router,
      localizationsDelegates: context.localizationDelegates,
      supportedLocales: context.supportedLocales,
      locale: context.locale,
      builder: EasyLoading.init(
        builder: (context, child) => FormKeyboardDismiss(
          child: NetworkStatusHost(
            router: router,
            child: GlassNotificationHost(
              onTap: (notice) =>
                  ref.read(pushNotificationServiceProvider).openNotification(
                        notificationType: notice.notificationType,
                        actionType: notice.actionType,
                        actionId: notice.actionId,
                        category: notice.category,
                        conversationId: notice.conversationId,
                        channel: notice.channel,
                      ),
              child: child ?? const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    );
  }
}
