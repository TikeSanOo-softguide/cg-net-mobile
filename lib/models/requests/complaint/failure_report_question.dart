class FailureReportQuestionOption {
  const FailureReportQuestionOption({
    required this.en,
    required this.my,
    required this.zh,
  });

  final String en;
  final String my;
  final String zh;

  String localizedLabel(String locale) {
    final localized = switch (locale.toLowerCase().split('_').first) {
      'my' => my,
      'zh' => zh,
      _ => en,
    };
    return localized.trim().isNotEmpty ? localized : en;
  }

  String get value => en.trim().isNotEmpty
      ? en
      : my.trim().isNotEmpty
          ? my
          : zh;

  factory FailureReportQuestionOption.fromJson(Object? json) {
    if (json is Map) {
      return FailureReportQuestionOption(
        en: (json['en'] ?? '').toString(),
        my: (json['my'] ?? '').toString(),
        zh: (json['zh'] ?? '').toString(),
      );
    }
    final value = json?.toString() ?? '';
    return FailureReportQuestionOption(en: value, my: value, zh: value);
  }
}

class FailureReportQuestion {
  const FailureReportQuestion({
    required this.id,
    required this.questionEn,
    required this.questionMy,
    required this.questionZh,
    required this.fieldType,
    required this.options,
    required this.isRequired,
    required this.sortOrder,
    this.failureType,
  });

  final int id;
  final String? failureType;
  final String questionEn;
  final String questionMy;
  final String questionZh;
  final String fieldType;
  final List<FailureReportQuestionOption> options;
  final bool isRequired;
  final int sortOrder;

  String localizedQuestion(String locale) {
    final localized = switch (locale.toLowerCase().split('_').first) {
      'my' => questionMy,
      'zh' => questionZh,
      _ => questionEn,
    };
    return localized.trim().isNotEmpty ? localized : questionEn;
  }

  List<String> localizedOptions(String locale) =>
      options.map((option) => option.localizedLabel(locale)).toList();

  bool get isDropdown =>
      fieldType.toLowerCase() == 'dropdown' ||
      fieldType.toLowerCase() == 'select';

  factory FailureReportQuestion.fromJson(Map<String, dynamic> json) {
    final rawOptions = json['options'];
    final options = rawOptions is List
        ? rawOptions
            .map(FailureReportQuestionOption.fromJson)
            .toList(growable: false)
        : const <FailureReportQuestionOption>[];
    final rawRequired = json['is_required'];
    final isRequired = rawRequired is bool
        ? rawRequired
        : rawRequired?.toString() == '1' ||
            rawRequired?.toString().toLowerCase() == 'true';

    return FailureReportQuestion(
      id: _toInt(json['id']),
      failureType: json['failure_type']?.toString(),
      questionEn: (json['question_en'] ?? '').toString(),
      questionMy: (json['question_my'] ?? '').toString(),
      questionZh: (json['question_zh'] ?? '').toString(),
      fieldType: (json['field_type'] ?? 'text').toString(),
      options: options,
      isRequired: isRequired,
      sortOrder: _toInt(json['sort_order']),
    );
  }

  static int _toInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
}

class FailureReportCustomAnswer {
  const FailureReportCustomAnswer({
    required this.questionId,
    required this.answer,
  });

  final int questionId;
  final String answer;

  Map<String, dynamic> toJson() => {
        'question_id': questionId,
        'answer': answer,
      };
}
