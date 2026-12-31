import 'package:cg_net_mobile/core/utils/date_time_format.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('en');
  });

  group('formatDate', () {
    test('formats date-only values without shifting the calendar date', () {
      expect(formatDate('2026-10-29'), '2026-10-29');
    });

    test('interprets timezone-less timestamps as UTC', () {
      expect(formatDate('2026-10-29 10:30:45'), '2026-10-29');
    });

    test('returns an em dash for missing values', () {
      expect(formatDate(null), '—');
      expect(formatDate(''), '—');
    });

    test('preserves invalid input', () {
      expect(formatDate('not a date'), 'not a date');
    });
  });

  group('formatDateTime', () {
    test('formats timezone-less timestamps as UTC', () {
      expect(
        formatDateTime('2026-10-29 10:30:45'),
        '2026-10-29 10:30 AM',
      );
    });

    test('can format timezone-aware values in UTC', () {
      expect(
        formatDateTime('2026-10-29T10:30:45+06:30', isUTC: true),
        '2026-10-29 04:00 AM',
      );
    });

    test('formats DateTime as year-month-day time', () {
      expect(
        formatDateTimeOf(DateTime(2026, 11, 9, 15, 0)),
        '2026-11-09 03:00 PM',
      );
    });

    test('returns an em dash for missing values', () {
      expect(formatDateTime(null), '—');
      expect(formatDateTime(''), '—');
    });

    test('preserves invalid input', () {
      expect(formatDateTime('not a date'), 'not a date');
    });
  });

  test('formats receipt dates numerically', () {
    expect(
      formatReceiptDateTime(DateTime(2026, 11, 9, 15)),
      '2026-11-09, 03:00 PM',
    );
  });
}
