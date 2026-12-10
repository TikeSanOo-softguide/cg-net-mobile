import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_endpoints/api_endpoints.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/dio_client/dio_client.dart';
import '../../../models/package_model/package_model.dart';
import 'package_catalog.dart';

class PackageListRepository {
  PackageListRepository(this._dio);

  final Dio _dio;

  /// Catalog from `GET /web-app/products/{cg-net|ftth|cg}`.
  ///
  /// Order, names, and template color come from that response.
  Future<List<PackageModel>> fetchCatalog(PackageCatalog catalog) async {
    try {
      final response = await _dio.get<dynamic>(_path(catalog));
      final data = response.data;
      final list = data is Map && data['result'] is List
          ? data['result'] as List
          : const [];
      return [
        for (final item in list)
          if (item is Map)
            PackageModel.fromCgNetProduct(Map<String, dynamic>.from(item)),
      ];
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  String _path(PackageCatalog catalog) => switch (catalog) {
        PackageCatalog.cgNet => ApiEndpoints.cgNetProducts,
        PackageCatalog.ftth => ApiEndpoints.ftthProducts,
        PackageCatalog.cg => ApiEndpoints.cgRouterProducts,
      };
}

final packageListRepositoryProvider = Provider<PackageListRepository>((ref) {
  return PackageListRepository(ref.watch(dioProvider));
});
