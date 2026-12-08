import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/network/auth_api/auth_api.dart';
import '../../../core/push/push_notification_service.dart';
import '../../../core/storage/list_snapshot_store.dart';
import '../../../core/storage/local_prefs/local_prefs.dart';
import '../../../core/network/session_clock.dart';
import '../../../core/storage/secure_storage/secure_storage.dart';
import '../../../data/inbox/inbox_repository.dart';
import '../../../data/profile/profile_repository.dart';
import '../../../models/user_model/user_model.dart';
import '../../auth/splash/splash_controller.dart';
import '../../inbox/inbox_list/inbox_unread_count.dart';
import '../../home/home/bound_broadband.dart';
import '../../home/home/bound_broadband_provider.dart';

final profileHeaderLoadingProvider = StateProvider<bool>((ref) => false);

/// False until the first profile request in this session has finished.
final profileHeaderSettledProvider = StateProvider<bool>((ref) => false);

class ProfileController extends StateNotifier<UserProfileModel> {
  ProfileController({
    required Ref ref,
    required SecureStorage secureStorage,
    required PushNotificationService push,
    required ProfileRepository profileRepository,
    required AuthApi authApi,
  })  : _ref = ref,
        _secureStorage = secureStorage,
        _push = push,
        _profileRepository = profileRepository,
        _authApi = authApi,
        super(
          const UserProfileModel(
            id: '',
            fullName: '',
            phone: '',
            accountNumber: '',
            username: '',
          ),
        ) {
    _restoreCachedProfile();
  }

  final Ref _ref;
  final SecureStorage _secureStorage;
  final PushNotificationService _push;
  final ProfileRepository _profileRepository;
  final AuthApi _authApi;
  int _fetchSeq = 0;
  Future<void>? _activeFetch;

  static bool _hasIdentity(UserProfileModel profile) {
    return profile.fullName.isNotEmpty ||
        profile.phone.isNotEmpty ||
        profile.accountNumber.isNotEmpty ||
        (profile.username?.trim().isNotEmpty ?? false);
  }

  Future<void> _restoreCachedProfile() async {
    try {
      final cachedProfile = await _profileRepository.readCachedProfile();
      if (cachedProfile != null && !_hasIdentity(state)) {
        state = cachedProfile;
        _rememberSessionUser(cachedProfile);
      }
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'profile controller',
          context: ErrorDescription('while restoring the cached profile'),
        ),
      );
    }

    await fetchProfile();
  }

  Future<void> fetchProfile() {
    final active = _activeFetch;
    if (active != null) return active;
    final run = _loadProfile();
    _activeFetch = run;
    return run.whenComplete(() {
      if (identical(_activeFetch, run)) _activeFetch = null;
    });
  }

  Future<void> _loadProfile() async {
    final seq = ++_fetchSeq;
    final firstLoad = !_hasIdentity(state);
    if (firstLoad) {
      Future.microtask(() {
        if (!mounted) return;
        _ref.read(profileHeaderLoadingProvider.notifier).state = true;
      });
    }
    try {
      final user = await _profileRepository.fetchProfile();
      if (seq != _fetchSeq) return;
      state = user;
      _rememberSessionUser(user);
      _syncBoundBroadband(user);
      _ref.invalidate(cachedUserProfileProvider);
    } catch (_) {
      // Best-effort fetch; keep existing state on network error.
    } finally {
      if (seq == _fetchSeq) {
        Future.microtask(() {
          if (!mounted) return;
          _ref.read(profileHeaderLoadingProvider.notifier).state = false;
          _ref.read(profileHeaderSettledProvider.notifier).state = true;
        });
      }
    }
  }

  void updateProfile(UserProfileModel profile) {
    state = profile;
    _rememberSessionUser(profile);
  }

  void clearProfile() {
    state = const UserProfileModel(
      id: '',
      fullName: '',
      phone: '',
      accountNumber: '',
      username: '',
    );
    _ref.read(boundBroadbandProvider.notifier).state = null;
    _ref.read(profileHeaderSettledProvider.notifier).state = false;
    _ref.read(localPrefsProvider).clearSessionUserId();
    _ref.read(listSnapshotStoreProvider).clear();
    _ref.invalidate(userProfileProvider);
    _ref.invalidate(cachedUserProfileProvider);
  }

  void _rememberSessionUser(UserProfileModel profile) {
    final id = profile.id.trim();
    if (id.isEmpty) return;
    final current = _ref
        .read(sharedPreferencesProvider)
        .getString(LocalPrefs.sessionUserIdKey)
        ?.trim();
    if (current != null && current.isNotEmpty && current != id) {
      _ref.read(listSnapshotStoreProvider).clear();
    }
    _ref.read(localPrefsProvider).setSessionUserId(id);
  }

  void _syncBoundBroadband(UserProfileModel profile) {
    final account = profile.accountNumber.trim();
    final serviceType = profile.serviceType?.trim();
    if (account.isEmpty || serviceType == null || serviceType.isEmpty) {
      _ref.read(boundBroadbandProvider.notifier).state = null;
      return;
    }
    _ref.read(boundBroadbandProvider.notifier).state = BoundBroadband(
      account: account,
      serviceType: serviceType,
    );
  }

  Future<void> logout() async {
    try {
      await _push.unregister();
    } catch (_) {
      // Push token cleanup is non-blocking for user logout.
    }

    try {
      await _authApi.logout();
    } on ApiException catch (error) {
      if (error.failure == ApiFailure.unauthorized) {
        await _clearLocalSession();
        return;
      }
      await _push.syncToken();
      rethrow;
    }

    await _clearLocalSession();
  }

  Future<void> _clearLocalSession() async {
    await _secureStorage.clearToken();
    _ref.read(sessionClockProvider).clearAuthentication();
    await _ref.read(inboxRepositoryProvider).clearCache();
    _ref.read(inboxUnreadCountProvider.notifier).clear();
    clearProfile();
    _ref.read(skipSplashIntroProvider.notifier).state = true;
  }
}

final profileControllerProvider =
    StateNotifierProvider<ProfileController, UserProfileModel>((ref) {
  return ProfileController(
    ref: ref,
    secureStorage: ref.watch(secureStorageProvider),
    push: ref.watch(pushNotificationServiceProvider),
    profileRepository: ref.watch(profileRepositoryProvider),
    authApi: ref.watch(authApiProvider),
  );
});
