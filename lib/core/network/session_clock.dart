import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class SessionClock extends ChangeNotifier {
  bool _expiredByUnauthorized = false;
  int _clearGeneration = 0;

  bool get expiredByUnauthorized => _expiredByUnauthorized;

  /// Bumps on every 401-driven expiry so in-memory profile can be dropped.
  int get clearGeneration => _clearGeneration;

  void expire() {
    _expiredByUnauthorized = true;
    _clearGeneration++;
    notifyListeners();
  }

  bool consumeUnauthorizedExpiration() {
    if (!_expiredByUnauthorized) return false;
    _expiredByUnauthorized = false;
    return true;
  }
}

final sessionClockProvider = ChangeNotifierProvider<SessionClock>((ref) {
  return SessionClock();
});
