import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_endpoints/api_endpoints.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/dio_client/dio_client.dart';
import '../../../core/storage/list_snapshot_store.dart';
import '../../../models/requests/complaint/complaint_model.dart';
import '../../../models/requests/complaint/failure_report_question.dart';

List<dynamic> _complaintItemsFromResponse(Object? payload) {
  if (payload is List) return payload;

  if (payload is Map) {
    for (final key in [
      'data',
      'reports',
      'failure_reports',
      'items',
      'results'
    ]) {
      final value = payload[key];
      if (value is List || value is Map) {
        return _complaintItemsFromResponse(value);
      }
    }

    if (payload.containsKey('id')) return [payload];
  }

  return const [];
}

List<dynamic> _questionItemsFromResponse(Object? payload) {
  if (payload is List) return payload;
  if (payload is! Map) return const [];
  for (final key in ['data', 'questions', 'items', 'results']) {
    final value = payload[key];
    if (value is List) return value;
    if (value is Map) {
      final nested = _questionItemsFromResponse(value);
      if (nested.isNotEmpty) return nested;
    }
  }
  return const [];
}

void _appendCustomAnswers(FormData formData, Object? answers) {
  if (answers is! List) return;
  for (var index = 0; index < answers.length; index++) {
    final answer = answers[index];
    if (answer is! Map) continue;
    final questionId = answer['question_id'];
    final value = answer['answer'];
    if (questionId == null || value == null) continue;
    formData.fields
      ..add(MapEntry('custom_answers[$index][question_id]', '$questionId'))
      ..add(MapEntry('custom_answers[$index][answer]', '$value'));
  }
}

class ComplaintRepository {
  ComplaintRepository(this._dio, {ListSnapshotStore? snapshots})
      : _snapshots = snapshots;

  final Dio _dio;
  final ListSnapshotStore? _snapshots;

