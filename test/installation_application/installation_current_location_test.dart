import 'dart:async';
import 'dart:typed_data';

import 'package:cg_net_mobile/data/requests/installation_application/installation_application_repository.dart';
import 'package:cg_net_mobile/models/requests/installation_application/installation_application_model.dart';
import 'package:cg_net_mobile/pages/requests/installation_application/installation_application_controller.dart';
import 'package:cg_net_mobile/pages/requests/installation_application/installation_current_location.dart';
import 'package:cg_net_mobile/pages/requests/installation_application/installation_request_draft.dart';
import 'package:dio/dio.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });

  test('accuracy bands match the production thresholds', () {
    expect(installationAccuracyBand(0), InstallationAccuracyBand.good);
    expect(installationAccuracyBand(20), InstallationAccuracyBand.good);
    expect(installationAccuracyBand(20.01), InstallationAccuracyBand.warning);
    expect(installationAccuracyBand(50), InstallationAccuracyBand.warning);
    expect(installationAccuracyBand(50.01), InstallationAccuracyBand.retry);
  });

  test('coordinates round to 7 places and accuracy to 2', () {
    expect(roundInstallationCoordinate(16.866112345678), 16.8661123);
    expect(roundInstallationAccuracy(12.345), 12.35);
  });

  test('placeholder location names are not submitted', () {
    expect(installationLocationLabelForSubmit(''), isNull);
    expect(installationLocationLabelForSubmit('   '), isNull);
    expect(
      installationLocationLabelForSubmit(
        'installationApplication.location_name_unavailable',
      ),
      isNull,
    );
    expect(
      installationLocationLabelForSubmit(
        'installationApplication.location_name_loading',
      ),
      isNull,
    );
    expect(
      installationLocationLabelForSubmit('Pyay Road, Kamayut'),
      'Pyay Road, Kamayut',
    );
  });

  test('permission is requested before the GPS switch is checked', () async {
    final client = _FakeLocationClient(
      permission: LocationPermission.denied,
      permissionAfterRequest: LocationPermission.whileInUse,
      serviceEnabled: false,
    );

    await expectLater(
      readCurrentLocation(client: client),
      throwsA(
        isA<InstallationLocationException>().having(
          (error) => error.failure,
          'failure',
          InstallationLocationFailure.serviceDisabled,
        ),
      ),
    );
    expect(client.permissionRequests, 1);
    expect(client.serviceChecks, 1);
    expect(client.positionReads, 0);
  });

  test('permanent denial does not request permission again', () async {
    final client = _FakeLocationClient(
      permission: LocationPermission.deniedForever,
    );

    await expectLater(
      readCurrentLocation(client: client),
      throwsA(
        isA<InstallationLocationException>().having(
          (error) => error.failure,
          'failure',
          InstallationLocationFailure.permissionDeniedForever,
        ),
      ),
    );
    expect(client.permissionRequests, 0);
    expect(client.serviceChecks, 0);
  });

  test('fused settings combine satellite and network location', () {
    final android = fusedLocationSettings('android');
    final ios = fusedLocationSettings('ios');

    expect(android, isA<AndroidSettings>());
    expect((android as AndroidSettings).forceLocationManager, isFalse);
    expect(android.accuracy, LocationAccuracy.high);
    expect(ios, isA<AppleSettings>());
    expect((ios as AppleSettings).accuracy, LocationAccuracy.best);
  });

  test('a coarse sample is replaced when a finer fix arrives', () async {
    final client = _FakeLocationClient(
      samples: [
        _position(latitude: 16.80, longitude: 96.10, accuracy: 120),
        _position(
          latitude: 16.866112349,
          longitude: 96.195112349,
          accuracy: 14,
        ),
      ],
    );

    final fix = await readCurrentLocation(client: client);

    expect(fix.latitude, 16.8661123);
    expect(fix.longitude, 96.1951123);
    expect(fix.accuracyMeters, 14);
    expect(client.positionReads, 1);
  });

  test('the best sample is kept when the stream ends above 20 meters', () async {
    final client = _FakeLocationClient(
      samples: [
        _position(latitude: 16.80, longitude: 96.10, accuracy: 90),
        _position(latitude: 16.81, longitude: 96.11, accuracy: 42),
      ],
    );

    final fix = await readCurrentLocation(
      client: client,
      acceptAfter: Duration.zero,
    );

    expect(fix.latitude, 16.81);
    expect(fix.accuracyMeters, 42);
  });

  test('a GPS timeout is retried once', () async {
    final client = _FakeLocationClient(
      positionError: TimeoutException('gps'),
    );

    await expectLater(
      readCurrentLocation(client: client),
      throwsA(
        isA<InstallationLocationException>().having(
          (error) => error.failure,
          'failure',
          InstallationLocationFailure.timeout,
        ),
      ),
    );
    expect(client.positionReads, 2);
  });

  test('a GPS fix stores rounded accuracy and the fix time', () async {
    final client = _FakeLocationClient(
      position: Position(
        latitude: 16.866112349,
        longitude: 96.195112349,
        timestamp: DateTime.utc(2026, 12, 14, 5, 30),
        accuracy: 18.239,
        altitude: 0,
        altitudeAccuracy: 0,
        heading: 0,
        headingAccuracy: 0,
        speed: 0,
        speedAccuracy: 0,
      ),
    );

    final fix = await readCurrentLocation(client: client);

    expect(fix.latitude, 16.8661123);
    expect(fix.longitude, 96.1951123);
    expect(fix.accuracyMeters, 18.24);
    expect(fix.capturedAt, DateTime.utc(2026, 12, 14, 5, 30));
  });

  test('unknown accuracy is omitted and does not look like a good fix', () async {
    final client = _FakeLocationClient(
      position: Position(
        latitude: 16.8,
        longitude: 96.1,
        timestamp: DateTime.utc(2026, 12, 14),
        accuracy: -1,
        altitude: 0,
        altitudeAccuracy: 0,
        heading: 0,
        headingAccuracy: 0,
        speed: 0,
        speedAccuracy: 0,
      ),
    );

    final fix = await readCurrentLocation(client: client);

    expect(fix.accuracyMeters, isNull);
  });

  test('draft omits placeholder labels and keeps accuracy', () {
    final notifier = InstallationRequestDraftNotifier()
      ..setProduct(
        const InstallationApplicationOption(
          productId: '249',
          productName: '100M',
        ),
      )
      ..setLocation(
        latitude: 16.866112349,
        longitude: 96.195112349,
        source: InstallationLocationSource.current,
        locationLabel: 'installationApplication.location_name_unavailable',
        accuracyMeters: 42.239,
        capturedAt: DateTime.utc(2026, 12, 14, 5, 30),
      );

    final request = notifier.state.toRequest();

    expect(request.latitude, 16.8661123);
    expect(request.longitude, 96.1951123);
    expect(request.accuracyMeters, 42.24);
    expect(request.capturedAt, DateTime.utc(2026, 12, 14, 5, 30));
    expect(request.toJson()['latitude'], '16.8661123');
    expect(request.toJson()['longitude'], '96.1951123');
    expect(request.toJson()['accuracy'], '42.24');
    expect(request.toJson()['captured_at'], '2026-12-14T05:30:00.000Z');
    expect(request.packageDetail?['location_source'], 'current');
    expect(request.packageDetail?.containsKey('location_description'), isFalse);
  });

  test('overlapping saves share one create request', () async {
    final gate = Completer<void>();
    final adapter = _GateAdapter(gate);
    final dio = Dio();
    dio.httpClientAdapter = adapter;
    final controller = InstallationApplicationController(
      InstallationApplicationRepository(dio),
    );
    const request = InstallationApplicationModel(
      id: '',
      userId: 1,
      name: 'Applicant',
      address: 'Inya Road',
      phone: '09123456789',
      photos: [],
      note: null,
      latitude: 16.8661,
      longitude: 96.1951,
    );

    final first = controller.saveRequest(request);
    final second = controller.saveRequest(request);

    expect(identical(first, second), isTrue);
    for (var i = 0; i < 50 && adapter.posts == 0; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(adapter.posts, 1);
    gate.complete();
    await Future.wait([first, second]);
    expect(adapter.posts, 1);
  });
}

