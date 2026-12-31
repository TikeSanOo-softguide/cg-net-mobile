import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/phone_number.dart';
import '../../../models/requests/installation_application/installation_application_model.dart';
import '../../../models/user_model/user_model.dart';
import 'installation_current_location.dart';

class InstallationRequestDraft {
  const InstallationRequestDraft({
    this.existingId = '',
    this.userId = 0,
    this.serviceType = 'FTTH',
    this.productId,
    this.productName,
    this.productPrice,
    this.installationFee,
    this.productSpeed,
    this.monthCycle,
    this.productLine,
    this.localizedLine,
    this.monthCycleUnit,
    this.fullName = '',
    this.phone = '',
    this.address = '',
    this.note,
    this.photos = const [],
    this.status = 'under_review',
    this.ticketNumber,
    this.latitude,
    this.longitude,
    this.accuracyMeters,
    this.capturedAt,
    this.locationSource,
    this.locationLabel = '',
    this.quantity = 1,
  });

  final String existingId;
  final int userId;
  final String serviceType;
  final String? productId;
  final String? productName;
  final double? productPrice;
  final double? installationFee;
  final String? productSpeed;
  final int? monthCycle;
  final String? productLine;
  final Map<String, String>? localizedLine;
  final String? monthCycleUnit;
  final String fullName;
  final String phone;
  final String address;
  final String? note;
  final List<Map<String, dynamic>> photos;
  final String status;
  final String? ticketNumber;
  final double? latitude;
  final double? longitude;
  final double? accuracyMeters;
  final DateTime? capturedAt;
  final InstallationLocationSource? locationSource;
  final String locationLabel;
  final int quantity;

  bool get isEditing => existingId.isNotEmpty;

  InstallationRequestDraft copyWith({
    String? existingId,
    int? userId,
    String? serviceType,
    String? productId,
    bool clearProduct = false,
    String? productName,
    double? productPrice,
    double? installationFee,
    String? productSpeed,
    int? monthCycle,
    String? productLine,
    Map<String, String>? localizedLine,
    String? monthCycleUnit,
    String? fullName,
    String? phone,
    String? address,
    String? note,
    List<Map<String, dynamic>>? photos,
    String? status,
    String? ticketNumber,
    double? latitude,
    bool clearLocation = false,
    double? longitude,
    double? accuracyMeters,
    bool clearAccuracy = false,
    DateTime? capturedAt,
    bool clearCapturedAt = false,
    InstallationLocationSource? locationSource,
    bool clearLocationSource = false,
    String? locationLabel,
    int? quantity,
  }) {
    return InstallationRequestDraft(
      existingId: existingId ?? this.existingId,
      userId: userId ?? this.userId,
      serviceType: serviceType ?? this.serviceType,
      productId: clearProduct ? null : productId ?? this.productId,
      productName: clearProduct ? null : productName ?? this.productName,
      productPrice: clearProduct ? null : productPrice ?? this.productPrice,
      installationFee:
          clearProduct ? null : installationFee ?? this.installationFee,
      productSpeed: clearProduct ? null : productSpeed ?? this.productSpeed,
      monthCycle: clearProduct ? null : monthCycle ?? this.monthCycle,
      productLine: clearProduct ? null : productLine ?? this.productLine,
      localizedLine: clearProduct ? null : localizedLine ?? this.localizedLine,
      monthCycleUnit:
          clearProduct ? null : monthCycleUnit ?? this.monthCycleUnit,
      fullName: fullName ?? this.fullName,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      note: note ?? this.note,
      photos: photos ?? this.photos,
      status: status ?? this.status,
      ticketNumber: ticketNumber ?? this.ticketNumber,
      latitude: clearLocation ? null : latitude ?? this.latitude,
      longitude: clearLocation ? null : longitude ?? this.longitude,
      accuracyMeters: clearLocation || clearAccuracy
          ? null
          : accuracyMeters ?? this.accuracyMeters,
      capturedAt: clearLocation || clearCapturedAt
          ? null
          : capturedAt ?? this.capturedAt,
      locationSource:
          clearLocationSource ? null : locationSource ?? this.locationSource,
      locationLabel: locationLabel ?? this.locationLabel,
      quantity: quantity ?? this.quantity,
    );
  }

