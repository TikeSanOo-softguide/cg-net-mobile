/// Resolves API and Reverb settings without embedding a production hostname.
/// Release builds must receive HTTPS values via `--dart-define`.
class AppEnvironment {
  AppEnvironment._();

  static bool isHttpsUrl(String url) {
    final uri = Uri.tryParse(url);
    return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty;
  }

  static String resolveBaseUrl({
    required bool isRelease,
    required String apiBaseUrlOverride,
    required String appEnv,
    required String devBaseUrl,
  }) {
    if (apiBaseUrlOverride.isNotEmpty) {
      if (isRelease && !isHttpsUrl(apiBaseUrlOverride)) {
        throw StateError(
          'Release API_BASE_URL must be an https:// URL. '
          'Pass --dart-define=API_BASE_URL=https://<host>/api',
        );
      }
      return apiBaseUrlOverride;
    }
    if (isRelease) {
      throw StateError(
        'Release builds require --dart-define=API_BASE_URL=https://<host>/api',
      );
    }
    if (appEnv == 'dev') return devBaseUrl;
    throw StateError(
      'Set --dart-define=API_BASE_URL=https://<host>/api for APP_ENV=$appEnv',
    );
  }

  static String resolveReverbHost({
    required bool isRelease,
    required String hostOverride,
    required String apiBaseUrl,
  }) {
    if (hostOverride.isNotEmpty) return hostOverride;
    if (isRelease) {
      throw StateError(
        'Release builds require --dart-define=REVERB_HOST=<hostname>',
      );
    }
    return Uri.parse(apiBaseUrl).host;
  }

  static String resolveReverbScheme({
    required bool isRelease,
    required String schemeOverride,
  }) {
    if (isRelease) {
      if (schemeOverride.isNotEmpty && schemeOverride != 'https') {
        throw StateError(
          'Release REVERB_SCHEME must be https. '
          'Pass --dart-define=REVERB_SCHEME=https',
        );
      }
      return 'https';
    }
    if (schemeOverride.isNotEmpty) return schemeOverride;
    return 'http';
  }

  static int resolveReverbPort({
    required bool isRelease,
    required int portOverride,
  }) {
    if (portOverride > 0) return portOverride;
    return isRelease ? 443 : 8081;
  }

  static String resolveReverbAppKey({
    required bool isRelease,
    required String keyOverride,
    required String devDefault,
  }) {
    if (keyOverride.isNotEmpty) return keyOverride;
    if (isRelease) {
      throw StateError(
        'Release builds require --dart-define=REVERB_APP_KEY=<key>',
      );
    }
    return devDefault;
  }
}
