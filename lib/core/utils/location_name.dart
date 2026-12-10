import 'package:geocoding/geocoding.dart';

String? nearestLocationName(List<Placemark> placemarks) {
  if (placemarks.isEmpty) return null;

  final place = placemarks.first;
  final parts = <String>[];
  for (final value in [
    place.name,
    place.street,
    place.subThoroughfare,
    place.thoroughfare,
    place.subLocality,
    place.locality,
    place.subAdministrativeArea,
    place.administrativeArea,
    place.country,
  ]) {
    final part = value?.trim();
    if (part == null ||
        part.isEmpty ||
        parts.any((existing) => existing.toLowerCase() == part.toLowerCase())) {
      continue;
    }
    parts.add(part);
  }
  return parts.isEmpty ? null : parts.join(', ');
}
