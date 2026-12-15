import 'package:cg_net_mobile/core/network/session_clock.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('expire bumps clearGeneration so in-memory profile can be dropped', () {
    final clock = SessionClock();

    expect(clock.clearGeneration, 0);
    expect(clock.expiredByUnauthorized, isFalse);

    clock.expire();

    expect(clock.clearGeneration, 1);
    expect(clock.expiredByUnauthorized, isTrue);
    expect(clock.consumeUnauthorizedExpiration(), isTrue);
    expect(clock.expiredByUnauthorized, isFalse);
    expect(clock.clearGeneration, 1);
  });
}
