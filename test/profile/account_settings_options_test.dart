import 'package:cg_net_mobile/components/quick_action_icon_chip/quick_action_icon_chip.dart';
import 'package:cg_net_mobile/core/theme/app_style/app_style.dart';
import 'package:cg_net_mobile/pages/profile/account_settings/account_settings_page.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/pump_localized.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });

  testWidgets('account settings shows edit, deactivate, and delete in one card',
      (tester) async {
    await tester.pumpWidget(
      EasyLocalization(
        supportedLocales: const [Locale('en'), Locale('my'), Locale('zh')],
        path: 'assets/translations',
        fallbackLocale: const Locale('en'),
        child: Builder(
          builder: (context) => MaterialApp(
            locale: context.locale,
            localizationsDelegates: context.localizationDelegates,
            supportedLocales: context.supportedLocales,
            home: const AccountSettingsPage(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await pumpUntilFound(tester, find.text('Account Setting'), maxTries: 80);

    expect(find.text('Edit profile'), findsOneWidget);
    expect(find.text('Deactivate Account'), findsOneWidget);
    expect(find.text('Delete Account'), findsOneWidget);

    final chips = tester
        .widgetList<QuickActionIconChip>(find.byType(QuickActionIconChip))
        .toList();
    expect(chips, hasLength(3));
    expect(chips[0].asset, 'assets/images/profile/edit.png');
    expect(chips[1].asset, 'assets/images/profile/deactivate_account.png');
    expect(chips[2].asset, 'assets/images/profile/delete_account.png');
    for (final chip in chips) {
      expect(chip.size, 32);
      expect(chip.iconSize, 18);
    }

    expect(
      tester.widget<Text>(find.text('Edit profile')).style?.fontSize,
      AppStyle.fontBody,
    );
    expect(
      tester.widget<Text>(find.text('Deactivate Account')).style?.fontSize,
      AppStyle.fontBody,
    );
    expect(
      tester.widget<Text>(find.text('Delete Account')).style?.fontSize,
      AppStyle.fontBody,
    );
  });
}