  Future<List<FailureReportQuestion>> fetchQuestions(String failureType) async {
    try {
      final response = await _dio.get<dynamic>(
        ApiEndpoints.complaintQuestions,
        queryParameters: {'failure_type': failureType},
      );
      final payload = response.data;
      final items = _questionItemsFromResponse(payload);
      final questions = items
          .whereType<Map>()
          .map((item) => FailureReportQuestion.fromJson(
                Map<String, dynamic>.from(item),
              ))
          .toList();
      questions.sort((a, b) {
        final byOrder = a.sortOrder.compareTo(b.sortOrder);
        return byOrder != 0 ? byOrder : a.id.compareTo(b.id);
      });
      return questions;
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  String? _messageCode(Object? data) {
    if (data is! Map) return null;

    final code = data['code']?.toString().trim();
    if (code != null && code.isNotEmpty) {
      return code;
    }

    return data['data'] is Map ? _messageCode(data['data']) : null;
  }

  Future<List<ComplaintModel>> fetchComplaints() async {
    try {
      final response = await _dio.get<dynamic>(
        ApiEndpoints.complaints,
      );
      final list = _complaintItemsFromResponse(response.data);
      final maps = list
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
      await _snapshots?.write(ListSnapshotStore.complaint, maps);

      return maps.map(ComplaintModel.fromJson).toList();
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  List<ComplaintModel>? readCachedComplaints() {
    return decodeSnapshot(
      _snapshots,
      ListSnapshotStore.complaint,
      ComplaintModel.fromJson,
    );
  }

  Future<ComplaintModel> fetchComplaint(String complaintId) async {
    try {
      final response = await _dio.get<dynamic>(
        ApiEndpoints.complaintDetail(complaintId),
      );
      final payload = response.data;
      if (payload is! Map) {
        throw const ApiException(
          ApiFailure.unknown,
          detail: 'Invalid complaint detail response',
        );
      }

      return ComplaintModel.fromJson(
        Map<String, dynamic>.from(payload),
      );
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<ComplaintCancelResult> cancelComplaint(
    ComplaintModel item,
  ) async {
    final complaintId = item.id;
    if (complaintId.isEmpty) {
      throw const ApiException(
        ApiFailure.unknown,
        detail: 'Complaint ID is missing',
      );
    }

    try {
      final response = await _dio.patch<dynamic>(
        ApiEndpoints.cancelComplaint(complaintId),
      );
      final code = _messageCode(response.data);
      return ComplaintCancelResult(code: code);
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<ComplaintSaveResult> submitComplaint(
    ComplaintModel report,
  ) async {
    try {
      final payload = report.toJson();

      // Remove photos from the normal JSON fields.
      payload.remove('photos');
      final customAnswers = payload.remove('custom_answers');

      final formData = FormData();

      // Add normal text fields.
      payload.forEach((key, value) {
        if (value != null) {
          formData.fields.add(
            MapEntry(key, value.toString()),
          );
        }
      });
      _appendCustomAnswers(formData, customAnswers);

      // Add each image file with explicit image MIME type and extension for Laravel validation.
      for (int i = 0; i < report.photos.length; i++) {
        final photo = report.photos[i];
        final path = photo.imageUrl.trim();

        if (path.isEmpty || path.startsWith('http')) {
          continue;
        }

        final rawFilename = path.split('/').last.toLowerCase();
        final ext = rawFilename.endsWith('.png')
            ? 'png'
            : (rawFilename.endsWith('.webp') ? 'webp' : 'jpeg');
        final uploadFilename = 'photo_${i + 1}.$ext';

        formData.files.add(
          MapEntry(
            'photos[]',
            await MultipartFile.fromFile(
              path,
              filename: uploadFilename,
              contentType: DioMediaType('image', ext),
            ),
          ),
        );
      }

      final response = await _dio.post<dynamic>(
        ApiEndpoints.complaintCreate,
        data: formData,
      );
      final data = response.data;
      final code = _messageCode(data);

      return ComplaintSaveResult(
        report: data is Map
            ? ComplaintModel.fromJson(Map<String, dynamic>.from(data))
            : report,
        code: code,
      );
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<ComplaintSaveResult> updateComplaint(
    ComplaintModel report,
  ) async {
    try {
      final payload = report.toJson()
        ..remove('photos')
        ..remove('user_id')
        ..remove('status');
      final customAnswers = payload.remove('custom_answers');
      final photos = report.photos
          .where((photo) => photo.imageUrl.trim().isNotEmpty)
          .toList();

      final Response<dynamic> response;
      if (photos.isEmpty) {
        response = await _dio.put<dynamic>(
          ApiEndpoints.complaintDetail(report.id),
          data: {
            ...payload,
            if (customAnswers != null) 'custom_answers': customAnswers,
          },
        );
      } else {
        final formData = FormData();
        formData.fields.add(const MapEntry('_method', 'PUT'));
        payload.forEach((key, value) {
          if (value != null) {
            formData.fields.add(MapEntry(key, value.toString()));
          }
        });
        _appendCustomAnswers(formData, customAnswers);
        for (var i = 0; i < photos.length; i++) {
          final path = photos[i].imageUrl.trim();
          final uri = Uri.tryParse(path);
          final isRemote = uri?.scheme == 'http' || uri?.scheme == 'https';
          final rawFilename = (uri?.path ?? path).split('/').last.toLowerCase();
          final ext = rawFilename.endsWith('.png')
              ? 'png'
              : (rawFilename.endsWith('.webp') ? 'webp' : 'jpeg');
          final filename = 'photo_${i + 1}.$ext';
          final multipartFile = isRemote
              ? await _downloadPhoto(path, filename, ext)
              : await MultipartFile.fromFile(
                  path,
                  filename: filename,
                  contentType: DioMediaType('image', ext),
                );
          formData.files.add(
            MapEntry(
              'photos[]',
              multipartFile,
            ),
          );
        }
        response = await _dio.post<dynamic>(
          ApiEndpoints.complaintDetail(report.id),
          data: formData,
        );
      }

      final data = response.data;
      final code = _messageCode(data);
      return ComplaintSaveResult(
        report: data is Map
            ? ComplaintModel.fromJson(Map<String, dynamic>.from(data))
            : report,
        code: code,
      );
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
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
        detail: 'Existing complaint photo returned no image data',
      );
    }

    return MultipartFile.fromBytes(
      bytes,
      filename: filename,
      contentType: DioMediaType('image', extension),
    );
  }
}

class ComplaintSaveResult {
  const ComplaintSaveResult({
    required this.report,
    this.code,
  });

  final ComplaintModel report;
  final String? code;
}

class ComplaintCancelResult {
  const ComplaintCancelResult({this.code});

  final String? code;
}

final complaintRepositoryProvider = Provider<ComplaintRepository>((ref) {
  return ComplaintRepository(
    ref.watch(dioProvider),
    snapshots: ref.watch(listSnapshotStoreProvider),
  );
});
