import 'package:cg_net_mobile/models/package_model/package_model.dart';
import 'package:cg_net_mobile/pages/package/package_allowance.dart';
import 'package:cg_net_mobile/pages/package/package_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PackageColor', () {
    test('parses a CMS hex color', () {
      expect(PackageColor.parse('#123456'), const Color(0xFF123456));
      expect(PackageColor.parse('1FBF5A'), const Color(0xFF1FBF5A));
      expect(PackageColor.parse('#abc'), const Color(0xFFAABBCC));
    });

    test('ignores a missing or invalid color', () {
      expect(PackageColor.parse(null), isNull);
      expect(PackageColor.parse('  '), isNull);
      expect(PackageColor.parse('blue'), isNull);
    });

    test('uses brand primary when the catalog has no color', () {
      expect(PackageColor.resolve(hex: null), const Color(0xFF0100CA));
      expect(
        PackageColor.resolve(hex: '#0100CA'),
        const Color(0xFF0100CA),
      );
    });
  });

  group('PackageAllowance', () {
    test('uses total data, and speed only when data is missing', () {
      final data = PackageAllowance.forProduct(totalData: '12G', speed: '10M');
      expect(data?.value, '12');
      expect(data?.unit, 'G');

      final speed = PackageAllowance.forProduct(totalData: '', speed: '10M');
      expect(speed?.value, '10M');
      expect(speed?.unit, 'Mbps');

      final labeled = PackageAllowance.forProduct(
        totalData: '  ',
        speed: '100 Mbps',
      );
      expect(labeled?.value, '100');
      expect(labeled?.unit, 'Mbps');
      expect(
        PackageAllowance.forProduct(totalData: '', speed: ''),
        isNull,
      );
    });

    test('splits a data amount and leaves a word whole', () {
      final amount = PackageAllowance.parse('12G');
      expect(amount?.value, '12');
      expect(amount?.unit, 'G');

      final words = PackageAllowance.parse('Unlimited');
      expect(words?.value, 'Unlimited');
      expect(words?.unit, isEmpty);
      expect(PackageAllowance.parse('  '), isNull);
    });
  });

  group('PackageModel.fromCgNetProduct', () {
    test('keeps the CMS color, special flag, and localized names', () {
      final model = PackageModel.fromCgNetProduct({
        'productID': 'ftth-101',
        'productName': 'Provider name',
        'productNameEn': 'Custom English',
        'productNameMy': 'မြန်မာ',
        'productNameZh': '中文',
        'productPrice': 15000,
        'productSpeed': '100',
        'productLine': 'Home',
        'productLineEn': 'Wireless',
        'productLineMy': 'ကြိုးမဲ့',
        'productLineZh': '无线网',
        'monthCycle': 3,
        'monthCycleUnit': 'Month',
        'totalData': 'Unlimited',
        'displayColor': '#123456',
        'isSpecial': true,
      });

      expect(model.id, 'ftth-101');
      expect(model.name, 'Custom English');
      expect(model.localizedName?['my'], 'မြန်မာ');
      expect(model.nameFor('zh'), '中文');
      expect(model.price, 15000);
      expect(model.currency, 'Home');
      expect(model.lineFor('en'), 'Wireless');
      expect(model.lineFor('my'), 'ကြိုးမဲ့');
      expect(model.lineFor('zh'), '无线网');
      expect(model.termMonths, 3);
      expect(model.billingCycle, 'Month');
      expect(model.recommended, isTrue);
      expect(model.displayColor, '#123456');
    });

    test('leaves the template color empty when the catalog sends null', () {
      final model = PackageModel.fromCgNetProduct({
        'productID': 'ftth-100',
        'productName': 'Provider ftth-100',
        'productPrice': '9000',
        'displayColor': null,
        'isSpecial': false,
      });

      expect(model.name, 'Provider ftth-100');
      expect(model.price, 9000);
      expect(model.displayColor, isNull);
      expect(model.recommended, isFalse);
      expect(PackageColor.parse(model.displayColor), isNull);
    });
  });
}
