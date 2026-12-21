import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/network/auth_api/auth_api.dart';
import '../../../core/push/push_notification_service.dart';
import '../../../core/storage/list_snapshot_store.dart';
import '../../../core/storage/local_prefs/local_prefs.dart';
import '../../../core/network/session_clock.dart';
import '../../../core/session/session_user_id.dart';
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
  int _sessionGeneration = 0;
  Future<void>? _activeFetch;

  static bool _hasIdentity(UserProfileModel profile) {
    return profile.fullName.isNotEmpty ||
        profile.phone.isNotEmpty ||
        profile.accountNumber.isNotEmpty ||
        (profile.username?.trim().isNotEmpty ?? false);
  }

  Future<void> _restoreCachedProfile() async {
    final generation = _sessionGeneration;
    try {
      final cachedProfile = await _profileRepository.readCachedProfile();
      if (generation != _sessionGeneration || !mounted) return;
      if (cachedProfile != null && !_hasIdentity(state)) {
        await _rememberSessionUser(cachedProfile, generation: generation);
        if (generation != _sessionGeneration || !mounted) return;
        state = cachedProfile;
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

    if (generation != _sessionGeneration || !mounted) return;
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
    final generation = _sessionGeneration;
    final firstLoad = !_hasIdentity(state);
    if (firstLoad) {
      Future.microtask(() {
        if (!mounted) return;
        _ref.read(profileHeaderLoadingProvider.notifier).state = true;
      });
    }
    try {
      final user = await _profileRepository.fetchProfile();
      if (seq != _fetchSeq || generation != _sessionGeneration) return;
      await _rememberSessionUser(user, generation: generation);
      if (seq != _fetchSeq || generation != _sessionGeneration || !mounted) {
        return;
      }
      state = user;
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

  Future<void> updateProfile(UserProfileModel profile) async {
    final generation = _sessionGeneration;
    await _rememberSessionUser(profile, generation: generation);
    if (generation != _sessionGeneration || !mounted) return;
    state = profile;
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
    _ref.read(listSnapshotStoreProvider).clear();
    _ref.invalidate(userProfileProvider);
    _ref.invalidate(cachedUserProfileProvider);
  }

  Future<void> _rememberSessionUser(
    UserProfileModel profile, {
    required int generation,
  }) async {
    final id = profile.id.trim();
    if (id.isEmpty || generation != _sessionGeneration) return;
    final preferences = _ref.read(sharedPreferencesProvider);
    final current = preferences.getString(LocalPrefs.sessionUserIdKey)?.trim();
    if (current != null && current.isNotEmpty && current != id) {
      _ref.read(listSnapshotStoreProvider).clear();
    }
    await preferences.setString(LocalPrefs.sessionUserIdKey, id);
    if (generation != _sessionGeneration || !mounted) return;
    _ref.read(currentUserIdProvider.notifier).state = id;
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

  /// Tokens are already revoked after deletion, so local session data must be
  /// cleared even when the logout API cannot succeed.
  Future<void> logoutAfterAccountDeletion() async {
    try {
      await _push.unregister();
    } catch (_) {}

    try {
      await _authApi.logout();
    } catch (_) {}

    await _clearLocalSession();
  }

  Future<void> _clearLocalSession() async {
    _sessionGeneration++;
    ++_fetchSeq;
    _activeFetch = null;
    await _secureStorage.clearToken();
    final preferences = _ref.read(sharedPreferencesProvider);
    await preferences.remove(LocalPrefs.sessionUserIdKey);
    await preferences.remove(LocalPrefs.inboxCacheKey);
    await preferences.remove(LocalPrefs.inboxUnreadCountKey);
    await preferences.remove(LocalPrefs.chatCacheKey);
    await preferences.remove(LocalPrefs.botChatCacheKey);
    await preferences.remove(LocalPrefs.staffChatCacheKey);
    await preferences.remove('pay_bill_favorites_v1');
    await ListSnapshotStore(preferences).clear();
    _ref.read(currentUserIdProvider.notifier).state = null;
    _ref.read(sessionClockProvider).clearAuthentication();
    _ref.read(boundBroadbandProvider.notifier).state = null;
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
