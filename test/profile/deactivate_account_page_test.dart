import 'package:cg_net_mobile/core/network/api_exception.dart';
import 'package:cg_net_mobile/core/network/message_codes.dart';
import 'package:cg_net_mobile/data/account_action/account_action_otp.dart';
import 'package:cg_net_mobile/data/deactivate_account/deactivate_account_repository.dart';
import 'package:cg_net_mobile/pages/profile/deactivate_account/deactivate_account_page.dart';
import 'package:dio/dio.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_auth/src/smart_auth_api.g.dart';

import '../helpers/pump_localized.dart';

class _FakeDeactivateAccountRepository extends DeactivateAccountRepository {
  _FakeDeactivateAccountRepository() : super(Dio());

  int otpCalls = 0;
  String? lastPassword;
  bool failPassword = false;

  @override
  Future<AccountActionOtp> requestOtp({required String password}) async {
    otpCalls++;
    lastPassword = password;
    if (failPassword) {
      throw const ApiException(
        ApiFailure.validation,
        code: MessageCodes.userPasswordIncorrect,
        statusCode: 422,
        responseData: {
          'code': 'MSG-USER-002',
          'errors': {
            'password': ['The password you entered is incorrect.'],
          },
        },
      );
    }
    return const AccountActionOtp(
      challengeId: 'challenge-1',
      resendAfter: 60,
    );
  }
}

void _mockSmsConsent() {
  const codec = SmartAuthApi.pigeonChannelCodec;
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const prefix = 'dev.flutter.pigeon.smart_auth.SmartAuthApi';
  messenger.setMockMessageHandler('$prefix.getSmsWithUserConsentApi', (_) async {
    return codec.encodeMessage(<Object?>['']);
  });
  messenger.setMockMessageHandler('$prefix.removeUserConsentListener', (_) async {
    return codec.encodeMessage(<Object?>[null]);
  });
  addTearDown(() {
    messenger.setMockMessageHandler('$prefix.getSmsWithUserConsentApi', null);
    messenger.setMockMessageHandler('$prefix.removeUserConsentListener', null);
  });
}

Future<void> _enterPassword(WidgetTester tester, String password) async {
  final fields = find.byType(TextField);
  for (var i = 0; i < password.length; i++) {
    await tester.enterText(fields.at(i), password[i]);
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });

  testWidgets('shows deactivation alert, button, and password modal',
      (tester) async {
    _mockSmsConsent();
    final repository = _FakeDeactivateAccountRepository();
    final container = ProviderContainer(
      overrides: [
        deactivateAccountRepositoryProvider.overrideWithValue(repository),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      EasyLocalization(
        supportedLocales: const [Locale('en'), Locale('my'), Locale('zh')],
        path: 'assets/translations',
        fallbackLocale: const Locale('en'),
        child: UncontrolledProviderScope(
          container: container,
          child: Builder(
            builder: (context) => MaterialApp(
              locale: context.locale,
              localizationsDelegates: context.localizationDelegates,
              supportedLocales: context.supportedLocales,
              builder: EasyLoading.init(),
              home: const DeactivateAccountPage(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await pumpUntilFound(tester, find.text('Deactivate Account'), maxTries: 80);

    expect(find.text('Deactivate Account'), findsWidgets);
    expect(
      find.textContaining('Deactivating your account is temporary'),
      findsOneWidget,
    );
    expect(find.textContaining('Chen Guang'), findsWidgets);
    expect(find.textContaining('CG-NET'), findsNothing);
    final alert = tester.widget<Text>(
      find.textContaining('Deactivating your account is temporary'),
    );
    expect(alert.style?.fontSize, 12);
    expect(alert.style?.fontWeight, FontWeight.w500);
    expect(find.text('Delete Account'), findsNothing);
    expect(find.byType(TextField), findsNothing);

    await tester.tap(find.text('Deactivate Account').last);
    await tester.pumpAndSettle();

    expect(find.text('Deactivate Account'), findsWidgets);
    expect(
      find.text(
        'Are you sure you want to deactivate this account? You will no longer be able to access it.',
      ),
      findsOneWidget,
    );
    expect(find.text('Enter your current password'), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('Deactivate Account').last).style?.fontSize,
      16,
    );
    expect(
      tester
          .widget<Text>(find.text('Deactivate Account').last)
          .style
          ?.fontWeight,
      FontWeight.w500,
    );
    expect(repository.otpCalls, 0);

    repository.failPassword = true;
    await _enterPassword(tester, '000000');

    expect(repository.otpCalls, 1);
    expect(find.text('Incorrect password'), findsOneWidget);
    expect(find.text('The password you entered is incorrect.'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);

    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Are you sure you want to deactivate this account? You will no longer be able to access it.',
      ),
      findsOneWidget,
    );
    expect(find.text('Enter your current password'), findsOneWidget);
    expect(find.byType(TextField), findsNWidgets(6));
    expect(repository.otpCalls, 1);
  });
}
