import 'package:cg_net_mobile/core/network/app_environment.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppEnvironment.resolveBaseUrl', () {
    test('uses the HTTPS override in release', () {
      expect(
        AppEnvironment.resolveBaseUrl(
          isRelease: true,
          apiBaseUrlOverride: 'https://api.example.com/api',
          appEnv: 'dev',
          devBaseUrl: 'http://192.168.0.1:8080/api',
        ),
        'https://api.example.com/api',
      );
    });

    test('rejects a release override that is not HTTPS', () {
      expect(
        () => AppEnvironment.resolveBaseUrl(
          isRelease: true,
          apiBaseUrlOverride: 'http://192.168.0.1:8080/api',
          appEnv: 'prod',
          devBaseUrl: 'http://192.168.0.1:8080/api',
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('does not fall back to the development URL in release', () {
      expect(
        () => AppEnvironment.resolveBaseUrl(
          isRelease: true,
          apiBaseUrlOverride: '',
          appEnv: 'dev',
          devBaseUrl: 'https://staging.example.com/api',
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('keeps the development URL for debug builds', () {
      expect(
        AppEnvironment.resolveBaseUrl(
          isRelease: false,
          apiBaseUrlOverride: '',
          appEnv: 'dev',
          devBaseUrl: 'https://staging.example.com/api',
        ),
        'https://staging.example.com/api',
      );
    });

    test('normalizes repeated and trailing slashes in the base URL', () {
      expect(
        AppEnvironment.resolveBaseUrl(
          isRelease: true,
          apiBaseUrlOverride: ' https://api.example.com//api/ ',
          appEnv: 'prod',
          devBaseUrl: '',
        ),
        'https://api.example.com/api',
      );
    });

    test('rejects malformed or unsupported base URLs', () {
      expect(
        () => AppEnvironment.resolveBaseUrl(
          isRelease: false,
          apiBaseUrlOverride: 'not-a-url',
          appEnv: 'dev',
          devBaseUrl: '',
        ),
        throwsA(isA<StateError>()),
      );
      expect(
        () => AppEnvironment.resolveBaseUrl(
          isRelease: false,
          apiBaseUrlOverride: 'ftp://api.example.com/api',
          appEnv: 'dev',
          devBaseUrl: '',
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('requires API_BASE_URL for non-dev environments', () {
      expect(
        () => AppEnvironment.resolveBaseUrl(
          isRelease: false,
          apiBaseUrlOverride: '',
          appEnv: 'staging',
          devBaseUrl: 'https://staging.example.com/api',
        ),
        throwsA(isA<StateError>()),
      );
    });
  });

  group('AppEnvironment Reverb', () {
    test('defaults to WSS on 443 in release when host is provided', () {
      expect(
        AppEnvironment.resolveReverbScheme(
          isRelease: true,
          schemeOverride: '',
        ),
        'https',
      );
      expect(
        AppEnvironment.resolveReverbPort(
          isRelease: true,
          portOverride: 0,
        ),
        443,
      );
    });

    test('inherits Reverb host from API_BASE_URL in release', () {
      expect(
        AppEnvironment.resolveReverbHost(
          isRelease: true,
          hostOverride: '',
          apiBaseUrl: 'https://api.example.com/api',
        ),
        'api.example.com',
      );
    });

    test('requires a Reverb host in release when API URL has none', () {
      expect(
        () => AppEnvironment.resolveReverbHost(
          isRelease: true,
          hostOverride: '',
          apiBaseUrl: '',
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('requires an explicit Reverb app key in release', () {
      expect(
        () => AppEnvironment.resolveReverbAppKey(
          isRelease: true,
          keyOverride: '',
          defaultAppKey: 'configured-reverb-key',
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('uses the configured default Reverb app key in debug', () {
      expect(
        AppEnvironment.resolveReverbAppKey(
          isRelease: false,
          keyOverride: '',
          defaultAppKey: 'configured-reverb-key',
        ),
        'configured-reverb-key',
      );
    });

    test('prefers the Reverb app key override in release', () {
      expect(
        AppEnvironment.resolveReverbAppKey(
          isRelease: true,
          keyOverride: 'release-override',
          defaultAppKey: 'configured-reverb-key',
        ),
        'release-override',
      );
    });

    test('requires a key if release has no override or default', () {
      expect(
        () => AppEnvironment.resolveReverbAppKey(
          isRelease: true,
          keyOverride: '',
          defaultAppKey: '',
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('rejects a non-HTTPS Reverb scheme in release', () {
      expect(
        () => AppEnvironment.resolveReverbScheme(
          isRelease: true,
          schemeOverride: 'http',
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('keeps HTTP development defaults', () {
      expect(
        AppEnvironment.resolveReverbScheme(
          isRelease: false,
          schemeOverride: '',
          apiBaseUrl: 'http://192.168.0.1:8080/api',
        ),
        'http',
      );
      expect(
        AppEnvironment.resolveReverbPort(
          isRelease: false,
          portOverride: 0,
          apiBaseUrl: 'http://192.168.0.1:8080/api',
        ),
        8081,
      );
    });

    test('inherits HTTPS scheme and port from a remote API URL', () {
      expect(
        AppEnvironment.resolveReverbScheme(
          isRelease: false,
          schemeOverride: '',
          apiBaseUrl: 'https://staging.example.com:48443/api',
        ),
        'https',
      );
      expect(
        AppEnvironment.resolveReverbPort(
          isRelease: false,
          portOverride: 0,
          apiBaseUrl: 'https://staging.example.com:48443/api',
        ),
        48443,
      );
      expect(
        AppEnvironment.resolveReverbPort(
          isRelease: false,
          portOverride: 0,
          apiBaseUrl: 'https://staging.example.com/api',
        ),
        443,
      );
    });

    test('rejects unsupported schemes and out-of-range ports', () {
      expect(
        () => AppEnvironment.resolveReverbScheme(
          isRelease: false,
          schemeOverride: 'ws',
          apiBaseUrl: 'http://192.168.0.1:8080/api',
        ),
        throwsA(isA<StateError>()),
      );
      expect(
        () => AppEnvironment.resolveReverbPort(
          isRelease: false,
          portOverride: 70000,
          apiBaseUrl: 'http://192.168.0.1:8080/api',
        ),
        throwsA(isA<StateError>()),
      );
    });
  });
}
