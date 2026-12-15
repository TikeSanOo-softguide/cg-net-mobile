import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_endpoints/api_endpoints.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/dio_client/dio_client.dart';
import '../../../models/package_model/package_model.dart';

class PackageListRepository {
  PackageListRepository(this._dio);

  final Dio _dio;

  /// Web-app package catalog from backend.
  Future<List<PackageModel>> fetchPackages() async {
    try {
      final response = await _dio.get<dynamic>(ApiEndpoints.availablePlans);
      final data = response.data;
      final list = (data is Map && data['data'] is List)
          ? data['data'] as List
          : (data is List ? data : const []);
      return list
          .map(
            (e) => PackageModel.fromJson(Map<String, dynamic>.from(e as Map)),
          )
          .toList();
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }
}

final packageListRepositoryProvider = Provider<PackageListRepository>((ref) {
  return PackageListRepository(ref.watch(dioProvider));
});
