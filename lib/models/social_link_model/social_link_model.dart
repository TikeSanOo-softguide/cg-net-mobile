class SocialLink {
  const SocialLink({
    required this.id,
    required this.platform,
    required this.url,
  });

  final int id;
  final String platform;
  final String url;

  factory SocialLink.fromJson(Map<String, dynamic> json) {
    final id = switch (json['id']) {
      final int value => value,
      final num value => value.toInt(),
      final String value => int.tryParse(value),
      _ => null,
    };
    final platform = json['platform']?.toString().trim() ?? '';
    final url = json['url']?.toString().trim() ?? '';
    if (id == null || platform.isEmpty || url.isEmpty) {
      throw FormatException('Invalid social link: $json');
    }

    return SocialLink(id: id, platform: platform, url: url);
  }
}
