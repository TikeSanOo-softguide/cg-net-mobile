import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:easy_localization/easy_localization.dart';

import '../../../core/network/api_endpoints/api_endpoints.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/dio_client/dio_client.dart';
import '../../../core/storage/list_snapshot_store.dart';
import '../../../core/utils/image_url_helper.dart';
import '../../../models/requests/relocation/relocation_request_model.dart';

class RelocationRepository {
  RelocationRepository(this._dio, {ListSnapshotStore? snapshots})
      : _snapshots = snapshots;

  final Dio _dio;
  final ListSnapshotStore? _snapshots;

  Future<List<RelocationRequestModel>> fetchRequests() async {
    try {
      final response = await _dio.get<dynamic>(
        ApiEndpoints.relocationRequests,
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
      await _snapshots?.write(ListSnapshotStore.relocation, maps);

      return maps.map(RelocationRequestModel.fromJson).toList();
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  List<RelocationRequestModel>? readCachedRequests() {
    return decodeSnapshot(
      _snapshots,
      ListSnapshotStore.relocation,
      RelocationRequestModel.fromJson,
    );
  }

  Future<RelocationSaveResult> createRequest(
    RelocationRequestModel request,
  ) async {
    try {
      final response = await _dio.post<dynamic>(
        ApiEndpoints.createRelocationRequest,
        data: await _requestData(request),
      );
      return RelocationSaveResult(
        request: _requestFromResponse(response.data, request),
        code: _messageCode(response.data),
      );
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<RelocationSaveResult> updateRequest(
    RelocationRequestModel request,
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
              ApiEndpoints.relocationRequest(request.id),
              data: data,
            )
          : await _dio.put<dynamic>(
              ApiEndpoints.relocationRequest(request.id),
              data: data,
            );
      return RelocationSaveResult(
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
        ApiEndpoints.cancelRelocationRequest(requestId),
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

  Future<void> deleteRequest(String requestId) async {
    if (requestId.isEmpty) {
      throw ApiException(
        ApiFailure.unknown,
        detail: 'requests.required_id'.tr(),
      );
    }

    try {
      await _dio.delete<dynamic>(
        ApiEndpoints.relocationRequest(requestId),
      );
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<Object> _requestData(
    RelocationRequestModel request, {
    bool update = false,
  }) async {
    final payload = request.toJson()..remove('photos');
    final photoPaths = request.photos
        .map(_photoPath)
        .where((path) => path.isNotEmpty)
        .take(1)
        .toList();
    if (photoPaths.isEmpty) return payload;
    final photoPath = photoPaths.single;

    final formData = FormData();
    if (update) {
      formData.fields.add(const MapEntry('_method', 'PUT'));
    }
    payload.forEach((key, value) {
      if (value != null) {
        formData.fields.add(MapEntry(key, value.toString()));
      }
    });

    final file = File(photoPath);
    final extension = _photoExtension(photoPath);
    final multipartFile = await file.exists()
        ? await MultipartFile.fromFile(
            photoPath,
            filename: 'relocation_photo.$extension',
            contentType: DioMediaType('image', extension),
          )
        : await _downloadPhoto(
            ImageUrlHelper.resolve({'image_url': photoPath}) ?? photoPath,
            'relocation_photo.$extension',
            extension,
          );
    formData.files.add(MapEntry('image', multipartFile));
    return formData;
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
        detail: 'Existing relocation photo returned no image data',
      );
    }
    return MultipartFile.fromBytes(
      bytes,
      filename: filename,
      contentType: DioMediaType('image', extension),
    );
  }

  RelocationRequestModel _requestFromResponse(
    Object? data,
    RelocationRequestModel fallback,
  ) {
    if (data is Map) {
      final responseData = data['data'] is Map ? data['data'] : data;
      if (responseData is Map && responseData['id'] != null) {
        return RelocationRequestModel.fromJson(
          Map<String, dynamic>.from(responseData),
        );
      }
    }
    return fallback;
  }

  String? _messageCode(Object? data) {
    if (data is Map && data['code'] is String) {
      return data['code'] as String;
    }
    return null;
  }
}

class RelocationSaveResult {
  const RelocationSaveResult({
    required this.request,
    this.code,
  });

  final RelocationRequestModel request;
  final String? code;
}

final relocationRepositoryProvider = Provider<RelocationRepository>((ref) {
  return RelocationRepository(
    ref.watch(dioProvider),
    snapshots: ref.watch(listSnapshotStoreProvider),
  );
});
