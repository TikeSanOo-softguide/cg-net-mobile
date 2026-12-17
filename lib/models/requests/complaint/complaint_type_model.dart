class ComplaintTypeModel {
  const ComplaintTypeModel({
    required this.id,
    required this.code,
    required this.nameEn,
    required this.nameMy,
    required this.nameZh,
    required this.sortOrder,
  });

  final int id;
  final String code;
  final String nameEn;
  final String nameMy;
  final String nameZh;
  final int sortOrder;

  factory ComplaintTypeModel.fromJson(Map<String, dynamic> json) {
    return ComplaintTypeModel(
      id: _toInt(json['id']) ?? 0,
      code: json['code']?.toString() ?? '',
      nameEn: json['name_en']?.toString() ?? '',
      nameMy: json['name_my']?.toString() ?? '',
      nameZh: json['name_zh']?.toString() ?? '',
      sortOrder: _toInt(json['sort_order']) ?? 0,
    );
  }

  String localizedName(String locale) {
    final language = locale.trim().toLowerCase().split(RegExp('[-_]')).first;
    final localized = switch (language) {
      'my' => nameMy,
      'zh' => nameZh,
      _ => nameEn,
    };
    return localized.trim().isEmpty ? nameEn : localized;
  }

  static int? _toInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.round();
    return int.tryParse(value?.toString() ?? '');
  }
}
