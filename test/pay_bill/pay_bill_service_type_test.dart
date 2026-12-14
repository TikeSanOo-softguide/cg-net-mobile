import 'package:cg_net_mobile/data/pay_bill/pay_bill_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('maps a linked CG Router account to the bill service code', () {
    expect(payBillServiceType('CG Router'), 'CG');
    expect(payBillServiceType(' CG '), 'CG');
    expect(payBillServiceType('FTTH'), 'FTTH');
    expect(payBillServiceType(''), '');
  });
}
