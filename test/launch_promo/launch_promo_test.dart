import 'dart:io';
import 'dart:typed_data';

import 'package:cg_net_mobile/core/locale/app_locale_provider.dart';
import 'package:cg_net_mobile/core/network/api_exception.dart';
import 'package:cg_net_mobile/data/home_banner/home_banner_repository.dart';
import 'package:cg_net_mobile/data/launch_promo/launch_promo_cache.dart';
import 'package:cg_net_mobile/data/launch_promo/launch_promo_repository.dart';
import 'package:cg_net_mobile/models/advertisement_model/advertisement_model.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Dio dio;
  late LaunchPromoRepository repository;
  late _JsonAdapter adapter;

  setUp(() {
    adapter = _JsonAdapter();
    dio = Dio(BaseOptions(baseUrl: 'https://example.test/api'))
      ..httpClientAdapter = adapter;
    repository = LaunchPromoRepository(dio);
  });

  tearDown(() => dio.close());

  test('fetchBannerAssets returns all launch and home banner types', () async {
    final assets = await repository.fetchBannerAssets('my');

    expect(assets.skipTimerPromo?.image,
        'https://images.example.test/skip-myanmar');
    expect(assets.activeAdvertisements, hasLength(2));
    expect(
      assets.homeBanners.map((banner) => banner.image),
      ['https://images.example.test/banner'],
    );
    expect(adapter.requestCount, 1);
  });

  test('banner providers share one API request', () async {
    final container = ProviderContainer(
      overrides: [
        appLocaleProvider.overrideWith((ref) => 'en'),
        launchPromoRepositoryProvider.overrideWithValue(repository),
        launchPromoCacheStoreProvider.overrideWithValue(null),
        homeBannerCacheStoreProvider.overrideWithValue(null),
      ],
    );
    addTearDown(container.dispose);

    await Future.wait<Object?>([
      container.read(skipTimerPromoProvider.future),
      container.read(activeAdvertisementProvider.future),
      container.read(homeBannerProvider('en').future),
    ]);

    expect(adapter.requestCount, 1);
  });

  test('uses cached intro and advertisement images when offline', () async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final directory = await Directory.systemTemp.createTemp('launch_promos');
    addTearDown(() async {
      if (await directory.exists()) await directory.delete(recursive: true);
    });
    final imageClient = Dio(BaseOptions(responseType: ResponseType.bytes))
      ..httpClientAdapter = _PngAdapter();
    addTearDown(imageClient.close);
    final cache = LaunchPromoCache(
      preferences: preferences,
      cacheDirectory: () async => directory,
      imageClient: imageClient,
    );
    await cache.write(
      'en',
      skipTimerPromo: const SkipTimerPromo(
        image: 'https://images.example.test/intro',
        durationSeconds: 8,
      ),
      activeAdvertisements: const [
        Advertisement(image: 'https://images.example.test/ad'),
      ],
    );
    _setResponse(dio, '{"message":"offline"}', statusCode: 500);

    final container = ProviderContainer(
      overrides: [
        appLocaleProvider.overrideWith((ref) => 'en'),
        launchPromoRepositoryProvider.overrideWithValue(repository),
        launchPromoCacheStoreProvider.overrideWithValue(cache),
        homeBannerCacheStoreProvider.overrideWithValue(null),
      ],
    );
    addTearDown(container.dispose);

    final assets =
        await container.read(launchBannerAssetsProvider('en').future);

    expect(assets.skipTimerPromo?.image, 'https://images.example.test/intro');
    expect(assets.skipTimerPromo?.durationSeconds, 8);
    expect(
      await File(assets.skipTimerPromo!.localPath!).exists(),
      isTrue,
    );
    expect(assets.activeAdvertisements, hasLength(1));
    expect(
      await File(assets.activeAdvertisements.single.localPath!).exists(),
      isTrue,
    );
  });

  test('fetchSkipTimerPromo returns the first usable app entry promo',
      () async {
    final promo = await repository.fetchSkipTimerPromo('my');

    expect(promo, isNotNull);
    expect(promo!.image, 'https://images.example.test/skip-myanmar');
    expect(promo.durationSeconds, 8);
  });

  test('fetchSkipTimerPromo uses the default duration', () async {
    _setResponse(dio, '''
      {
        "data": [
          {
            "type": "app_entry",
            "image_url_en": "https://images.example.test/skip"
          }
        ]
      }
    ''');

    final promo = await repository.fetchSkipTimerPromo('en');

    expect(promo?.durationSeconds, 5);
  });

  test('fetchSkipTimerPromo returns null when no usable promo exists',
      () async {
    _setResponse(dio, '''
      {
        "data": [
          {"type": "app_entry"},
          {
            "type": "web_background",
            "image_url_en": "https://images.example.test/banner"
          }
        ]
      }
    ''');

    expect(await repository.fetchSkipTimerPromo('en'), isNull);
  });

  test('fetchActiveAdvertisement filters types and preserves API order',
      () async {
    final advertisements = await repository.fetchActiveAdvertisement('en');

    expect(
      advertisements.map((advertisement) => advertisement.image),
      [
        'https://images.example.test/ad-second',
        'https://images.example.test/ad-first',
      ],
    );
  });

  test('fetchActiveAdvertisement returns an empty list for an invalid shape',
      () async {
    _setResponse(dio, '{"data": null}');

    expect(await repository.fetchActiveAdvertisement('en'), isEmpty);
  });

  test('fetchActiveAdvertisement converts Dio errors to ApiException',
      () async {
    _setResponse(dio, '{"message":"Server error"}', statusCode: 500);

    await expectLater(
      repository.fetchActiveAdvertisement('en'),
      throwsA(
        isA<ApiException>().having(
          (error) => error.failure,
          'failure',
          ApiFailure.server,
        ),
      ),
    );
  });
}

void _setResponse(
  Dio dio,
  String body, {
  int statusCode = 200,
}) {
  dio.httpClientAdapter = _JsonAdapter(body: body, statusCode: statusCode);
}

class _JsonAdapter implements HttpClientAdapter {
  _JsonAdapter({
    String? body,
    this.statusCode = 200,
  }) : body = body ?? _promoResponse;

  final String body;
  final int statusCode;
  int requestCount = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requestCount++;
    return ResponseBody.fromString(
      body,
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _PngAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromBytes(
      _png,
      200,
      headers: {
        Headers.contentTypeHeader: ['image/png'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

final _png = Uint8List.fromList([
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
  0x00,
  0x00,
  0x00,
  0x00,
]);

const _promoResponse = '''
{
  "data": [
    {
      "id": 1,
      "type": "app_popup",
      "sort_order": 20,
      "image_url_en": "https://images.example.test/ad-second"
    },
    {
      "id": 2,
      "type": "app_entry",
      "sort_order": 7,
      "image_url_my": "https://images.example.test/skip-myanmar",
      "duration": 8
    },
    {
      "id": 3,
      "type": "app_popup",
      "sort_order": 1,
      "image_url_en": "https://images.example.test/ad-first"
    },
    {
      "id": 4,
      "type": "app_entry",
      "sort_order": 1,
      "image_url_en": "https://images.example.test/skip-english",
      "duration": 2
    },
    {
      "id": 5,
      "type": "web_background",
      "image_url_en": "https://images.example.test/banner"
    }
  ]
}
''';
