/// Resolves API and Reverb settings without embedding a production hostname.
/// Release builds need HTTPS `API_BASE_URL` and `REVERB_APP_KEY` via
/// `--dart-define`. Reverb host/port/scheme are derived from that API URL
/// unless overridden.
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
    final host = Uri.tryParse(apiBaseUrl)?.host ?? '';
    if (host.isNotEmpty) return host;
    if (isRelease) {
      throw StateError(
        'Release builds require --dart-define=REVERB_HOST=<hostname> '
        'or an API_BASE_URL that includes a host',
      );
    }
    return '';
  }

  static String resolveReverbScheme({
    required bool isRelease,
    required String schemeOverride,
    String apiBaseUrl = '',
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
    // When the API is already HTTPS (remote/staging), match WSS instead of
    // the local Reverb default (http://…:8081).
    final apiUri = Uri.tryParse(apiBaseUrl);
    if (apiUri != null && apiUri.scheme == 'https') return 'https';
    return 'http';
  }

  static int resolveReverbPort({
    required bool isRelease,
    required int portOverride,
    String apiBaseUrl = '',
  }) {
    if (portOverride > 0) return portOverride;
    // Local HTTP API keeps a separate Reverb port (8081). HTTPS API URLs
    // usually terminate WebSockets on the same host/port as the reverse proxy.
    final apiUri = Uri.tryParse(apiBaseUrl);
    if (apiUri != null && apiUri.scheme == 'https') {
      return apiUri.hasPort ? apiUri.port : 443;
    }
    if (isRelease) return 443;
    return 8081;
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
