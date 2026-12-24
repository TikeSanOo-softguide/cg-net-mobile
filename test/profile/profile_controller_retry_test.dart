import 'dart:async';

import 'package:cg_net_mobile/core/network/api_exception.dart';
import 'package:cg_net_mobile/core/network/auth_api/auth_api.dart';
import 'package:cg_net_mobile/core/push/push_notification_service.dart';
import 'package:cg_net_mobile/core/storage/local_prefs/local_prefs.dart';
import 'package:cg_net_mobile/core/storage/secure_storage/secure_storage.dart';
import 'package:cg_net_mobile/data/profile/profile_repository.dart';
import 'package:cg_net_mobile/models/user_model/user_model.dart';
import 'package:cg_net_mobile/pages/profile/profile/profile_controller.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _initialProfile = UserProfileModel(
  id: '1',
  fullName: 'Initial User',
  phone: '091234567',
  accountNumber: 'ACC1',
  username: 'initial',
  walletBalance: '100',
);

const _updatedProfile = UserProfileModel(
  id: '1',
  fullName: 'Updated User',
  phone: '091234567',
  accountNumber: 'ACC1',
  username: 'updated',
  walletBalance: '250',
);

class _FakeSecureStorage implements SecureStorage {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAuthApi extends AuthApi {
  _FakeAuthApi() : super(Dio(), () => 'en');
}

class _FakePushNotificationService implements PushNotificationService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeProfileRepository implements ProfileRepository {
  final List<Object> responses = [];
  int fetchCalls = 0;

  @override
  Future<UserProfileModel?> readCachedProfile() async => null;

  @override
  Future<UserProfileModel> fetchProfile() async {
    fetchCalls++;
    if (responses.isEmpty) {
      throw StateError('No queued profile response');
    }
    final next = responses.removeAt(0);
    if (next is UserProfileModel) return next;
    throw next;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Harness {
  _Harness(this.container, this.repository, this.controller);

  final ProviderContainer container;
  final _FakeProfileRepository repository;
  final ProfileController controller;
}

Future<_Harness> _createHarness() async {
  SharedPreferences.setMockInitialValues({});
  final preferences = await SharedPreferences.getInstance();
  final repository = _FakeProfileRepository()..responses.add(_initialProfile);
  final container = ProviderContainer(
    overrides: [
      secureStorageProvider.overrideWithValue(_FakeSecureStorage()),
      authApiProvider.overrideWithValue(_FakeAuthApi()),
      pushNotificationServiceProvider
          .overrideWithValue(_FakePushNotificationService()),
      profileRepositoryProvider.overrideWithValue(repository),
      sharedPreferencesProvider.overrideWithValue(preferences),
    ],
  );
  addTearDown(container.dispose);

  final controller = container.read(profileControllerProvider.notifier);
  await _waitForProfileId(container, _initialProfile.id);
  await Future<void>.delayed(const Duration(milliseconds: 20));
  return _Harness(container, repository, controller);
}

Future<void> _waitForProfileId(
  ProviderContainer container,
  String id,
) async {
  if (container.read(profileControllerProvider).id == id) return;
  final completer = Completer<void>();
  final subscription = container.listen(
    profileControllerProvider,
    (previous, next) {
      if (!completer.isCompleted && next.id == id) {
        completer.complete();
      }
    },
  );
  try {
    await completer.future.timeout(const Duration(seconds: 5));
  } finally {
    subscription.close();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('retries timeout and updates profile state', () async {
    final harness = await _createHarness();
    harness.repository.responses.addAll(const [
      ApiException(ApiFailure.timeout),
      _updatedProfile,
    ]);
    final callsBefore = harness.repository.fetchCalls;
    final stopwatch = Stopwatch()..start();

    await harness.controller.fetchProfile();
    stopwatch.stop();
    await Future<void>.delayed(Duration.zero);

    expect(harness.repository.fetchCalls - callsBefore, 2);
    expect(stopwatch.elapsedMilliseconds, greaterThanOrEqualTo(900));
    expect(
      harness.container.read(profileControllerProvider).fullName,
      _updatedProfile.fullName,
    );
    expect(
      harness.container.read(profileControllerProvider).walletBalance,
      _updatedProfile.walletBalance,
    );
    expect(harness.container.read(profileHeaderLoadingProvider), isFalse);
    expect(harness.container.read(profileHeaderSettledProvider), isTrue);
  });

  test('does not retry unauthorized responses', () async {
    final harness = await _createHarness();
    harness.repository.responses.add(
      const ApiException(ApiFailure.unauthorized),
    );
    final callsBefore = harness.repository.fetchCalls;
    final stopwatch = Stopwatch()..start();

    await harness.controller.fetchProfile();
    stopwatch.stop();
    await Future<void>.delayed(Duration.zero);

    expect(harness.repository.fetchCalls - callsBefore, 1);
    expect(stopwatch.elapsedMilliseconds, lessThan(500));
    expect(
      harness.container.read(profileControllerProvider).fullName,
      _initialProfile.fullName,
    );
    expect(harness.container.read(profileHeaderLoadingProvider), isFalse);
    expect(harness.container.read(profileHeaderSettledProvider), isTrue);
  });

  test('keeps existing profile after all retry attempts fail', () async {
    final harness = await _createHarness();
    harness.repository.responses.addAll(const [
      ApiException(ApiFailure.server),
      ApiException(ApiFailure.timeout),
      ApiException(ApiFailure.server),
    ]);
    final callsBefore = harness.repository.fetchCalls;
    final stopwatch = Stopwatch()..start();

    await harness.controller.fetchProfile();
    stopwatch.stop();
    await Future<void>.delayed(Duration.zero);

    expect(harness.repository.fetchCalls - callsBefore, 3);
    expect(stopwatch.elapsedMilliseconds, greaterThanOrEqualTo(2900));
    expect(
      harness.container.read(profileControllerProvider).fullName,
      _initialProfile.fullName,
    );
    expect(
      harness.container.read(profileControllerProvider).walletBalance,
      _initialProfile.walletBalance,
    );
    expect(harness.container.read(profileHeaderLoadingProvider), isFalse);
    expect(harness.container.read(profileHeaderSettledProvider), isTrue);
  });
}
