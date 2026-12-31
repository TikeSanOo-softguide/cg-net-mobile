import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/loading_helper.dart';
import '../../../data/notification_preferences/notification_preferences_repository.dart';
import '../../../models/notification_preferences_model/notification_preferences_model.dart';

class NotificationPreferencesController
    extends AsyncNotifier<NotificationPreferencesModel> {
  int _saveRevision = 0;

  @override
  Future<NotificationPreferencesModel> build() {
    final repository = ref.watch(notificationPreferencesRepositoryProvider);
    return LoadingHelper.runWithLoading(repository.fetch);
  }

  Future<void> setAnnouncements(bool value) {
    return _save(state.requireValue.copyWith(announcements: value));
  }

  Future<void> setSystem(bool value) {
    return _save(state.requireValue.copyWith(system: value));
  }

  Future<void> setPromotion(bool value) {
    return _save(state.requireValue.copyWith(promotion: value));
  }

  Future<void> setGeneral(bool value) {
    return _save(state.requireValue.copyWith(general: value));
  }

  Future<void> reload() async {
    final previous = state.valueOrNull;
    if (previous == null) {
      state = const AsyncLoading();
    }
    state = await AsyncValue.guard(
      () => LoadingHelper.runWithLoading(
        () => ref.read(notificationPreferencesRepositoryProvider).fetch(),
      ),
    );
  }

  Future<void> _save(NotificationPreferencesModel updated) async {
    final previous = state.requireValue;
    final revision = ++_saveRevision;
    state = AsyncData(updated);
    try {
      final canonical = await ref
          .read(notificationPreferencesRepositoryProvider)
          .update(updated);
      if (revision == _saveRevision && canonical != null) {
        state = AsyncData(canonical);
      }
    } catch (_) {
      if (revision == _saveRevision) {
        state = AsyncData(previous);
      }
      rethrow;
    }
  }
}

final notificationPreferencesControllerProvider = AsyncNotifierProvider<
    NotificationPreferencesController, NotificationPreferencesModel>(
  NotificationPreferencesController.new,
);
