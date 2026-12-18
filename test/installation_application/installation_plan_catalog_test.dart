import 'package:cg_net_mobile/models/requests/installation_application/installation_application_model.dart';
import 'package:cg_net_mobile/pages/requests/installation_application/installation_plan_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const chinaHome = InstallationApplicationOption(
    productId: '3',
    productName: '中国网_100M_月',
    productLine: '中国网',
    productSpeed: '100M',
    productPrice: 299,
    monthCycle: 1,
    monthCycleUnit: '月',
    installationFee: 500,
  );
  const myanmar100 = InstallationApplicationOption(
    productId: '121',
    productName: '缅甸网_100M_月',
    productLine: '缅甸网',
    productSpeed: '100M',
    productPrice: 299,
    monthCycle: 1,
    monthCycleUnit: '月',
    installationFee: 500,
  );
  const myanmar10 = InstallationApplicationOption(
    productId: '209',
    productName: '缅甸网_10M_月',
    productLine: '缅甸网',
    productSpeed: '10M',
    productPrice: 100,
    monthCycle: 1,
    monthCycleUnit: '月',
    installationFee: 300,
  );
  const officeMobile = InstallationApplicationOption(
    productId: '249',
    productName: '办公移动网_100M_月',
    productLine: '移动网_办公',
    productSpeed: '100M',
    productPrice: 2000,
    monthCycle: 1,
    monthCycleUnit: '月',
    installationFee: 500,
  );

  final products = [chinaHome, myanmar100, myanmar10, officeMobile];

  test('keeps original productLine values as provider options', () {
    expect(availableProviderLines(products), [
      '中国网',
      '缅甸网',
      '移动网_办公',
    ]);
  });

  test('shows localized line labels without changing match keys', () {
    const fiber = InstallationApplicationOption(
      productId: '1',
      productName: 'fiber_100M',
      productLine: 'fiber',
      localizedName: {
        'en': 'Fiber 100M',
        'my': 'ဖိုင်ဘာ 100M',
        'zh': '光纤_100M',
      },
      localizedLine: {
        'en': 'Fiber',
        'my': 'ဖိုင်ဘာ',
        'zh': '光纤',
      },
      productSpeed: '100M',
      productPrice: 100,
      monthCycle: 1,
    );

    expect(availableProviderLines([fiber]), ['fiber']);
    expect(providerLineLabel([fiber], 'fiber', 'my'), 'ဖိုင်ဘာ');
    expect(fiber.nameLabelFor('my'), 'ဖိုင်ဘာ 100M');
    expect(
      matchedProduct(
        products: [fiber],
        productLine: 'fiber',
        speedMbps: 100,
        monthCycle: 1,
      )?.productId,
      '1',
    );
  });

  test('speeds and cycles are unique and filtered by prior choices', () {
    expect(availableSpeeds(products, '缅甸网'), [10, 100]);
    expect(availableCycles(products, '缅甸网', 100), [1]);
    expect(
        cycleUnitFor(
          products: products,
          productLine: '缅甸网',
          speedMbps: 100,
          monthCycle: 1,
        ),
        '月');
  });

  test('matches a package only after line, speed and cycle are set', () {
    expect(
      matchedProduct(
        products: products,
        productLine: '缅甸网',
        speedMbps: 100,
        monthCycle: 1,
      )?.productId,
      '121',
    );
    expect(
      matchedProduct(
        products: products,
        productLine: '缅甸网',
        speedMbps: 100,
        monthCycle: null,
      ),
      isNull,
    );
  });

  test('keeps the requested product when line, speed and cycle match two rows',
      () {
    const sameTerm = InstallationApplicationOption(
      productId: '122',
      productName: '缅甸网_100M_月_晚',
      productLine: '缅甸网',
      productSpeed: '100M',
      productPrice: 350,
      monthCycle: 1,
      monthCycleUnit: '月',
    );
    final rows = [...products, sameTerm];

    expect(
      matchedProduct(
        products: rows,
        productLine: '缅甸网',
        speedMbps: 100,
        monthCycle: 1,
        productId: '122',
      )?.productId,
      '122',
    );
    expect(
      matchedProduct(
        products: rows,
        productLine: '缅甸网',
        speedMbps: 100,
        monthCycle: 1,
      )?.productId,
      '121',
    );
  });
}
