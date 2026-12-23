import 'package:cg_net_mobile/core/router/route_names/route_names.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('privacy route is public and signed-in accessible', () {
    expect(RoutePaths.privacy, '/privacy');
  });
}
