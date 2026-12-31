import '../../../core/utils/image_url_helper.dart';

class RelocationRequestModel {
  const RelocationRequestModel({
    required this.id,
    required this.userId,
    this.broadbandAccountNumber,
    this.ticketNumber,
    required this.currentAddress,
    required this.newAddress,
    required this.contactName,
    required this.contactPhone,
    this.preferredDate,
    this.details,
    this.latitude,
    this.longitude,
    this.accuracyMeters,
    this.capturedAt,
    this.locationSource,
    this.locationDescription,
    this.photos = const [],
    this.status = 'under_review',
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final int userId;
  final String? broadbandAccountNumber;
  final String? ticketNumber;
  final String currentAddress;
  final String newAddress;
  final DateTime? preferredDate;
  final String contactName;
  final String contactPhone;
  final String? details;
  final double? latitude;
  final double? longitude;
  final double? accuracyMeters;
  final DateTime? capturedAt;
  final String? locationSource;
  final String? locationDescription;
  final List<Map<String, dynamic>> photos;
  final String status;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory RelocationRequestModel.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map
        ? Map<String, dynamic>.from(json['data'] as Map)
        : json;

    final rawPhotos = data['photos'];
    final photos = rawPhotos is List
        ? rawPhotos.whereType<Map>().map((photo) {
            final parsedPhoto = Map<String, dynamic>.from(photo);
            for (final key in ['image_url', 'url', 'path']) {
              final value = parsedPhoto[key]?.toString().trim() ?? '';
              if (value.isEmpty) continue;
              parsedPhoto[key] =
                  ImageUrlHelper.resolve({'image_url': value}) ?? value;
              break;
            }
            return parsedPhoto;
          }).toList()
        : <Map<String, dynamic>>[];
    final rawImageUrl = data['image_url']?.toString().trim();
    final imageUrl = rawImageUrl == null || rawImageUrl.isEmpty
        ? null
        : ImageUrlHelper.resolve({'image_url': rawImageUrl}) ?? rawImageUrl;

    return RelocationRequestModel(
      id: data['id']?.toString() ?? '',
      userId: _toInt(data['user_id']) ?? 0,
      broadbandAccountNumber: data['broadband_account_number']?.toString(),
      ticketNumber: data['ticket_number']?.toString(),
      currentAddress: data['current_address']?.toString() ?? '',
      newAddress: data['new_address']?.toString() ?? '',
      preferredDate:
          DateTime.tryParse(data['preferred_date']?.toString() ?? ''),
      contactName: data['contact_name']?.toString() ?? '',
      contactPhone: data['contact_phone']?.toString() ?? '',
      details: data['details']?.toString(),
      latitude: _toNullableDouble(data['latitude']),
      longitude: _toNullableDouble(data['longitude']),
      accuracyMeters: _toNullableDouble(data['accuracy']),
      capturedAt: DateTime.tryParse(data['captured_at']?.toString() ?? ''),
      locationSource: data['location_source']?.toString(),
      locationDescription: data['location_description']?.toString(),
      photos: photos.isNotEmpty
          ? photos
          : imageUrl == null || imageUrl.isEmpty
              ? const []
              : [
                  {'image_url': imageUrl},
                ],
      status: data['status']?.toString() ?? 'under_review',
      createdAt: DateTime.tryParse(data['created_at']?.toString() ?? ''),
      updatedAt: DateTime.tryParse(data['updated_at']?.toString() ?? ''),
    );
  }

  RelocationRequestModel copyWith({String? status}) {
    return RelocationRequestModel(
      id: id,
      userId: userId,
      broadbandAccountNumber: broadbandAccountNumber,
      ticketNumber: ticketNumber,
      currentAddress: currentAddress,
      newAddress: newAddress,
      contactName: contactName,
      contactPhone: contactPhone,
      preferredDate: preferredDate,
      details: details,
      latitude: latitude,
      longitude: longitude,
      accuracyMeters: accuracyMeters,
      capturedAt: capturedAt,
      locationSource: locationSource,
      locationDescription: locationDescription,
      photos: photos,
      status: status ?? this.status,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    final payload = <String, dynamic>{
      'user_id': userId,
      'broadband_account_number': broadbandAccountNumber,
      'current_address': currentAddress,
      'new_address': newAddress,
      'preferred_date': preferredDate?.toIso8601String().split('T').first,
      'contact_name': contactName,
      'contact_phone': contactPhone,
      'details': details,
      'status': status,
      'latitude': _decimalString(latitude, 7),
      'longitude': _decimalString(longitude, 7),
      'accuracy': _decimalString(accuracyMeters, 2),
      'captured_at': capturedAt?.toUtc().toIso8601String(),
      'location_source': locationSource,
      'location_description': locationDescription,
      if (photos.isNotEmpty) 'photos': photos,
    };
    payload.removeWhere(
      (key, value) =>
          value == null || (value is String && value.trim().isEmpty),
    );
    return payload;
  }

  static String? _decimalString(double? value, int places) {
    if (value == null) return null;
    return value.toStringAsFixed(places);
  }

  static int? _toInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.round();
    if (value is String) return int.tryParse(value);
    return null;
  }

  static double? _toNullableDouble(Object? value) {
    if (value is double) return value;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }
}
