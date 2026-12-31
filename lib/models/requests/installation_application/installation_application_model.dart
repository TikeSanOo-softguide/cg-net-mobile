import '../../../core/utils/image_url_helper.dart';

class InstallationApplicationModel {
  const InstallationApplicationModel({
    required this.id,
    required this.userId,
    this.productId,
    this.productName,
    this.packageDetail,
    required this.name,
    required this.address,
    required this.phone,
    required this.photos,
    required this.note,
    this.serviceType,
    this.ticketNumber,
    this.latitude,
    this.longitude,
    this.accuracyMeters,
    this.capturedAt,
    this.quantity = 1,
    this.status = 'under_review',
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final int userId;
  final String? serviceType;
  final String? ticketNumber;
  final double? latitude;
  final double? longitude;
  final double? accuracyMeters;
  final DateTime? capturedAt;
  final int quantity;
  final String? productId;
  final String? productName;
  final Map<String, dynamic>? packageDetail;
  final String name;
  final String? address;
  final String phone;
  final List<Map<String, dynamic>> photos;
  final String? note;
  final String status;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory InstallationApplicationModel.fromJson(
    Map<String, dynamic> json,
  ) {
    final data = json['data'] is Map
        ? Map<String, dynamic>.from(json['data'] as Map)
        : json;

    final rawPhotos = data['photos'];
    final photos = rawPhotos is List
        ? rawPhotos.whereType<Map>().map((photo) {
            final parsedPhoto = Map<String, dynamic>.from(photo);
            for (final key in ['image_url', 'url', 'path']) {
              final value = parsedPhoto[key]?.toString().trim() ?? '';
              if (value.isEmpty) continue;
              parsedPhoto[key] =
                  ImageUrlHelper.resolve({'image_url': value}) ?? value;
              break;
            }
            return parsedPhoto;
          }).toList()
        : <Map<String, dynamic>>[];
    final imageUrl = ImageUrlHelper.resolve({
          'image_url': data['image_url'],
        }) ??
        data['image_url']?.toString().trim();
    final detail = data['package_detail'] is Map
        ? Map<String, dynamic>.from(data['package_detail'] as Map)
        : null;

    return InstallationApplicationModel(
      id: data['id']?.toString() ?? '',
      userId: _toInt(data['user_id']) ?? 0,
      serviceType: _normalizeServiceType(data['service_type']),
      ticketNumber: data['ticket_number']?.toString(),
      latitude: _toNullableDouble(data['latitude']),
      longitude: _toNullableDouble(data['longitude']),
      accuracyMeters: _toNullableDouble(data['accuracy']),
      capturedAt: DateTime.tryParse(data['captured_at']?.toString() ?? ''),
      quantity: () {
        final parsed = _toInt(data['quantity'] ?? detail?['quantity']) ?? 1;
        return parsed.clamp(1, 20).toInt();
      }(),
      productId: detail?['product_id']?.toString() ??
          data['product_id']?.toString() ??
          data['productID']?.toString(),
      productName: detail?['product_name']?.toString() ??
          data['product_name']?.toString() ??
          data['productName']?.toString(),
      packageDetail: detail,
      name: data['contact_name']?.toString() ?? '',
      address: data['address']?.toString(),
      phone: data['contact_phone']?.toString() ?? '',
      photos: photos.isNotEmpty
          ? photos
          : imageUrl == null || imageUrl.isEmpty
              ? const []
              : [
                  {'image_url': imageUrl},
                ],
      note: data['note']?.toString(),
      status: data['status']?.toString() ?? 'under_review',
      createdAt: DateTime.tryParse(
        data['created_at']?.toString() ?? '',
      ),
      updatedAt: DateTime.tryParse(
        data['updated_at']?.toString() ?? '',
      ),
    );
  }

  InstallationApplicationModel copyWith({String? status}) {
    return InstallationApplicationModel(
      id: id,
      userId: userId,
      productId: productId,
      productName: productName,
      packageDetail: packageDetail,
      name: name,
      address: address,
      phone: phone,
      photos: photos,
      note: note,
      serviceType: serviceType,
      ticketNumber: ticketNumber,
      latitude: latitude,
      longitude: longitude,
      accuracyMeters: accuracyMeters,
      capturedAt: capturedAt,
      quantity: quantity,
      status: status ?? this.status,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'user_id': userId,
        'service_type': serviceType,
        'contact_name': name,
        'package_detail': packageDetail,
        'address': address,
        'contact_phone': phone,
        'photos': photos,
        'note': note,
        'latitude': _decimalString(latitude, 7),
        'longitude': _decimalString(longitude, 7),
        'accuracy': _decimalString(accuracyMeters, 2),
        'captured_at': capturedAt?.toUtc().toIso8601String(),
        'quantity': quantity,
        'status': status,
      };

  String productNameFor(String locale) => _localizedDetailValue(
        locale,
        keyPrefix: 'product_name',
        camelPrefix: 'productName',
        fallback: productName ?? '',
      );

  String productLineFor(String locale) => _localizedDetailValue(
        locale,
        keyPrefix: 'product_line',
        camelPrefix: 'productLine',
        fallback: packageDetail?['product_line']?.toString() ??
            packageDetail?['productLine']?.toString() ??
            '',
      );

  String _localizedDetailValue(
    String locale, {
    required String keyPrefix,
    required String camelPrefix,
    required String fallback,
  }) {
    final detail = packageDetail;
    if (detail == null) return fallback.trim();

    final code = locale.trim().toLowerCase();
    final snakeKey = switch (code) {
      'my' => '${keyPrefix}_my',
      'zh' => '${keyPrefix}_zh',
      _ => '${keyPrefix}_en',
    };
    final camelKey = switch (code) {
      'my' => '${camelPrefix}My',
      'zh' => '${camelPrefix}Zh',
      _ => '${camelPrefix}En',
    };

    final localized = detail[snakeKey]?.toString().trim() ??
        detail[camelKey]?.toString().trim() ??
        '';
    if (localized.isNotEmpty) return localized;

    final base = detail[keyPrefix]?.toString().trim() ??
        detail[camelPrefix]?.toString().trim() ??
        '';
    if (base.isNotEmpty) return base;
    return fallback.trim();
  }

  static String? _decimalString(double? value, int places) {
    if (value == null) return null;
    return value.toStringAsFixed(places);
  }

  static int? _toInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }

  static double _toDouble(Object? value) {
    if (value is double) return value;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0;
    return 0;
  }

  static double? _toNullableDouble(Object? value) {
    if (value is double) return value;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }
}

class InstallationApplicationOption {
  const InstallationApplicationOption({
    required this.productId,
    required this.productName,
    this.productSpeed,
    this.productLine = '',
    this.localizedName,
    this.localizedLine,
    this.productPrice = 0,
    this.monthCycle = 1,
    this.monthCycleUnit = '',
    this.installationFee = 0,
  });

  final String productId;
  final String productName;
  final String? productSpeed;
  final String productLine;
  final Map<String, String>? localizedName;
  final Map<String, String>? localizedLine;
  final double productPrice;
  final int monthCycle;
  final String monthCycleUnit;
  final double installationFee;

  factory InstallationApplicationOption.fromJson(
    Map<String, dynamic> json,
  ) {
    final productId = json['productID']?.toString() ??
        json['product_id']?.toString() ??
        json['id']?.toString();
    final productName = json['productName']?.toString() ??
        json['product_name']?.toString() ??
        json['contact_name']?.toString();
    final productSpeed =
        json['productSpeed']?.toString() ?? json['product_speed']?.toString();

    if (productId == null || productId.trim().isEmpty) {
      throw FormatException(
        'Invalid installation product: missing productID. '
        'Received keys: ${json.keys.toList()}',
      );
    }
    if (productName == null || productName.trim().isEmpty) {
      throw FormatException(
        'Invalid installation product: missing productName. '
        'Received keys: ${json.keys.toList()}',
      );
    }

    final trimmedSpeed = productSpeed?.trim();
    final productLine =
        (json['productLine'] ?? json['product_line'] ?? '').toString().trim();

    return InstallationApplicationOption(
      productId: productId,
      productName: productName,
      productSpeed:
          trimmedSpeed == null || trimmedSpeed.isEmpty ? null : trimmedSpeed,
      productLine: productLine,
      localizedName: _localizedCatalogMap(
        en: json['productNameEn'] ?? json['product_name_en'],
        my: json['productNameMy'] ?? json['product_name_my'],
        zh: json['productNameZh'] ?? json['product_name_zh'],
        fallback: productName,
      ),
      localizedLine: _localizedCatalogMap(
        en: json['productLineEn'] ?? json['product_line_en'],
        my: json['productLineMy'] ?? json['product_line_my'],
        zh: json['productLineZh'] ?? json['product_line_zh'],
        fallback: productLine,
      ),
      productPrice: InstallationApplicationModel._toDouble(
        json['productPrice'] ?? json['product_price'],
      ),
      monthCycle: InstallationApplicationModel._toInt(
              json['monthCycle'] ?? json['month_cycle']) ??
          1,
      monthCycleUnit:
          (json['monthCycleUnit'] ?? json['month_cycle_unit'] ?? '').toString(),
      installationFee: InstallationApplicationModel._toDouble(
        json['installationFee'] ?? json['installation_fee'],
      ),
    );
  }

  double get totalInitialPayment => productPrice + installationFee;

  String nameLabelFor(String locale) =>
      _labelForLocale(localizedName, locale, productName);

  String lineLabelFor(String locale) =>
      _labelForLocale(localizedLine, locale, productLine);
}

String _labelForLocale(
  Map<String, String>? values,
  String locale,
  String fallback,
) {
  if (values == null || values.isEmpty) return fallback;
  final code = locale.trim().toLowerCase();
  final direct = values[code]?.trim();
  if (direct != null && direct.isNotEmpty) return direct;
  for (final key in ['en', 'zh', 'my']) {
    final value = values[key]?.trim();
    if (value != null && value.isNotEmpty) return value;
  }
  return fallback;
}

Map<String, String>? _localizedCatalogMap({
  required Object? en,
  required Object? my,
  required Object? zh,
  required String fallback,
}) {
  String? text(Object? value) {
    final trimmed = value?.toString().trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }

  final english = text(en) ?? fallback;
  final myanmar = text(my) ?? fallback;
  final chinese = text(zh) ?? fallback;
  if (english.isEmpty && myanmar.isEmpty && chinese.isEmpty) return null;
  return {
    'en': english,
    'my': myanmar,
    'zh': chinese,
  };
}

String? _normalizeServiceType(Object? value) {
  final haystack = value?.toString().toUpperCase() ?? '';
  if (haystack.contains('FTTH')) return 'FTTH';
  if (RegExp(r'(^|[^A-Z0-9])CG([^A-Z0-9]|$)').hasMatch(haystack) ||
      haystack.startsWith('CG')) {
    return 'CG';
  }
  return null;
}
