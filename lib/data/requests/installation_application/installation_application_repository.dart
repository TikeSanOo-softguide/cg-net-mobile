import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:easy_localization/easy_localization.dart';

import '../../../core/network/api_endpoints/api_endpoints.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/dio_client/dio_client.dart';
import '../../../core/storage/list_snapshot_store.dart';
import '../../../core/utils/image_url_helper.dart';
import '../../../models/requests/installation_application/installation_application_model.dart';

typedef InstallationApplicationOptions = List<InstallationApplicationOption>;

class InstallationApplicationRepository {
  InstallationApplicationRepository(this._dio, {ListSnapshotStore? snapshots})
      : _snapshots = snapshots;

  final Dio _dio;
  final ListSnapshotStore? _snapshots;

  Future<InstallationApplicationOptions> fetchProducts(
    String serviceType,
  ) async {
    try {
      final response = await _dio.get<dynamic>(
        _productsPath(serviceType),
      );
      return _optionsFromResponse(response.data);
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<InstallationGeocodeHit?> geocode(String query) async {
    final trimmed = query.trim();
    if (trimmed.length < 3) return null;
    try {
      final response = await _dio.get<dynamic>(
        ApiEndpoints.installationGeocode,
        queryParameters: {'q': trimmed},
      );
      final data = response.data;
      if (data is! Map || data['data'] is! Map) return null;
      final payload = Map<String, dynamic>.from(data['data'] as Map);
      final latitude = _toDouble(payload['latitude']);
      final longitude = _toDouble(payload['longitude']);
      if (latitude == null || longitude == null) return null;
      final address = payload['address']?.toString().trim();
      return InstallationGeocodeHit(
        latitude: latitude,
        longitude: longitude,
        address: address == null || address.isEmpty ? null : address,
      );
    } on DioException {
      return null;
    }
  }

  Future<String?> reverseGeocode({
    required double latitude,
    required double longitude,
  }) async {
    try {
      final response = await _dio.get<dynamic>(
        ApiEndpoints.installationReverseGeocode,
        queryParameters: {
          'latitude': latitude,
          'longitude': longitude,
        },
      );
      final data = response.data;
      if (data is Map && data['data'] is Map) {
        final address = data['data']['address'];
        if (address is String && address.trim().isNotEmpty) {
          return address.trim();
        }
      }
      return null;
    } on DioException {
      return null;
    }
  }

  Future<List<InstallationApplicationModel>> fetchRequests() async {
    try {
      final response = await _dio.get<dynamic>(
        ApiEndpoints.installationApplicationRequests,
      );
      final data = response.data;
      final List items = data is Map && data['data'] is List
          ? data['data'] as List
          : data is List
              ? data
              : const [];

      final maps = items
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
      await _snapshots?.write(ListSnapshotStore.installation, maps);

      return maps.map(InstallationApplicationModel.fromJson).toList();
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  List<InstallationApplicationModel>? readCachedRequests() {
    return decodeSnapshot(
      _snapshots,
      ListSnapshotStore.installation,
      InstallationApplicationModel.fromJson,
    );
  }

  Map<String, dynamic> _payload(InstallationApplicationModel request) {
    final payload = request.toJson()
      ..remove('user_id')
      ..remove('status')
      ..remove('photos');
    payload.removeWhere(
      (key, value) =>
          value == null || (value is String && value.trim().isEmpty),
    );
    return payload;
  }

  Future<InstallationApplicationSaveResult> createRequest(
    InstallationApplicationModel request,
  ) async {
    try {
      final response = await _dio.post<dynamic>(
        ApiEndpoints.createInstallationApplicationRequest,
        data: await _requestData(request),
      );
      return InstallationApplicationSaveResult(
        request: _requestFromResponse(response.data, request),
        code: _messageCode(response.data),
      );
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  String _productsPath(String serviceType) {
    final type = serviceType.trim().toUpperCase();
    if (type.contains('CG') && !type.contains('FTTH')) {
      return ApiEndpoints.cgRouterProducts;
    }
    return ApiEndpoints.ftthProducts;
  }

  List<InstallationApplicationOption> _optionsFromResponse(Object? response) {
    Object? raw = response;
    if (response is Map) {
      if (response['result'] is List) {
        raw = response['result'];
      } else if (response['data'] is List) {
        raw = response['data'];
      }
    }
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((item) {
          try {
            return InstallationApplicationOption.fromJson(
              Map<String, dynamic>.from(item),
            );
          } catch (_) {
            return null;
          }
        })
        .whereType<InstallationApplicationOption>()
        .toList();
  }

  Future<InstallationApplicationSaveResult> updateRequest(
    InstallationApplicationModel request,
  ) async {
    if (request.id.trim().isEmpty) {
      throw ApiException(
        ApiFailure.unknown,
        detail: 'requests.required_id'.tr(),
      );
    }

    try {
      final data = await _requestData(request, update: true);
      final response = data is FormData
          ? await _dio.post<dynamic>(
              ApiEndpoints.installationApplicationRequest(request.id),
              data: data,
            )
          : await _dio.put<dynamic>(
              ApiEndpoints.installationApplicationRequest(request.id),
              data: data,
            );
      return InstallationApplicationSaveResult(
        request: _requestFromResponse(response.data, request),
        code: _messageCode(response.data),
      );
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<String?> cancelRequest(String requestId) async {
    if (requestId.trim().isEmpty) {
      throw ApiException(
        ApiFailure.unknown,
        detail: 'requests.required_id'.tr(),
      );
    }

    try {
      final response = await _dio.patch<dynamic>(
        ApiEndpoints.cancelInstallationRequest(requestId),
      );
      final data = response.data;
      if (data is Map && data['code'] is String) {
        return data['code'] as String;
      }
      return null;
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  InstallationApplicationModel _requestFromResponse(
    Object? data,
    InstallationApplicationModel fallback,
  ) {
    if (data is Map) {
      final responseData = data['data'] is Map ? data['data'] : data;
      if (responseData is Map && responseData['id'] != null) {
        return InstallationApplicationModel.fromJson(
          Map<String, dynamic>.from(responseData),
        );
      }
    }
    return fallback;
  }

  Future<Object> _requestData(
    InstallationApplicationModel request, {
    bool update = false,
  }) async {
    final payload = _payload(request);
    final photos = request.photos
        .map(_photoPath)
        .where((path) => path.isNotEmpty)
        .take(1)
        .toList();
    if (photos.isEmpty) return payload;

    final formData = FormData();
    if (update) {
      formData.fields.add(const MapEntry('_method', 'PUT'));
    }
    payload.forEach((key, value) {
      _addFormField(formData, key, value);
    });

    final path = photos.single;
    final file = File(path);
    final extension = _photoExtension(path);
    const filename = 'installation_photo';
    final multipartFile = await file.exists()
        ? await MultipartFile.fromFile(
            path,
            filename: '$filename.$extension',
            contentType: DioMediaType('image', extension),
          )
        : await _downloadPhoto(
            ImageUrlHelper.resolve({'image_url': path}) ?? path,
            '$filename.$extension',
            extension,
          );
    formData.files.add(MapEntry('image', multipartFile));
    return formData;
  }

  void _addFormField(FormData formData, String key, Object? value) {
    if (value == null) return;
    if (value is Map) {
      value.forEach(
        (nestedKey, nestedValue) =>
            _addFormField(formData, '$key[$nestedKey]', nestedValue),
      );
      return;
    }
    if (value is List) {
      for (var index = 0; index < value.length; index++) {
        _addFormField(formData, '$key[$index]', value[index]);
      }
      return;
    }
    formData.fields.add(MapEntry(key, value.toString()));
  }

  String _photoPath(Map<String, dynamic> photo) {
    for (final key in ['image_url', 'url', 'path']) {
      final value = photo[key]?.toString().trim() ?? '';
      if (value.isNotEmpty) return value;
    }
    return '';
  }

  String _photoExtension(String path) {
    final uri = Uri.tryParse(path);
    final filename = (uri?.path ?? path).replaceAll('\\', '/').split('/').last;
    final extension = filename.split('.').last.toLowerCase();
    return switch (extension) {
      'png' => 'png',
      'webp' => 'webp',
      _ => 'jpeg',
    };
  }

  Future<MultipartFile> _downloadPhoto(
    String url,
    String filename,
    String extension,
  ) async {
    final response = await _dio.get<List<int>>(
      url,
      options: Options(responseType: ResponseType.bytes),
    );
    final bytes = response.data;
    if (bytes == null || bytes.isEmpty) {
      throw const ApiException(
        ApiFailure.unknown,
        detail: 'Existing installation photo returned no image data',
      );
    }
    return MultipartFile.fromBytes(
      bytes,
      filename: filename,
      contentType: DioMediaType('image', extension),
    );
  }

  String? _messageCode(Object? data) {
    if (data is Map && data['code'] is String) {
      return data['code'] as String;
    }
    return null;
  }

  static double? _toDouble(Object? value) {
    if (value is double) return value;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }
}

class InstallationGeocodeHit {
  const InstallationGeocodeHit({
    required this.latitude,
    required this.longitude,
    this.address,
  });

  final double latitude;
  final double longitude;
  final String? address;
}

class InstallationApplicationSaveResult {
  const InstallationApplicationSaveResult({
    required this.request,
    this.code,
  });

  final InstallationApplicationModel request;
  final String? code;
}

final installationApplicationRepositoryProvider =
    Provider<InstallationApplicationRepository>((ref) {
  return InstallationApplicationRepository(
    ref.watch(dioProvider),
    snapshots: ref.watch(listSnapshotStoreProvider),
  );
});