Position _position({
  required double latitude,
  required double longitude,
  required double accuracy,
}) {
  return Position(
    latitude: latitude,
    longitude: longitude,
    timestamp: DateTime.utc(2026, 12, 14, 5, 30),
    accuracy: accuracy,
    altitude: 0,
    altitudeAccuracy: 0,
    heading: 0,
    headingAccuracy: 0,
    speed: 0,
    speedAccuracy: 0,
  );
}

class _FakeLocationClient extends InstallationLocationClient {
  _FakeLocationClient({
    this.permission = LocationPermission.whileInUse,
    this.permissionAfterRequest,
    this.serviceEnabled = true,
    this.position,
    this.samples = const [],
    this.positionError,
  });

  LocationPermission permission;
  final LocationPermission? permissionAfterRequest;
  final bool serviceEnabled;
  final Position? position;
  final List<Position> samples;
  final Object? positionError;
  int permissionRequests = 0;
  int serviceChecks = 0;
  int positionReads = 0;

  @override
  Future<LocationPermission> checkPermission() async => permission;

  @override
  Future<LocationPermission> requestPermission() async {
    permissionRequests++;
    permission = permissionAfterRequest ?? permission;
    return permission;
  }

  @override
  Future<bool> isServiceEnabled() async {
    serviceChecks++;
    return serviceEnabled;
  }

  @override
  Stream<Position> positionSamples() async* {
    positionReads++;
    final error = positionError;
    if (error != null) {
      throw error;
    }
    if (samples.isNotEmpty) {
      for (final sample in samples) {
        yield sample;
      }
      return;
    }
    final single = position;
    if (single != null) yield single;
  }
}

class _GateAdapter implements HttpClientAdapter {
  _GateAdapter(this.gate);

  final Completer<void> gate;
  int posts = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    await requestStream?.drain<void>();
    if (options.method == 'POST') {
      posts++;
      await gate.future;
      return ResponseBody.fromString(
        '{"data":{"id":"99","user_id":1,"contact_name":"Applicant",'
        '"address":"Inya Road","contact_phone":"09123456789","photos":[],'
        '"status":"under_review"}}',
        201,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    return ResponseBody.fromString(
      '{"data":[]}',
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