  InstallationApplicationModel toRequest() {
    return InstallationApplicationModel(
      id: existingId,
      userId: userId,
      serviceType: serviceType,
      ticketNumber: ticketNumber,
      productId: productId,
      productName: productName,
      packageDetail: productId == null
          ? null
          : {
              'product_id': productId,
              'product_name': productName ?? '',
              'product_line': productLine ?? '',
              if (localizedLine != null)
                'product_line_en': localizedLine!['en'] ?? '',
              if (localizedLine != null)
                'product_line_my': localizedLine!['my'] ?? '',
              if (localizedLine != null)
                'product_line_zh': localizedLine!['zh'] ?? '',
              'product_speed': productSpeed ?? '',
              'product_price': productPrice ?? 0,
              'installation_fee': installationFee ?? 0,
              'month_cycle': monthCycle ?? 1,
              'month_cycle_unit': monthCycleUnit ?? '',
              'quantity': quantity,
              if (locationSource != null)
                'location_source': locationSource!.name,
              if (installationLocationLabelForSubmit(locationLabel) != null)
                'location_description':
                    installationLocationLabelForSubmit(locationLabel),
            },
      name: fullName.trim(),
      address: address.trim(),
      phone: phone.trim(),
      photos: photos,
      note: note?.trim().isEmpty == true ? null : note?.trim(),
      status: status,
      latitude: latitude,
      longitude: longitude,
      accuracyMeters: accuracyMeters,
      capturedAt: capturedAt,
      quantity: quantity,
    );
  }
}

class InstallationRequestDraftNotifier
    extends StateNotifier<InstallationRequestDraft> {
  InstallationRequestDraftNotifier() : super(const InstallationRequestDraft());

  /// New installation with the package list product already chosen.
  ///
  /// The form matches [productId] after its catalog loads. Name and phone
  /// come from the signed-in profile. Address stays blank.
  void beginForProduct({
    required UserProfileModel profile,
    required String serviceType,
    required String productId,
  }) {
    final id = productId.trim();
    state = InstallationRequestDraft(
      userId: int.tryParse(profile.id) ?? 0,
      serviceType: serviceType == 'CG' ? 'CG' : 'FTTH',
      productId: id.isEmpty ? null : id,
      fullName: profile.fullName,
      phone: profile.displayPhone,
    );
  }

  void begin({
    InstallationApplicationModel? request,
    required UserProfileModel profile,
  }) {
    final detail = request?.packageDetail;
    state = InstallationRequestDraft(
      existingId: request?.id ?? '',
      userId: request?.userId ?? int.tryParse(profile.id) ?? 0,
      serviceType: request?.serviceType ?? 'FTTH',
      productId: request?.productId,
      productName: request?.productName,
      productPrice: _detailDouble(detail?['product_price']),
      installationFee: _detailDouble(detail?['installation_fee']),
      productSpeed: detail?['product_speed']?.toString(),
      monthCycle: int.tryParse('${detail?['month_cycle']}'),
      productLine: detail?['product_line']?.toString(),
      localizedLine: _localizedLineFromDetail(detail),
      monthCycleUnit: detail?['month_cycle_unit']?.toString(),
      fullName: request == null || request.name.trim().isEmpty
          ? profile.fullName
          : request.name,
      phone: request?.phone ?? profile.displayPhone,
      address: request?.address ?? '',
      note: request?.note,
      photos: request?.photos ?? const [],
      status: request?.status ?? 'under_review',
      ticketNumber: request?.ticketNumber,
      latitude: request?.latitude,
      longitude: request?.longitude,
      accuracyMeters: request?.accuracyMeters,
      capturedAt: request?.capturedAt,
      locationSource: _locationSourceFrom(
            detail?['location_source']?.toString(),
          ) ??
          (request?.latitude != null && request?.longitude != null
              ? InstallationLocationSource.custom
              : null),
      locationLabel: detail?['location_description']?.toString() ?? '',
      quantity: request?.quantity ?? 1,
    );
  }

  void setServiceType(String type) {
    if (state.serviceType == type) return;
    state = state.copyWith(serviceType: type, clearProduct: true);
  }

  void setProduct(InstallationApplicationOption product) {
    state = state.copyWith(
      productId: product.productId,
      productName: product.productName,
      productPrice: product.productPrice,
      installationFee: product.installationFee,
      productSpeed: product.productSpeed,
      monthCycle: product.monthCycle,
      monthCycleUnit: product.monthCycleUnit,
      productLine: product.productLine,
      localizedLine: product.localizedLine,
    );
  }

  void clearProduct() {
    state = state.copyWith(clearProduct: true);
  }

  void setFullName(String value) {
    if (state.fullName == value) return;
    state = state.copyWith(fullName: value);
  }

  void setPhone(String value) {
    if (state.phone == value) return;
    state = state.copyWith(phone: value);
  }

  void setAddress(String value) {
    if (state.address == value) return;
    state = state.copyWith(address: value);
  }

  void setNote(String value) {
    if (state.note == value) return;
    state = state.copyWith(note: value);
  }

  void setPhotos(List<Map<String, dynamic>> photos) {
    state = state.copyWith(photos: photos);
  }

  void setLocationSource(InstallationLocationSource? source) {
    state = state.copyWith(
      locationSource: source,
      clearLocationSource: source == null,
    );
  }

  void setLocation({
    required double latitude,
    required double longitude,
    required InstallationLocationSource source,
    String locationLabel = '',
    double? accuracyMeters,
    DateTime? capturedAt,
    bool clearAccuracy = false,
    bool clearCapturedAt = false,
  }) {
    state = state.copyWith(
      latitude: roundInstallationCoordinate(latitude),
      longitude: roundInstallationCoordinate(longitude),
      accuracyMeters: accuracyMeters == null ||
              !accuracyMeters.isFinite ||
              accuracyMeters < 0
          ? null
          : roundInstallationAccuracy(accuracyMeters),
      clearAccuracy: clearAccuracy ||
          accuracyMeters == null ||
          !accuracyMeters.isFinite ||
          accuracyMeters < 0,
      capturedAt: capturedAt,
      clearCapturedAt: clearCapturedAt || capturedAt == null,
      locationSource: source,
      locationLabel: installationLocationLabelForSubmit(locationLabel) ?? '',
    );
  }

  void clearLocation() {
    state = state.copyWith(
      clearLocation: true,
      clearLocationSource: true,
      locationLabel: '',
    );
  }

  void setQuantity(int quantity) {
    if (state.quantity == quantity) return;
    state = state.copyWith(quantity: quantity);
  }

  void reset() {
    state = const InstallationRequestDraft();
  }
}

