import 'package:cg_net_mobile/data/pay_bill/pay_bill_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('maps a linked CG Router account to the bill service code', () {
    expect(payBillServiceType('CG Router'), 'CG');
    expect(payBillServiceType(' CG '), 'CG');
    expect(payBillServiceType('FTTH'), 'FTTH');
    expect(payBillServiceType(''), '');
  });

  test('selects localized product names and lines from a bill quote', () {
    final quote = PayBillQuote.fromJson({
      'productName': '原始套餐',
      'productNameEn': 'Original plan',
      'productNameMy': 'မူရင်းအစီအစဉ်',
      'productNameZh': '原始套餐',
      'productLine': '原始网络',
      'productLineEn': 'Original network',
      'productLineMy': 'မူရင်းကွန်ရက်',
      'productLineZh': '原始网络',
    });

    expect(quote.productNameFor('en'), 'Original plan');
    expect(quote.productNameFor('my'), 'မူရင်းအစီအစဉ်');
    expect(quote.productLineFor('en'), 'Original network');
    expect(quote.productLineFor('my'), 'မူရင်းကွန်ရက်');
  });
}
