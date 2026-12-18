import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../data/social_link/social_link_repository.dart';
import '../../../models/social_link_model/social_link_model.dart';

class SocialLinksController
    extends StateNotifier<AsyncValue<List<SocialLink>>> {
  SocialLinksController(this._repository) : super(const AsyncValue.loading()) {
    final cached = _repository.readCachedSocialLinks();
    if (cached != null) {
      state = AsyncValue.data(cached);
      load(silent: true);
    } else {
      load();
    }
  }

  final SocialLinkRepository _repository;
  CancelToken? _cancel;

  Future<void> load({bool silent = false}) async {
    _cancel?.cancel();
    final cancelToken = CancelToken();
    _cancel = cancelToken;
    if (!silent || !state.hasValue) state = const AsyncValue.loading();

    try {
      final links = await _repository.fetchSocialLinks(
        cancelToken: cancelToken,
      );
      if (!mounted || cancelToken.isCancelled) return;
      state = AsyncValue.data(links);
    } on ApiException catch (error, stackTrace) {
      if (!mounted || error.failure == ApiFailure.cancelled || state.hasValue) {
        return;
      }
      state = AsyncValue.error(error, stackTrace);
    } on FormatException catch (error, stackTrace) {
      if (!mounted || state.hasValue) return;
      state = AsyncValue.error(error, stackTrace);
    }
  }

  @override
  void dispose() {
    _cancel?.cancel();
    super.dispose();
  }
}

final socialLinksControllerProvider = StateNotifierProvider.autoDispose<
    SocialLinksController, AsyncValue<List<SocialLink>>>((ref) {
  return SocialLinksController(ref.watch(socialLinkRepositoryProvider));
});