final installationRequestDraftProvider = StateNotifierProvider<
    InstallationRequestDraftNotifier, InstallationRequestDraft>(
  (ref) => InstallationRequestDraftNotifier(),
);

enum InstallationLocationSource { current, custom }

InstallationLocationSource? _locationSourceFrom(String? value) {
  switch (value?.trim()) {
    case 'current':
      return InstallationLocationSource.current;
    case 'custom':
      return InstallationLocationSource.custom;
    default:
      return null;
  }
}

Map<String, String>? _localizedLineFromDetail(Map<String, dynamic>? detail) {
  if (detail == null) return null;
  final values = <String, String>{
    'en': detail['product_line_en']?.toString() ?? '',
    'my': detail['product_line_my']?.toString() ?? '',
    'zh': detail['product_line_zh']?.toString() ?? '',
  }..removeWhere((_, value) => value.trim().isEmpty);
  return values.isEmpty ? null : values;
}

double? _detailDouble(Object? value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value);
  return null;
}

String? installationFullNameError(String? value) {
  if (value == null || value.trim().isEmpty) {
    return 'requests.required';
  }
  if (value.trim().runes.length > 255) {
    return 'requests.max_length';
  }
  return null;
}

String? installationAddressError(String? value) {
  if (value == null || value.trim().isEmpty) {
    return 'requests.required';
  }
  if (value.trim().runes.length > 255) {
    return 'requests.max_length';
  }
  return null;
}

String? installationNoteError(String? value) {
  if (value != null && value.trim().runes.length > 255) {
    return 'requests.max_length';
  }
  return null;
}

String? installationPhoneError(String? value) {
  final trimmed = value?.trim() ?? '';
  if (trimmed.isEmpty) return 'login.phone_required';
  final normalized = PhoneNumber.normalize(trimmed);
  if (normalized == null || !PhoneNumber.isSupported(normalized)) {
    return 'login.phone_invalid';
  }
  return null;
}
