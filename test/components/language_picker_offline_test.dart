import 'package:cg_net_mobile/components/language_setting/language_picker_modal.dart';
import 'package:cg_net_mobile/core/locale/app_locale_provider.dart';
import 'package:cg_net_mobile/core/network/auth_api/auth_api.dart';
import 'package:cg_net_mobile/core/network/network_status.dart';
import 'package:cg_net_mobile/core/storage/local_prefs/local_prefs.dart';
import 'package:cg_net_mobile/pages/profile/language_settings/language_settings_controller.dart';
import 'package:dio/dio.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/pump_localized.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('does not change language while offline', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    final preferences = await SharedPreferences.getInstance();
    final authApi = _FakeAuthApi();
    NetworkStatusSnapshot.update(NetworkStatus.offline);
    addTearDown(() {
      NetworkStatusSnapshot.update(NetworkStatus.checking);
    });

    await tester.pumpWidget(
      EasyLocalization(
        supportedLocales: const [Locale('en'), Locale('my'), Locale('zh')],
        path: 'assets/translations',
        fallbackLocale: const Locale('en'),
        child: ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(preferences),
            authApiProvider.overrideWithValue(authApi),
          ],
          child: Builder(
            builder: (context) => MaterialApp(
              locale: context.locale,
              localizationsDelegates: context.localizationDelegates,
              supportedLocales: context.supportedLocales,
              builder: EasyLoading.init(),
              home: Scaffold(
                body: Consumer(
                  builder: (context, ref, _) => Column(
                    children: [
                      Text('locale:${context.locale.languageCode}'),
                      ElevatedButton(
                        onPressed: () => showLanguagePickerModal(
                          context: context,
                          ref: ref,
                        ),
                        child: const Text('Choose language'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await pumpUntilFound(tester, find.text('Choose language'));

    final container = ProviderScope.containerOf(
      tester.element(find.text('Choose language')),
    );
    expect(container.read(languageSettingsControllerProvider), 'en');

    await tester.tap(find.text('Choose language'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('မြန်မာ'));
    await tester.pumpAndSettle();

    expect(find.text("You're offline"), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('locale:en'), findsOneWidget);
    expect(preferences.getString(LocalPrefs.languageKey), isNull);
    expect(authApi.updateLanguageCalls, 0);
    expect(container.read(languageSettingsControllerProvider), 'en');
    expect(container.read(appLocaleProvider), 'en');
  });
}

class _FakeAuthApi extends AuthApi {
  _FakeAuthApi() : super(Dio(), () => 'en');

  int updateLanguageCalls = 0;

  @override
  Future<void> updateLanguage({required String lang}) async {
    updateLanguageCalls++;
  }
}
