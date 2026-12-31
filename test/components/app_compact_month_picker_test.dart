import 'package:cg_net_mobile/components/app_date_picker/app_compact_date_picker.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/pump_localized.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('month-only picker returns the first day of the selected month',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    DateTime? selected;

    await tester.pumpWidget(
      EasyLocalization(
        supportedLocales: const [Locale('en'), Locale('my'), Locale('zh')],
        startLocale: const Locale('zh'),
        path: 'assets/translations',
        fallbackLocale: const Locale('en'),
        child: Builder(
          builder: (context) => MaterialApp(
            locale: context.locale,
            localizationsDelegates: context.localizationDelegates,
            supportedLocales: context.supportedLocales,
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () async {
                    selected = await showAppCompactMonthPicker(
                      context: context,
                      initialDate: DateTime(2025, 1),
                      firstDate: DateTime(2024),
                      lastDate: DateTime(2025, 12, 31),
                    );
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await pumpUntilFound(tester, find.text('Open'));

    await tester.tap(find.text('Open'));
    await pumpUntilFound(tester, find.text('2025'));
    await tester.tap(find.text('02'));
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();

    expect(selected, DateTime(2025, 2));
  });
}
