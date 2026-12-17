import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_endpoints/api_endpoints.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/dio_client/dio_client.dart';
import '../../core/storage/list_snapshot_store.dart';
import '../../models/social_link_model/social_link_model.dart';

class SocialLinkRepository {
  SocialLinkRepository(this._dio, {ListSnapshotStore? snapshots})
      : _snapshots = snapshots;

  final Dio _dio;
  final ListSnapshotStore? _snapshots;

  Future<List<SocialLink>> fetchSocialLinks({CancelToken? cancelToken}) async {
    try {
      final response = await _dio.get<dynamic>(
        ApiEndpoints.socialLinks,
        cancelToken: cancelToken,
      );
      final rawItems =
          response.data is Map ? (response.data as Map)['data'] : response.data;
      if (rawItems is! List) {
        throw const FormatException('Invalid social links response');
      }

      final maps = rawItems
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList(growable: false);
      await _snapshots?.write(
        ListSnapshotStore.socialLinks,
        maps,
        shared: true,
      );
      return maps.map(SocialLink.fromJson).toList(growable: false);
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  List<SocialLink>? readCachedSocialLinks() {
    return decodeSnapshot(
      _snapshots,
      ListSnapshotStore.socialLinks,
      SocialLink.fromJson,
      shared: true,
    );
  }
}

final socialLinkRepositoryProvider = Provider<SocialLinkRepository>((ref) {
  return SocialLinkRepository(
    ref.watch(dioProvider),
    snapshots: ref.watch(listSnapshotStoreProvider),
  );
});
