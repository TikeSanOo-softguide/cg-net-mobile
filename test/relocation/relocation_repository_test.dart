import 'dart:async';
import 'dart:typed_data';

import 'package:cg_net_mobile/core/network/api_endpoints/api_endpoints.dart';
import 'package:cg_net_mobile/core/network/api_exception.dart';
import 'package:cg_net_mobile/core/utils/image_url_helper.dart';
import 'package:cg_net_mobile/data/requests/relocation/relocation_repository.dart';
import 'package:cg_net_mobile/models/requests/relocation/relocation_request_model.dart';
import 'package:cg_net_mobile/pages/requests/relocation/relocation_controller.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('blocks a new relocation request while one is under review', () async {
    final dio = _dio((_) => _jsonResponse('{}'));
    final controller = RelocationController(RelocationRepository(dio));
    addTearDown(controller.dispose);
    controller.state = const RelocationState(
      status: RelocationStatus.success,
      requests: [
        RelocationRequestModel(
          id: '11',
          userId: 8,
          broadbandAccountNumber: 'BB-22',
          currentAddress: 'Old address',
          newAddress: 'New address',
          contactName: 'Alex Example',
          contactPhone: '09977456789',
          status: 'Under Review',
        ),
      ],
    );

    final saved = await controller.saveRequest(
      const RelocationRequestModel(
        id: '',
        userId: 8,
        broadbandAccountNumber: 'BB-22',
        currentAddress: 'Old address',
        newAddress: 'Another address',
        contactName: 'Alex Example',
        contactPhone: '09977456789',
      ),
    );

    expect(saved, isNull);
    expect(controller.state.errorMessage, 'relocation.already_exists');
    expect(controller.state.isSubmitting, isFalse);
  });

  test('propagates save validation errors for inline field handling', () async {
    final dio = _dio(
      (_) => _jsonResponse(
        '{"message":"The contact phone field is invalid.","errors":{"contact_phone":["Use a valid phone number."]}}',
        statusCode: 422,
      ),
    );
    final controller = RelocationController(RelocationRepository(dio));
    addTearDown(controller.dispose);
    final request = const RelocationRequestModel(
      id: '',
      userId: 8,
      currentAddress: 'Old address',
      newAddress: 'New address',
      contactName: 'Alex Example',
      contactPhone: '09977456789',
    );

    await expectLater(
      controller.saveRequest(request),
      throwsA(isA<ApiException>()),
    );

    expect(controller.state.isSubmitting, isFalse);
    expect(controller.state.errorMessage, isNull);
  });

  test('fetches once per broadband account and reloads when it changes',
      () async {
    final dio = _dio(
      (_) => _jsonResponse(
        '{"data":[{"id":11,"user_id":8,"broadband_account_number":"BB-OLD",'
        '"current_address":"Old address","new_address":"New address",'
        '"contact_name":"Alex Example","contact_phone":"09977456789"}]}',
      ),
    );
    final controller = RelocationController(RelocationRepository(dio));
    addTearDown(controller.dispose);

    await controller.fetchRequestsForAccount('BB-OLD');
    expect(controller.state.requests.single.broadbandAccountNumber, 'BB-OLD');

    final response = Completer<ResponseBody>();
    dio.httpClientAdapter = _AsyncResponseAdapter((_) => response.future);

    await controller.fetchRequestsForAccount('BB-OLD');
    expect(controller.state.requests.single.broadbandAccountNumber, 'BB-OLD');

    final fetch = controller.fetchRequestsForAccount('BB-NEW');

    expect(controller.state.status, RelocationStatus.loading);
    expect(controller.state.requests, isEmpty);

    response.complete(_jsonResponse('{"data":[]}'));
    await fetch;

    expect(controller.state.status, RelocationStatus.success);
    expect(controller.state.requests, isEmpty);
  });

  test('filters by current account but keeps requests without an account',
      () async {
    final dio = _dio(
      (_) => _jsonResponse(
        '{"data":['
        '{"id":11,"broadband_account_number":"BB-11"},'
        '{"id":12,"broadband_account_number":"BB-22"},'
        '{"id":13,"broadband_account_number":null},'
        '{"id":14,"broadband_account_number":""}'
        ']}',
      ),
    );
    final controller = RelocationController(RelocationRepository(dio));
    addTearDown(controller.dispose);

    await controller.fetchRequestsForAccount(null);
    expect(
      controller.state.requests.map((request) => request.id),
      ['13', '14'],
    );

    await controller.fetchRequestsForAccount('BB-11');
    expect(
      controller.state.requests.map((request) => request.id),
      ['11', '13', '14'],
    );
  });

  test('supports nullable broadband account, preferred date and details',
      () async {
    final model = RelocationRequestModel.fromJson({
      'id': 13,
      'user_id': 8,
      'broadband_account_number': null,
      'current_address': 'Old address',
      'new_address': 'New address',
      'preferred_date': null,
      'contact_name': 'Alex Example',
      'contact_phone': '09977456789',
      'details': null,
      'status': 'under_review',
      'created_at': '2026-10-19T10:00:00Z',
      'updated_at': '2026-10-19T10:00:00Z',
    });

    expect(model.broadbandAccountNumber, isNull);
    expect(model.preferredDate, isNull);
    expect(model.details, isNull);
    expect(model.latitude, isNull);
    expect(model.toJson(), {
      'user_id': 8,
      'current_address': 'Old address',
      'new_address': 'New address',
      'contact_name': 'Alex Example',
      'contact_phone': '09977456789',
      'status': 'under_review',
    });
  });

  test('parses and serializes optional relocation location fields', () {
    final model = RelocationRequestModel.fromJson({
      'id': 13,
      'user_id': 8,
      'current_address': 'Old address',
      'new_address': 'New address',
      'contact_name': 'Alex Example',
      'contact_phone': '09977456789',
      'latitude': 16.8661123,
      'longitude': 96.1951123,
      'accuracy': 12.5,
      'location_source': 'custom',
      'location_description': 'Near the market gate',
      'status': 'under_review',
    });

    expect(model.latitude, 16.8661123);
    expect(model.longitude, 96.1951123);
    expect(model.accuracyMeters, 12.5);
    expect(model.locationSource, 'custom');
    expect(model.locationDescription, 'Near the market gate');
    expect(model.toJson()['latitude'], '16.8661123');
    expect(model.toJson()['longitude'], '96.1951123');
    expect(model.toJson()['accuracy'], '12.50');
    expect(model.toJson()['location_source'], 'custom');
    expect(model.toJson()['location_description'], 'Near the market gate');
  });

  test('resolves backend image_url for relocation edit photo preview', () {
    const storedImagePath = 'service-request/relocations/relocation.jpg';
    final model = RelocationRequestModel.fromJson({
      'id': 13,
      'user_id': 8,
      'current_address': 'Old address',
      'new_address': 'New address',
      'contact_name': 'Alex Example',
      'contact_phone': '09977456789',
      'image_url': storedImagePath,
    });

    expect(
      model.photos.single['image_url'],
      ImageUrlHelper.resolve({'image_url': storedImagePath}),
    );
    expect(model.photos.single['image_url'], startsWith('http'));
  });

  test('uses the relocation API routes and request payload', () async {
    final requests = <RequestOptions>[];
    final dio = _dio((options) {
      requests.add(options);
      if (options.method == 'GET') {
        return _jsonResponse(
          '{"data":[{"id":11,"user_id":8,"broadband_account_number":"BB-22",'
          '"current_address":"Old address","new_address":"New address",'
          '"preferred_date":"2026-12-01","contact_name":"Alex Example",'
          '"contact_phone":"09977456789",'
          '"details":"Move upstairs","status":"under_review"}]}',
        );
      }
      if (options.method == 'POST') {
        return _jsonResponse(
          '{"code":"MSG-REQ-002","data":{"id":12,"user_id":8,"broadband_account_number":"BB-22",'
          '"current_address":"Old address","new_address":"New address",'
          '"preferred_date":"2026-12-01","contact_name":"Alex Example",'
          '"contact_phone":"09977456789",'
          '"details":"Move upstairs","status":"under_review"}}',
        );
      }
      if (options.method == 'PUT') {
        return _jsonResponse(
          '{"code":"MSG-REQ-003","data":{"id":12,"user_id":8,"broadband_account_number":"BB-22",'
          '"current_address":"Old address","new_address":"New address",'
          '"preferred_date":"2026-12-01","contact_name":"Alex Example",'
          '"contact_phone":"09977456789",'
          '"details":"Move upstairs","status":"under_review"}}',
        );
      }
      if (options.method == 'PATCH') {
        return _jsonResponse('{"code":"MSG-REQ-001"}');
      }
      return _jsonResponse('{}');
    });
    final repository = RelocationRepository(dio);
    final request = RelocationRequestModel(
      id: '',
      userId: 8,
      broadbandAccountNumber: 'BB-22',
      currentAddress: 'Old address',
      newAddress: 'New address',
      contactName: 'Alex Example',
      preferredDate: DateTime(2026, 12, 1),
      contactPhone: '09977456789',
      details: 'Move upstairs',
    );

    final loaded = await repository.fetchRequests();
    final created = await repository.createRequest(request);
    final updated = await repository.updateRequest(created.request);
    final cancellationCode = await repository.cancelRequest(created.request.id);

    expect(loaded.single.id, '11');
    expect(loaded.single.preferredDate, DateTime(2026, 12, 1));
    expect(created.request.id, '12');
    expect(created.code, 'MSG-REQ-002');
    expect(updated.request.id, created.request.id);
    expect(updated.request.currentAddress, created.request.currentAddress);
    expect(updated.code, 'MSG-REQ-003');
    expect(cancellationCode, 'MSG-REQ-001');
    expect(
      requests.map((item) => (item.method, item.path)),
      [
        ('GET', ApiEndpoints.relocationRequests),
        ('POST', ApiEndpoints.createRelocationRequest),
        ('PUT', ApiEndpoints.relocationRequest('12')),
        ('PATCH', ApiEndpoints.cancelRelocationRequest('12')),
      ],
    );
    expect(
      requests[1].data,
      {
        'user_id': 8,
        'broadband_account_number': 'BB-22',
        'current_address': 'Old address',
        'new_address': 'New address',
        'preferred_date': '2026-12-01',
        'contact_name': 'Alex Example',
        'contact_phone': '09977456789',
        'details': 'Move upstairs',
        'status': 'under_review',
      },
    );
  });
}

Dio _dio(ResponseBody Function(RequestOptions options) respond) {
  final dio = Dio(BaseOptions(baseUrl: 'https://api.example.test/api'));
  dio.httpClientAdapter = _ResponseAdapter(respond);
  return dio;
}

ResponseBody _jsonResponse(String body, {int statusCode = 200}) {
  return ResponseBody.fromString(
    body,
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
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
    return respond(options);
  }

  @override
  void close({bool force = false}) {}
}

class _AsyncResponseAdapter implements HttpClientAdapter {
  _AsyncResponseAdapter(this.respond);

  final Future<ResponseBody> Function(RequestOptions options) respond;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    return respond(options);
  }

  @override
  void close({bool force = false}) {}
}
