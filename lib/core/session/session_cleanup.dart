import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../pages/home/home/bound_broadband_provider.dart';

/// Drops process-lifetime bound-account state so the next user cannot inherit it.
void clearBoundBroadband(Ref ref) {
  ref.read(boundBroadbandProvider.notifier).state = null;
}
