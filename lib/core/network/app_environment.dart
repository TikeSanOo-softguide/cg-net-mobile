/// Resolves API and Reverb settings without embedding a production hostname.
/// Release builds need HTTPS `API_BASE_URL` and `REVERB_APP_KEY` via
/// `--dart-define` (or `--dart-define-from-file`). Reverb host/port/scheme are
/// derived from that API URL unless overridden. The configured default Reverb
/// app key is only used for development builds.
class AppEnvironment {
  AppEnvironment._();

  static bool isHttpsUrl(String url) {
    final uri = Uri.tryParse(url.trim());
    return uri != null &&
        uri.scheme.toLowerCase() == 'https' &&
        uri.host.isNotEmpty;
  }

  static String resolveBaseUrl({
    required bool isRelease,
    required String apiBaseUrlOverride,
    required String appEnv,
    required String devBaseUrl,
  }) {
    final override = apiBaseUrlOverride.trim();
    if (override.isNotEmpty) {
      return _validateAndNormalizeBaseUrl(
        override,
        source: 'API_BASE_URL',
        requireHttps: isRelease,
      );
    }
    if (isRelease) {
      throw StateError(
        'Release builds require --dart-define=API_BASE_URL=https://<host>/api',
      );
    }
    if (appEnv == 'dev') {
      final dev = devBaseUrl.trim();
      if (dev.isEmpty) {
        throw StateError(
          'Set --dart-define=DEV_API_BASE_URL=http://<host>:8080/api '
          'or --dart-define=API_BASE_URL=... for APP_ENV=dev',
        );
      }
      return _validateAndNormalizeBaseUrl(
        dev,
        source: 'DEV_API_BASE_URL',
        requireHttps: false,
      );
    }
    throw StateError(
      'Set --dart-define=API_BASE_URL=https://<host>/api for APP_ENV=$appEnv',
    );
  }

  static String _validateAndNormalizeBaseUrl(
    String raw, {
    required String source,
    required bool requireHttps,
  }) {
    final uri = Uri.tryParse(raw);
    if (uri == null || uri.host.isEmpty) {
      throw StateError(
        '$source must be a valid URL, e.g. https://<host>/api',
      );
    }
    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') {
      throw StateError('$source must use http:// or https://');
    }
    if (requireHttps && scheme != 'https') {
      throw StateError(
        'Release API_BASE_URL must be an https:// URL. '
        'Pass --dart-define=API_BASE_URL=https://<host>/api',
      );
    }
    if (uri.hasQuery || uri.hasFragment) {
      throw StateError('$source must not include a query or fragment');
    }
    final path = uri.path
        .replaceAll(RegExp(r'/+'), '/')
        .replaceFirst(RegExp(r'/+$'), '');
    return uri.replace(scheme: scheme, path: path).toString();
  }

  static String resolveReverbHost({
    required bool isRelease,
    required String hostOverride,
    required String apiBaseUrl,
  }) {
    final override = hostOverride.trim();
    if (override.isNotEmpty) return override;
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
    final override = schemeOverride.trim().toLowerCase();
    if (isRelease) {
      if (override.isNotEmpty && override != 'https') {
        throw StateError(
          'Release REVERB_SCHEME must be https. '
          'Pass --dart-define=REVERB_SCHEME=https',
        );
      }
      return 'https';
    }
    if (override.isNotEmpty) {
      if (override != 'http' && override != 'https') {
        throw StateError('REVERB_SCHEME must be http or https');
      }
      return override;
    }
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
    if (portOverride != 0) {
      if (portOverride < 1 || portOverride > 65535) {
        throw StateError('REVERB_PORT must be between 1 and 65535');
      }
      return portOverride;
    }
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
    required String defaultAppKey,
  }) {
    final override = keyOverride.trim();
    if (override.isNotEmpty) return override;
    if (isRelease) {
      throw StateError(
        'Release builds require --dart-define=REVERB_APP_KEY=<key>',
      );
    }
    return defaultAppKey.trim();
  }
}
