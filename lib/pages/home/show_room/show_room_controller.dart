import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../data/show_room/show_room_repository.dart';
import '../../../models/show_room_model/show_room_model.dart';

class ShowRoomListController
    extends StateNotifier<AsyncValue<List<ShowRoom>>> {
  ShowRoomListController(this._repository, this._setOffline)
      : super(const AsyncValue.loading()) {
    final cached = _repository.readCachedShowRooms();
    if (cached != null) {
      state = AsyncValue.data(cached);
      load(silent: true);
    } else {
      load();
    }
  }

  final ShowRoomRepository _repository;
  final void Function(bool offline) _setOffline;
  CancelToken? _cancel;

  /// [silent] keeps the current list visible, e.g. for pull-to-refresh.
  /// [rethrowOffline] lets the network-recovery queue try again later.
  Future<void> load({bool silent = false, bool rethrowOffline = false}) async {
    _cancel?.cancel();
    final cancelToken = CancelToken();
    _cancel = cancelToken;
    if (!silent || !state.hasValue) state = const AsyncValue.loading();
    try {
      final rooms = await _repository.fetchShowRooms(cancelToken: cancelToken);
      if (!mounted || cancelToken.isCancelled) return;
      _setOffline(false);
      state = AsyncValue.data(rooms);
    } on ApiException catch (error, stackTrace) {
      if (!mounted || error.failure == ApiFailure.cancelled) return;
      if (error.failure == ApiFailure.offline) {
        final cached = state.valueOrNull ?? _repository.readCachedShowRooms();
        if (cached != null) {
          _setOffline(true);
          state = AsyncValue.data(cached);
          if (rethrowOffline) throw const ApiException(ApiFailure.offline);
          return;
        }
        _setOffline(true);
        state = AsyncValue.error(
          const ApiException(ApiFailure.offline),
          stackTrace,
        );
        if (rethrowOffline) throw const ApiException(ApiFailure.offline);
        return;
      }
      if (state.hasValue) return;
      _setOffline(false);
      state = AsyncValue.error(error, stackTrace);
    }
  }

  @override
  void dispose() {
    _cancel?.cancel();
    super.dispose();
  }
}

final showRoomsControllerProvider = StateNotifierProvider.autoDispose<
    ShowRoomListController, AsyncValue<List<ShowRoom>>>((ref) {
  return ShowRoomListController(
    ref.watch(showRoomRepositoryProvider),
    (offline) => ref.read(showRoomsOfflineProvider.notifier).state = offline,
  );
});
