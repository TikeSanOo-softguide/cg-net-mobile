import 'package:cg_net_mobile/data/account_action/account_action_otp.dart';
import 'package:cg_net_mobile/pages/profile/account_action/account_action_otp_page.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/pump_localized.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });

  testWidgets('account action OTP page matches login OTP layout',
      (tester) async {
    final session = AccountActionOtpSession(
      kind: AccountActionKind.deactivate,
      password: '123456',
      phone: '09 223 456 789',
      otp: const AccountActionOtp(
        challengeId: 'challenge-1',
        resendAfter: 60,
      ),
    );

    await tester.pumpWidget(
      EasyLocalization(
        supportedLocales: const [Locale('en'), Locale('my'), Locale('zh')],
        path: 'assets/translations',
        fallbackLocale: const Locale('en'),
        child: ProviderScope(
          child: Builder(
            builder: (context) => MaterialApp(
              locale: context.locale,
              localizationsDelegates: context.localizationDelegates,
              supportedLocales: context.supportedLocales,
              home: AccountActionOtpPage(session: session),
            ),
          ),
        ),
      ),
    );
    await pumpUntilFound(tester, find.text('Verify With OTP'), maxTries: 80);

    expect(find.text('Verify With OTP'), findsOneWidget);
    expect(
      find.text('Enter the 6-digit code sent to your phone'),
      findsOneWidget,
    );
    expect(find.text('09 223 456 789'), findsOneWidget);
    expect(find.text('Verify'), findsOneWidget);
    expect(find.text("Didn't receive a code?"), findsOneWidget);
    expect(find.textContaining('Resend in'), findsOneWidget);
    expect(find.byType(TextField), findsNWidgets(6));
    expect(find.byIcon(LucideIcons.chevron_left), findsOneWidget);
  });
}
