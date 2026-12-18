import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/promotion/promotion_repository.dart';
import '../../../models/user_model/user_model.dart';
import '../inbox_list/inbox_list_controller.dart';

final inboxDetailControllerProvider =
    Provider.family<AsyncValue<InboxMessageModel>, String>((ref, id) {
  final catalogId = promotionCatalogId(id);
  if (catalogId != null) {
    return ref.watch(promotionDetailProvider(catalogId)).whenData(
          (promotion) => promotion.toInboxMessage(),
        );
  }

  final campaign = _campaignReference(id);
  final listAsync = ref.watch(inboxListControllerProvider);
  return listAsync.whenData((list) {
    if (campaign != null) {
      return list.firstWhere(
        (message) =>
            message.actionType == campaign.$1 &&
            message.actionId == campaign.$2,
        orElse: () => _fallbackMessage(id),
      );
    }

    return list.firstWhere(
      (m) => m.id == id,
      orElse: () => _fallbackMessage(id),
    );
  });
});

(String, String)? _campaignReference(String id) {
  const prefix = 'campaign-';
  if (!id.startsWith(prefix)) return null;

  final reference = id.substring(prefix.length);
  for (final actionType in ['announcement', 'promotion']) {
    final actionPrefix = '$actionType-';
    if (reference.startsWith(actionPrefix)) {
      final actionId = reference.substring(actionPrefix.length);
      if (actionId.isNotEmpty) return (actionType, actionId);
    }
  }
  return null;
}

InboxMessageModel _fallbackMessage(String id) {
  return InboxMessageModel(
    id: id,
    titleKey: 'inbox.detail_fallback_title',
    bodyKey: 'inbox.detail_fallback_body',
    createdAt: DateTime.now(),
    category: InboxCategory.system,
  );
}
