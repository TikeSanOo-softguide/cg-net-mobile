class PackageModel {
  const PackageModel({
    required this.id,
    required this.name,
    required this.speed,
    required this.price,
    required this.currency,
    required this.billingCycle,
    required this.dataLimit,
    required this.isCurrent,
    required this.features,
    this.imageUrl,
    this.recommended = false,
    this.termMonths,
    this.localizedName,
    this.localizedLine,
    this.displayColor,
  });

  final String id;
  final String name;
  final String speed;
  final num price;
  final String currency;
  final String billingCycle;
  final String dataLimit;
  final bool isCurrent;
  final List<String> features;
  final String? imageUrl;
  final bool recommended;
  final int? termMonths;
  final Map<String, String>? localizedName;
  final Map<String, String>? localizedLine;

  /// CMS template color, such as `#123456`. Null when the catalog has none.
  final String? displayColor;

  /// Typed catalog row from `GET /web-app/products/cg-net`.
  factory PackageModel.fromCgNetProduct(Map<String, dynamic> json) {
    final providerName = json['productName']?.toString() ?? '';
    final providerLine = json['productLine']?.toString() ?? '';
    final names = _localizedCatalogMap(
      en: json['productNameEn'],
      my: json['productNameMy'],
      zh: json['productNameZh'],
      fallback: providerName,
    );
    final lines = _localizedCatalogMap(
      en: json['productLineEn'],
      my: json['productLineMy'],
      zh: json['productLineZh'],
      fallback: providerLine,
    );
    final productPrice = json['productPrice'];

    return PackageModel(
      id: json['productID']?.toString() ?? '',
      name: names['en']!.isNotEmpty ? names['en']! : providerName,
      speed: json['productSpeed']?.toString() ?? '',
      price: productPrice is num
          ? productPrice
          : num.tryParse('$productPrice') ?? 0,
      currency: providerLine,
      billingCycle: json['monthCycleUnit']?.toString() ?? '',
      dataLimit: json['totalData']?.toString() ?? '',
      isCurrent: false,
      features: const [],
      recommended: json['isSpecial'] == true,
      termMonths: int.tryParse('${json['monthCycle'] ?? ''}'),
      localizedName: names,
      localizedLine: lines,
      displayColor: _catalogText(json['displayColor']),
    );
  }

  factory PackageModel.fromJson(Map<String, dynamic> json) {
    final speedValue = switch (json['speed']) {
      String value => value,
      Map value => (value['mbps']?.toString() ?? ''),
      _ => '',
    };
    final termMonths = switch (json['term']) {
      Map value => int.tryParse(value['months']?.toString() ?? ''),
      _ => null,
    };
    final network = json['network'];
    final nestedName =
        json['name'] ?? (network is Map ? network['name'] : null);
    final localizedName = switch (nestedName) {
      Map value => value.map(
          (key, item) => MapEntry(key.toString(), item?.toString() ?? ''),
        ),
      String value => {'en': value},
      _ => null,
    };
    final defaultName = localizedName?['en'] ??
        localizedName?['my'] ??
        localizedName?['zh'] ??
        json['name']?.toString() ??
        'Package';

    return PackageModel(
      id: json['id'].toString(),
      name: defaultName,
      speed: speedValue,
      price: json['price'] is num
          ? json['price'] as num
          : num.tryParse('${json['price'] ?? 0}') ?? 0,
      currency: json['currency']?.toString() ?? 'Pts',
      billingCycle: json['billing_cycle']?.toString() ?? 'month',
      dataLimit: json['data_limit']?.toString() ?? '',
      isCurrent: json['is_current'] as bool? ?? false,
      features: (json['features'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      imageUrl: json['image_url']?.toString(),
      recommended: json['recommended'] == true,
      termMonths: termMonths,
      localizedName: localizedName,
      localizedLine: null,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'speed': speed,
        'price': price,
        'currency': currency,
        'billing_cycle': billingCycle,
        'data_limit': dataLimit,
        'is_current': isCurrent,
        'features': features,
        'image_url': imageUrl,
        'recommended': recommended,
        'term_months': termMonths,
      };

  String get formattedPrice => '$currency ${price.toStringAsFixed(0)}';

  String nameFor(String locale) =>
      _textForLocale(localizedName, locale) ?? name;

  String lineFor(String locale) =>
      _textForLocale(localizedLine, locale) ?? currency;

  String labelFor(String locale) {
    final network = nameFor(locale);
    final speedLabel = speed.trim().isEmpty ? '' : '$speed Mbps';
    final termLabel = termMonths == null ? '' : '${termMonths}m';
    return [
      network,
      speedLabel,
      termLabel,
    ].where((part) => part.isNotEmpty).join(' · ');
  }
}

String? _catalogText(Object? value) {
  final text = value?.toString().trim() ?? '';
  return text.isEmpty ? null : text;
}

Map<String, String> _localizedCatalogMap({
  required Object? en,
  required Object? my,
  required Object? zh,
  required String fallback,
}) {
  return {
    'en': _catalogText(en) ?? fallback,
    'my': _catalogText(my) ?? fallback,
    'zh': _catalogText(zh) ?? fallback,
  };
}

String? _textForLocale(Map<String, String>? values, String locale) {
  if (values == null || values.isEmpty) return null;
  final code = locale.trim().toLowerCase();
  final direct = values[code]?.trim();
  if (direct != null && direct.isNotEmpty) return direct;
  for (final key in ['en', 'zh', 'my']) {
    final value = values[key]?.trim();
    if (value != null && value.isNotEmpty) return value;
  }
  return null;
}
