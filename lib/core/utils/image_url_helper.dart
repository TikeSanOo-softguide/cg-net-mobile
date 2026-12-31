import '../network/api_endpoints/api_endpoints.dart';

class ImageUrlHelper {
  ImageUrlHelper._();

  static String? resolve(
    Map item, {
    String language = 'en',
  }) {
    final languageKey = switch (language) {
      'my' => 'my',
      'zh' => 'zh',
      _ => 'en',
    };

    final raw = [
      item['image_url_$languageKey'],
      item['image_url_en'],
      item['image_url_zh'],
      item['image_url_my'],
      item['image_url'],
    ].map((value) => value?.toString().trim()).firstWhere(
          (value) => value != null && value.isNotEmpty,
          orElse: () => null,
        );

    if (raw == null) {
      return null;
    }

    try {
      final baseUri = Uri.parse(ApiEndpoints.baseUrl);
      final imageUri = Uri.tryParse(raw);
      if (imageUri != null &&
          (imageUri.scheme == 'http' || imageUri.scheme == 'https')) {
        if (!_isLoopbackHost(imageUri.host)) return raw;
        return imageUri
            .replace(
              scheme: baseUri.scheme,
              host: baseUri.host,
              port: baseUri.hasPort ? baseUri.port : null,
            )
            .toString();
      }

      final origin = baseUri.origin;

      var path = raw.startsWith('/') ? raw : '/$raw';

      if (!path.startsWith('/storage/')) {
        path = '/storage$path';
      }

      return '$origin$path';
    } catch (_) {
      return raw;
    }
  }

  static bool _isLoopbackHost(String host) {
    final normalized = host.toLowerCase();
    return normalized == 'localhost' ||
        normalized == '::1' ||
        normalized == '[::1]' ||
        normalized == '0.0.0.0' ||
        RegExp(r'^127(?:\.\d{1,3}){3}$').hasMatch(normalized);
  }
}
