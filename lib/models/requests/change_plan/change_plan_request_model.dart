import '../../user_model/user_model.dart';
import '../installation_application/installation_application_model.dart';

class ChangePlanRequestModel {
  const ChangePlanRequestModel({
    required this.id,
    required this.userId,
    this.broadbandAccountNumber,
    this.serviceType,
    this.ticketNumber,
    this.currentPackageDetail = const {},
    this.newPackageDetail = const {},
    this.preferredDate,
    required this.contactName,
    required this.contactPhone,
    this.note,
    this.status = 'under_review',
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final int userId;
  final String? broadbandAccountNumber;
  final String? serviceType;
  final String? ticketNumber;
  final Map<String, dynamic> currentPackageDetail;
  final Map<String, dynamic> newPackageDetail;
  final DateTime? preferredDate;
  final String contactName;
  final String contactPhone;
  final String? note;
  final String status;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory ChangePlanRequestModel.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map
        ? Map<String, dynamic>.from(json['data'] as Map)
        : json;

    return ChangePlanRequestModel(
      id: data['id']?.toString() ?? '',
      userId: _toInt(data['user_id']) ?? 0,
      broadbandAccountNumber: data['broadband_account_number']?.toString(),
      serviceType: data['service_type']?.toString(),
      ticketNumber: data['ticket_number']?.toString(),
      currentPackageDetail: _map(data['current_package_detail']),
      newPackageDetail: _map(data['new_package_detail']),
      preferredDate:
          DateTime.tryParse(data['preferred_date']?.toString() ?? ''),
      contactName: data['contact_name']?.toString() ?? '',
      contactPhone: data['contact_phone']?.toString() ?? '',
      note: data['note']?.toString(),
      status: data['status']?.toString() ?? 'under_review',
      createdAt: DateTime.tryParse(data['created_at']?.toString() ?? ''),
      updatedAt: DateTime.tryParse(data['updated_at']?.toString() ?? ''),
    );
  }

  ChangePlanRequestModel copyWith({String? status}) {
    return ChangePlanRequestModel(
      id: id,
      userId: userId,
      broadbandAccountNumber: broadbandAccountNumber,
      serviceType: serviceType,
      ticketNumber: ticketNumber,
      currentPackageDetail: currentPackageDetail,
      newPackageDetail: newPackageDetail,
      preferredDate: preferredDate,
      contactName: contactName,
      contactPhone: contactPhone,
      note: note,
      status: status ?? this.status,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    final payload = <String, dynamic>{
      'user_id': userId,
      'broadband_account_number': broadbandAccountNumber,
      'service_type': serviceType,
      'current_package_detail': currentPackageDetail,
      'new_package_detail': newPackageDetail,
      'preferred_date': preferredDate?.toIso8601String().split('T').first,
      'contact_name': contactName,
      'contact_phone': contactPhone,
      'note': note,
    };
    payload.removeWhere(
      (key, value) =>
          value == null || (value is String && value.trim().isEmpty),
    );
    return payload;
  }

  /// Current plan on the linked broadband account, not an in-app purchase.
  static Map<String, dynamic> currentDetailFrom(UserProfileModel profile) {
    final line = profile.productLine.trim();
    final name = profile.productName.trim();
    final network = line.isNotEmpty ? line : name;
    final networkEn = line.isNotEmpty
        ? profile.productLineEn.trim()
        : profile.productNameEn.trim();
    final networkMy = line.isNotEmpty
        ? profile.productLineMy.trim()
        : profile.productNameMy.trim();
    final networkZh = line.isNotEmpty
        ? profile.productLineZh.trim()
        : profile.productNameZh.trim();
    final speed = num.tryParse(
      RegExp(r'\d+').firstMatch(profile.productSpeed)?.group(0) ?? '',
    );
    final price = num.tryParse(profile.productPrice.trim()) ?? 0;
    final termMonths = accountTermMonths(profile.productName);

    return {
      'price': price,
      if (network.isNotEmpty)
        'network_name': {
          'en': networkEn.isNotEmpty ? networkEn : network,
          'my': networkMy.isNotEmpty ? networkMy : network,
          'zh': networkZh.isNotEmpty ? networkZh : network,
        },
      if (speed != null) 'speed': {'mbps': speed},
      if (termMonths != null)
        'term': {
          'months': termMonths,
          'cycle': termMonths,
          'cycle_unit': '月',
        },
    };
  }

  static int? accountTermMonths(String productName) {
    final name = productName.toLowerCase();
    final numericMonths = RegExp(
      r'(\d+)\s*(?:个月|月|months?|mos?|mo)',
    ).firstMatch(name);
    if (numericMonths != null) {
      return int.tryParse(numericMonths.group(1)!);
    }
    if (name.contains('月') || name.contains('monthly')) return 1;
    return null;
  }

  static Map<String, dynamic> newDetailFrom(
    InstallationApplicationOption product,
  ) {
    final line = product.productLine.trim();
    final localizedLine = product.localizedLine ?? const <String, String>{};
    final speed = int.tryParse(
          RegExp(r'\d+').firstMatch(product.productSpeed ?? '')?.group(0) ?? '',
        ) ??
        0;
    final isDay = product.monthCycleUnit.contains('天');
    return {
      'price': product.productPrice,
      if (line.isNotEmpty)
        'network_name': {
          for (final locale in ['en', 'my', 'zh'])
            locale: localizedLine[locale]?.trim().isNotEmpty == true
                ? localizedLine[locale]!.trim()
                : line,
        },
      if (speed > 0) 'speed': {'mbps': speed},
      'term': {
        if (!isDay && product.monthCycle > 0) 'months': product.monthCycle,
        'cycle': product.monthCycle,
        if (product.monthCycleUnit.trim().isNotEmpty)
          'cycle_unit': product.monthCycleUnit,
      },
    };
  }

  static Map<String, dynamic> _map(Object? value) {
    if (value is Map) return Map<String, dynamic>.from(value);
    return const {};
  }

  static int? _toInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.round();
    if (value is String) return int.tryParse(value);
    return null;
  }
}
