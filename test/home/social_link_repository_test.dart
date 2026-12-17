import 'dart:typed_data';

import 'package:cg_net_mobile/core/network/api_endpoints/api_endpoints.dart';
import 'package:cg_net_mobile/core/storage/list_snapshot_store.dart';
import 'package:cg_net_mobile/data/social_link/social_link_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('fetches and parses social links from the backend', () async {
    final requests = <RequestOptions>[];
    final dio = Dio(BaseOptions(baseUrl: 'https://api.example.test/api'))
      ..httpClientAdapter = _ResponseAdapter((options) {
        requests.add(options);
        return ResponseBody.fromString(
          '{"data":[{"id":1,"platform":"TitTok","url":"https://www.tiktok.com/@yaung.ni.oo.wifi"},{"id":2,"platform":"Facebook","url":"https://www.facebook.com/Chenguangnet/"},{"id":3,"platform":"WeChat","url":"https://www.wechat.com/en"}]}',
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      });

    final preferences = await SharedPreferences.getInstance();
    final repository = SocialLinkRepository(
      dio,
      snapshots: ListSnapshotStore(preferences),
    );
    final links = await repository.fetchSocialLinks();

    expect(requests.single.path, ApiEndpoints.socialLinks);
    expect(
        links.map((link) => link.platform), ['TitTok', 'Facebook', 'WeChat']);
    expect(links.map((link) => link.url), [
      'https://www.tiktok.com/@yaung.ni.oo.wifi',
      'https://www.facebook.com/Chenguangnet/',
      'https://www.wechat.com/en',
    ]);
    expect(
      repository.readCachedSocialLinks()?.map((link) => link.url),
      links.map((link) => link.url),
    );
  });
}

class _ResponseAdapter implements HttpClientAdapter {
  _ResponseAdapter(this.respond);

  final ResponseBody Function(RequestOptions options) respond;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    await requestStream?.drain<void>();
    return respond(options);
  }

  @override
  void close({bool force = false}) {}
}
