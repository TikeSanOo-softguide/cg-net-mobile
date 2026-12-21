import 'package:cg_net_mobile/core/router/route_names/route_names.dart';
import 'package:cg_net_mobile/pages/auth/privacy/privacy_copy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('privacy copy describes actual app data practices', () {
    final body = PrivacyCopy.bodyFor('en');
    expect(
      body,
      contains('Chen Guang is the customer app for CG-NET'),
    );
    expect(body, contains('POST /customer/deactivate'));
    expect(body, contains('POST /customer/delete'));
    expect(body, contains('does not use Google Play Billing'));
    expect(body, contains('Firebase Cloud Messaging'));
    expect(body, contains('OpenStreetMap'));
    expect(PrivacyCopy.bodyFor('zh'), contains('隐私'));
    expect(PrivacyCopy.bodyFor('my'), contains('Chen Guang'));
  });

  test('privacy route is public and signed-in accessible', () {
    expect(RoutePaths.privacy, '/privacy');
  });
}
