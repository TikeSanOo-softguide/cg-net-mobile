import 'package:cg_net_mobile/core/network/auth_api/auth_api.dart';
import 'package:cg_net_mobile/core/router/route_names/route_names.dart';
import 'package:cg_net_mobile/core/utils/device_id_service.dart';
import 'package:cg_net_mobile/core/storage/local_prefs/local_prefs.dart';
import 'package:cg_net_mobile/pages/auth/login/login_page.dart';
import 'package:cg_net_mobile/pages/auth/login/login_controller.dart';
import 'package:dio/dio.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/pump_localized.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });

  testWidgets('routes reviewer to password and regular accounts to OTP',
      (tester) async {
    await _withIosPlatform(() async {
      final flow = await _pumpLogin(
        tester,
        const OtpChallengeResult(
          isReviewer: true,
          nextStep: 'password',
          verificationToken: 'temporary-reviewer-token',
        ),
      );

      expect(find.text('+95'), findsOneWidget);
      await tester.tap(find.text('+95'));
      await tester.pumpAndSettle();
      expect(find.text('+95'), findsWidgets);
      expect(find.text('China'), findsOneWidget);
      expect(find.text('+86'), findsOneWidget);
      expect(find.text('+66'), findsNothing);
      await tester.tap(find.text('China'));
      await tester.pumpAndSettle();
      expect(find.text('+86'), findsOneWidget);
      await tester.tap(find.text('+86'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Myanmar'));
      await tester.pumpAndSettle();
      expect(find.text('+95'), findsOneWidget);

      await _requestOtp(tester);

      expect(flow.authApi.requestCalls, 1);
      expect(flow.container.read(loginControllerProvider).error, isNull);
      expect(
        flow.router.routeInformationProvider.value.uri.path,
        RoutePaths.passwordLogin,
      );
      expect(
        flow.router.routeInformationProvider.value.uri.queryParameters,
        {
          'phone': '+959234567890',
          'verification_token': 'temporary-reviewer-token',
          'is_reviewer': 'true',
        },
      );
      expect(find.text('OTP entry'), findsNothing);
      expect(find.text('Password entry'), findsOneWidget);

      flow.authApi.otpResult = const OtpChallengeResult(
        challengeId: 'challenge-id',
        resendAfter: 45,
      );
      flow.router.go(RoutePaths.login);
      await tester.pumpAndSettle();

      await _requestOtp(tester);

      expect(flow.authApi.requestCalls, 2);
      expect(find.text('OTP entry challenge-id'), findsOneWidget);
      expect(find.text('Password entry'), findsNothing);
    });
  });
}

Future<void> _withIosPlatform(Future<void> Function() body) async {
  debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
  try {
    await body();
  } finally {
    debugDefaultTargetPlatformOverride = null;
  }
}

Future<_LoginHarness> _pumpLogin(
  WidgetTester tester,
  OtpChallengeResult otpResult,
) async {
  final authApi = _TestAuthApi(otpResult);
  final preferences = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [
      authApiProvider.overrideWithValue(authApi),
      deviceIdServiceProvider.overrideWithValue(_TestDeviceIdService()),
      sharedPreferencesProvider.overrideWithValue(preferences),
    ],
  );
  final router = GoRouter(
    initialLocation: RoutePaths.login,
    routes: [
      GoRoute(
        path: RoutePaths.login,
        name: RouteNames.login,
        builder: (_, __) => const LoginPage(),
      ),
      GoRoute(
        path: RoutePaths.otpVerification,
        name: RouteNames.otpVerification,
        builder: (_, state) => Scaffold(
          body: Text(
            'OTP entry ${state.uri.queryParameters['challenge_id']}',
          ),
        ),
      ),
      GoRoute(
        path: RoutePaths.passwordLogin,
        name: RouteNames.passwordLogin,
        builder: (_, __) => const Scaffold(body: Text('Password entry')),
      ),
    ],
  );
  addTearDown(router.dispose);
  addTearDown(container.dispose);

  await tester.pumpWidget(
    EasyLocalization(
      supportedLocales: const [Locale('en'), Locale('my'), Locale('zh')],
      path: 'assets/translations',
      fallbackLocale: const Locale('en'),
      child: UncontrolledProviderScope(
        container: container,
        child: Builder(
          builder: (context) => MaterialApp.router(
            locale: context.locale,
            localizationsDelegates: context.localizationDelegates,
            supportedLocales: context.supportedLocales,
            routerConfig: router,
            builder: EasyLoading.init(),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await pumpUntilFound(tester, find.byType(TextField));

  return _LoginHarness(router, authApi, container);
}

Future<void> _requestOtp(WidgetTester tester) async {
  await tester.enterText(find.byType(TextField).first, '9234567890');
  await tester.tap(find.text('Continue'));
  await tester.pumpAndSettle();
}

class _LoginHarness {
  const _LoginHarness(this.router, this.authApi, this.container);

  final GoRouter router;
  final _TestAuthApi authApi;
  final ProviderContainer container;
}

class _TestAuthApi extends AuthApi {
  _TestAuthApi(this.otpResult) : super(Dio(), () => 'en');

  OtpChallengeResult otpResult;
  int requestCalls = 0;

  @override
  Future<AccountSessionCheckResult> checkPhoneSession(
    String phone, {
    required String deviceId,
  }) async {
    expect(phone, '+959234567890');
    expect(deviceId, 'ios:test-device');
    return const AccountSessionCheckResult(showAlert: false);
  }

  @override
  Future<OtpChallengeResult> requestOtp(String phone) async {
    requestCalls++;
    expect(phone, '+959234567890');
    return otpResult;
  }
}

class _TestDeviceIdService extends DeviceIdService {
  _TestDeviceIdService() : super(isAndroid: false);

  @override
  Future<String> getDeviceId() async => 'ios:test-device';
}
