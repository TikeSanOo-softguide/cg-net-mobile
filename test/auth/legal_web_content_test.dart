import 'package:cg_net_mobile/pages/auth/legal_web_content.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('builds legal document URLs with the selected language', () {
    expect(
      legalUrlForLocale('/privacy-policy', 'my'),
      'https://wallet.chenguangnetwork.com/privacy-policy?lang=my',
    );
    expect(
      legalUrlForLocale('/terms-of-service', 'zh'),
      'https://wallet.chenguangnetwork.com/terms-of-service?lang=zh',
    );
  });

  test('allows only HTTPS URLs for the approved legal host', () {
    expect(
      isAllowedLegalWebUrl(
        Uri.parse('https://wallet.chenguangnetwork.com/privacy-policy'),
      ),
      isTrue,
    );
    expect(
      isAllowedLegalWebUrl(
        Uri.parse('https://wallet.chenguangnetwork.com/terms-of-service'),
      ),
      isTrue,
    );
  });

  test('rejects unsafe schemes and lookalike hosts', () {
    expect(
      isAllowedLegalWebUrl(
          Uri.parse('http://wallet.chenguangnetwork.com/privacy')),
      isFalse,
    );
    expect(
      isAllowedLegalWebUrl(Uri.parse('javascript:alert(1)')),
      isFalse,
    );
    expect(
      isAllowedLegalWebUrl(Uri.parse('data:text/html,<h1>test</h1>')),
      isFalse,
    );
    expect(
      isAllowedLegalWebUrl(Uri.parse('file:///etc/passwd')),
      isFalse,
    );
    expect(
      isAllowedLegalWebUrl(
        Uri.parse('https://wallet.chenguangnetwork.com.evil.test/privacy'),
      ),
      isFalse,
    );
  });

  test('rejects URLs with credentials or non-default HTTPS ports', () {
    expect(
      isAllowedLegalWebUrl(
        Uri.parse(
          'https://user:password@wallet.chenguangnetwork.com/privacy',
        ),
      ),
      isFalse,
    );
    expect(
      isAllowedLegalWebUrl(
        Uri.parse('https://wallet.chenguangnetwork.com:8443/privacy'),
      ),
      isFalse,
    );
  });

  test('allows approved external HTTPS destinations for browser launch', () {
    expect(
      isExternalLaunchUrl(Uri.parse('https://example.com/support')),
      isTrue,
    );
    expect(
      isExternalLaunchUrl(Uri.parse('http://example.com/support')),
      isFalse,
    );
    expect(
      isExternalLaunchUrl(
        Uri.parse('javascript:alert(1)'),
      ),
      isFalse,
    );
  });
}
