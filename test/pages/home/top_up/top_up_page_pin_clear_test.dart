import 'package:cg_net_mobile/core/storage/secure_storage/secure_storage.dart';
import 'package:cg_net_mobile/data/profile/profile_repository.dart';
import 'package:cg_net_mobile/data/top_up/top_up_repository.dart';
import 'package:cg_net_mobile/models/user_model/user_model.dart';
import 'package:cg_net_mobile/pages/home/top_up/top_up_page.dart';
import 'package:dio/dio.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/pump_localized.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });

  testWidgets('clears the PIN on success and retains it on failure',
      (tester) async {
    final repository = _TestTopUpRepository(
      const TopUpAccountResult(isSuccess: true, message: 'MSG-TOPUP-010'),
    );
    await _pumpTopUpPage(tester, repository);

    await _submitTopUp(tester);

    expect(find.text('Success'), findsOneWidget);
    expect(_pinText(tester), isEmpty);

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    repository.result = const TopUpAccountResult(
      isSuccess: false,
      message: 'MSG-TOPUP-011',
    );
    final pinField = find.byType(TextField).at(2);
    await tester.enterText(pinField, '1234567890123456');
    await tester.pump();

    await _submitTopUp(tester);

    expect(find.text('Failed to Redeem'), findsOneWidget);
    expect(_pinText(tester), '1234 5678 9012 3456');
  });
}

Future<void> _pumpTopUpPage(
  WidgetTester tester,
  _TestTopUpRepository topUpRepository,
) async {
  final secureStorage = SecureStorage();
  final profileRepository = _TestProfileRepository(secureStorage);
  final container = ProviderContainer(
    overrides: [
      topUpRepositoryProvider.overrideWithValue(topUpRepository),
      profileRepositoryProvider.overrideWithValue(profileRepository),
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
            home: const TopUpPage(),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await pumpUntilFound(tester, find.byType(TextField));
}

Future<void> _submitTopUp(WidgetTester tester) async {
  final fields = find.byType(TextField);
  expect(fields, findsNWidgets(3));

  await tester.enterText(fields.at(1), '9591234567');
  await tester.enterText(fields.at(2), '1234567890123456');
  await tester.pump();

  final submit = find.text('Redeem');
  await tester.ensureVisible(submit);
  await tester.tap(submit);
  await tester.pumpAndSettle();
}

String _pinText(WidgetTester tester) {
  final fields = find.byType(TextField);
  return tester.widget<TextField>(fields.at(2)).controller!.text;
}

class _TestTopUpRepository extends TopUpRepository {
  _TestTopUpRepository(this.result) : super(Dio());

  TopUpAccountResult result;

  @override
  Future<TopUpAccountResult> topUpAccount({
    required String phone,
    required String pin,
    required String idempotencyKey,
  }) async {
    return result;
  }
}

class _TestProfileRepository extends ProfileRepository {
  _TestProfileRepository(SecureStorage secureStorage)
      : super(Dio(), secureStorage);

  @override
  Future<UserProfileModel?> readCachedProfile() async => null;

  @override
  Future<UserProfileModel> fetchProfile() async {
    return const UserProfileModel(
      id: '',
      fullName: '',
      phone: '',
      accountNumber: '',
    );
  }
}
