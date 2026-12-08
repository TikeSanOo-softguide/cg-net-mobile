import 'package:intl/intl.dart';

final _dateTimeDisplay = DateFormat('dd/MM/yyyy hh:mm a');
final _receiptDateTime = DateFormat('d MMM yyyy, hh:mm a', 'en');

final _dateOnlyPattern = RegExp(r'^\d{4}[-/]\d{2}[-/]\d{2}$');
final _dateTimePrefixPattern = RegExp(r'^\d{4}-\d{2}-\d{2}[T ]');
final _timezonePattern = RegExp(
  r'(?:Z|[+-]\d{2}:?\d{2})$',
  caseSensitive: false,
);

bool _isDateOnly(String value) => _dateOnlyPattern.hasMatch(value);
bool _hasTimezone(String value) => _timezonePattern.hasMatch(value);

DateTime? _parseDate(String value) {
  var normalized = value.replaceAll('/', '-');

  try {
    if (_isDateOnly(normalized)) {
      return DateFormat('yyyy-MM-dd').parseStrict(normalized, true);
    }

    final hasTimezone = _hasTimezone(normalized);

    if (!hasTimezone && _dateTimePrefixPattern.hasMatch(normalized)) {
      normalized = '${normalized.replaceFirst(' ', 'T')}Z';
    }

    return DateTime.tryParse(normalized);
  } on FormatException {
    return null;
  }
}

String formatDate(String? value) {
  if (value == null || value.trim().isEmpty) return '—';

  final trimmed = value.trim();
  final date = _parseDate(trimmed);

  if (date == null) return trimmed;

  final displayDate = _isDateOnly(trimmed) ? date : date.toLocal();

  return DateFormat('d MMM yyyy', 'en').format(displayDate);
}

String formatDateTime(String? value, {bool isUTC = false}) {
  if (value == null || value.trim().isEmpty) return '—';

  final trimmed = value.trim();
  final date = _parseDate(trimmed);

  if (date == null) return trimmed;

  final displayDate = _isDateOnly(trimmed)
      ? date
      : isUTC
          ? date.toUtc()
          : date;

  return _dateTimeDisplay.format(displayDate);
}

String formatDateTimeOf(DateTime? value, {bool isUTC = false}) {
  if (value == null) return '—';
  final displayDate = isUTC ? value.toUtc() : value;
  return _dateTimeDisplay.format(displayDate);
}

/// Today/Yesterday + 24h time, otherwise `dd/MM HH:mm`.
String formatHistoryCardDate(
  DateTime? value, {
  required String todayLabel,
  required String yesterdayLabel,
}) {
  if (value == null) return '—';
  final local = value.toLocal();
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(local.year, local.month, local.day);
  final time = DateFormat('HH:mm').format(local);
  if (day == today) return '$todayLabel $time';
  if (day == today.subtract(const Duration(days: 1))) {
    return '$yesterdayLabel $time';
  }
  return '${DateFormat('dd/MM').format(local)} $time';
}

String formatReceiptDateTime(DateTime? value) {
  if (value == null) return '—';
  return _receiptDateTime.format(value.toLocal());
}

String formatReceiptDateTimeText(String? value) {
  final trimmed = value?.trim() ?? '';
  if (trimmed.isEmpty) return '—';
  final date = DateTime.tryParse(trimmed.replaceFirst(' ', 'T'));
  if (date == null) return trimmed;
  return formatReceiptDateTime(date);
}
