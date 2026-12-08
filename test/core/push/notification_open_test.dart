import 'package:cg_net_mobile/core/push/notification_open.dart';
import 'package:cg_net_mobile/core/router/route_names/route_names.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('pay bill and package notifications open history', () {
    expect(notificationOpensHistory('bill_payment'), isTrue);
    expect(notificationOpensHistory('package_order'), isTrue);
    expect(notificationOpenRoute('bill_payment'), RouteNames.history);
    expect(notificationOpenRoute('package_order'), RouteNames.history);
  });

  test('other notifications open inbox', () {
    expect(notificationOpensHistory('announcement'), isFalse);
    expect(notificationOpensHistory('promotion'), isFalse);
    expect(notificationOpensHistory(null), isFalse);
    expect(notificationOpenRoute('announcement'), RouteNames.inboxList);
    expect(notificationOpenRoute(null), RouteNames.inboxList);
  });
}
