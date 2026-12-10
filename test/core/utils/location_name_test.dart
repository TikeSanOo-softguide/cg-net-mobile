import 'package:flutter_test/flutter_test.dart';
import 'package:geocoding/geocoding.dart';
import 'package:cg_net_mobile/core/utils/location_name.dart';

void main() {
  test('builds a nearest place name and removes duplicate address parts', () {
    const placemark = Placemark(
      name: 'Yankin Township',
      street: 'Yankin Township',
      subLocality: 'Ward 3',
      locality: 'Yangon',
      country: 'Myanmar',
    );

    expect(
      nearestLocationName([placemark]),
      'Yankin Township, Ward 3, Yangon, Myanmar',
    );
  });

  test('returns null when no placemark is found', () {
    expect(nearestLocationName(const []), isNull);
  });
}
