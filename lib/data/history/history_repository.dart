import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_endpoints/api_endpoints.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/dio_client/dio_client.dart';
import '../../core/storage/list_snapshot_store.dart';
import '../../models/history_model/history_model.dart';

class HistoryRepository {
  HistoryRepository(this._dio, {ListSnapshotStore? snapshots})
      : _snapshots = snapshots;

  final Dio _dio;
  final ListSnapshotStore? _snapshots;

  Future<List<HistoryModel>> fetch({
    String? type,
    CancelToken? cancelToken,
  }) {
    return _load(
      path: ApiEndpoints.transactions,
      type: type,
      cancelToken: cancelToken,
    );
  }

  Future<List<HistoryModel>> fetchService({
    CancelToken? cancelToken,
  }) {
    return _load(
      path: ApiEndpoints.internetBillHistory,
      cancelToken: cancelToken,
      snapshotFeature: ListSnapshotStore.serviceHistory,
    );
  }

  List<HistoryModel>? readCachedServiceHistory() {
    return decodeSnapshot(
      _snapshots,
      ListSnapshotStore.serviceHistory,
      HistoryModel.fromJson,
    );
  }

  Future<({num incoming, num outgoing})> fetchFlowTotals({
    required DateTime from,
    required DateTime to,
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _dio.get<dynamic>(
        ApiEndpoints.transactionsSummary,
        queryParameters: {
          'from': DateTime(from.year, from.month, from.day)
              .toIso8601String()
              .split('T')
              .first,
          'to': DateTime(to.year, to.month, to.day)
              .toIso8601String()
              .split('T')
              .first,
        },
        cancelToken: cancelToken,
      );
      final data = response.data;
      final map = data is Map && data['data'] is Map
          ? Map<String, dynamic>.from(data['data'] as Map)
          : data is Map
              ? Map<String, dynamic>.from(data)
              : <String, dynamic>{};
      return (
        incoming: _toNum(map['in']),
        outgoing: _toNum(map['out']),
      );
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  num _toNum(Object? value) {
    if (value is num) return value;
    return num.tryParse(value?.toString() ?? '') ?? 0;
  }

  Future<HistoryModel> fetchById(
    String id, {
    CancelToken? cancelToken,
  }) {
    return _loadOne(
      path: ApiEndpoints.transactionDetail(_requiredId(id)),
      cancelToken: cancelToken,
    );
  }

  Future<HistoryModel> fetchServiceById(
    String id, {
    CancelToken? cancelToken,
  }) {
    return _loadOne(
      path: ApiEndpoints.internetBillHistoryDetail(_requiredId(id)),
      cancelToken: cancelToken,
    );
  }

  String _requiredId(String id) {
    final historyId = id.trim();
    if (historyId.isEmpty) {
      throw ArgumentError.value(id, 'id', 'Must not be empty.');
    }
    return historyId;
  }

  Future<HistoryModel> _loadOne({
    required String path,
    CancelToken? cancelToken,
  }) async {
    final historyPath = path.trim();
    if (historyPath.isEmpty) {
      throw ArgumentError.value(path, 'path', 'Must not be empty.');
    }

    try {
      final response = await _dio.get<dynamic>(
        historyPath,
        cancelToken: cancelToken,
      );
      final data = response.data;
      if (data is Map && data['data'] is Map) {
        return HistoryModel.fromJson(
          Map<String, dynamic>.from(data['data'] as Map),
        );
      }
      if (data is Map) {
        return HistoryModel.fromJson(Map<String, dynamic>.from(data));
      }
      throw const ApiException(ApiFailure.unknown);
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<List<HistoryModel>> _load({
    required String path,
    String? type,
    CancelToken? cancelToken,
    String? snapshotFeature,
  }) async {
    final normalizedType = type?.trim();
    if (normalizedType != null && normalizedType.isEmpty) {
      throw ArgumentError.value(type, 'type', 'Must not be empty.');
    }

    try {
      final response = await _dio.get<dynamic>(
        path,
        queryParameters: normalizedType == null
            ? null
            : {'type': normalizedType},
        cancelToken: cancelToken,
      );

      final items = _responseItems(response.data);
      final maps = items
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
      if (snapshotFeature != null) {
        await _snapshots?.write(snapshotFeature, maps);
      }
      return maps
          .where((item) {
            if (normalizedType == null) {
              return true;
            }
            final itemType = item['type']?.toString().trim().toLowerCase() ?? '';
            if (normalizedType.toLowerCase() == 'ftth_bill') {
              return itemType == 'ftth_bill' || itemType == 'cg_bill';
            }
            if (normalizedType.toLowerCase() == 'topup') {
              return itemType == 'topup' ||
                  itemType == 'refund' ||
                  itemType == 'adjustment' ||
                  itemType == 'adjust';
            }
            return itemType == normalizedType.toLowerCase();
          })
          .map(
            (item) => HistoryModel.fromJson(
              Map<String, dynamic>.from(item),
            ),
          )
          .toList();
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  List<dynamic> _responseItems(Object? responseData) {
    if (responseData is List) return responseData;
    if (responseData is Map && responseData['data'] is List) {
      return responseData['data'] as List;
    }
    throw const ApiException(ApiFailure.unknown);
  }
}

final historyRepositoryProvider = Provider<HistoryRepository>((ref) {
  return HistoryRepository(
    ref.watch(dioProvider),
    snapshots: ref.watch(listSnapshotStoreProvider),
  );
});
