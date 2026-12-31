import 'dart:io';
import 'dart:typed_data';

import 'package:cg_net_mobile/core/network/api_endpoints/api_endpoints.dart';
import 'package:cg_net_mobile/core/utils/image_url_helper.dart';
import 'package:cg_net_mobile/data/requests/installation_application/installation_application_repository.dart';
import 'package:cg_net_mobile/models/requests/installation_application/installation_application_model.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses and serializes installation application fields', () {
    final model = InstallationApplicationModel.fromJson({
      'id': 13,
      'user_id': 8,
      'service_type': 'FTTH',
      'contact_name': 'Applicant Name',
      'package_detail': {
        'product_id': '249',
        'product_name': '办公移动网_100M_月',
        'product_name_en': 'Office mobile 100M',
        'product_name_my': 'ရုံးမိုဘိုင်း 100M',
        'product_name_zh': '办公移动网_100M_月',
        'product_line': '移动网_办公',
        'product_line_en': 'Office mobile',
        'product_line_my': 'ရုံးမိုဘိုင်း',
        'product_line_zh': '移动网_办公',
        'product_speed': '100M',
        'product_price': 2000,
        'installation_fee': 500,
        'month_cycle': 1,
        'month_cycle_unit': '月',
      },
      'address': 'Installation address',
      'contact_phone': '09123456789',
      'latitude': 16.8661,
      'longitude': 96.1951,
      'quantity': 3,
      'photos': [
        {'url': 'https://example.test/photo.jpg'},
      ],
      'note': null,
      'status': 'under_review',
      'created_at': '2026-10-19T10:00:00Z',
      'updated_at': '2026-10-19T10:00:00Z',
    });

    expect(model.id, '13');
    expect(model.serviceType, 'FTTH');
    expect(model.name, 'Applicant Name');
    expect(model.productId, '249');
    expect(model.productName, '办公移动网_100M_月');
    expect(model.productNameFor('my'), 'ရုံးမိုဘိုင်း 100M');
    expect(model.productNameFor('en'), 'Office mobile 100M');
    expect(model.productLineFor('my'), 'ရုံးမိုဘိုင်း');
    expect(model.productLineFor('en'), 'Office mobile');
    expect(model.packageDetail?['product_speed'], '100M');
    expect(model.latitude, 16.8661);
    expect(model.longitude, 96.1951);
    expect(model.quantity, 3);
    expect(model.photos, [
      {'url': 'https://example.test/photo.jpg'},
    ]);
    expect(model.toJson(), {
      'user_id': 8,
      'service_type': 'FTTH',
      'contact_name': 'Applicant Name',
      'package_detail': {
        'product_id': '249',
        'product_name': '办公移动网_100M_月',
        'product_name_en': 'Office mobile 100M',
        'product_name_my': 'ရုံးမိုဘိုင်း 100M',
        'product_name_zh': '办公移动网_100M_月',
        'product_line': '移动网_办公',
        'product_line_en': 'Office mobile',
        'product_line_my': 'ရုံးမိုဘိုင်း',
        'product_line_zh': '移动网_办公',
        'product_speed': '100M',
        'product_price': 2000,
        'installation_fee': 500,
        'month_cycle': 1,
        'month_cycle_unit': '月',
      },
      'address': 'Installation address',
      'contact_phone': '09123456789',
      'latitude': '16.8661000',
      'longitude': '96.1951000',
      'accuracy': null,
      'captured_at': null,
      'quantity': 3,
      'photos': [
        {'url': 'https://example.test/photo.jpg'},
      ],
      'note': null,
      'status': 'under_review',
    });
  });

  test('reads the installation API image_url field', () {
    final model = InstallationApplicationModel.fromJson({
      'id': 102,
      'image_url': '/storage/installations/site.jpg',
    });

    expect(model.photos, [
      {
        'image_url': ImageUrlHelper.resolve({
          'image_url': '/storage/installations/site.jpg',
        }),
      },
    ]);
  });

  test('resolves relative image paths in installation photo lists', () {
    final model = InstallationApplicationModel.fromJson({
      'id': 102,
      'photos': [
        {'url': '/storage/installations/site.jpg'},
      ],
    });

    expect(
      model.photos.single['url'],
      ImageUrlHelper.resolve({
        'image_url': '/storage/installations/site.jpg',
      }),
    );
  });

  test('rewrites loopback image hosts to the configured API host', () {
    final apiUri = Uri.parse(ApiEndpoints.baseUrl);
    final imageUri = Uri.parse(
      'http://127.0.0.1:8000/storage/service-request/installations/site.jpg',
    );

    expect(
      ImageUrlHelper.resolve({'image_url': imageUri.toString()}),
      imageUri
          .replace(
            scheme: apiUri.scheme,
            host: apiUri.host,
            port: apiUri.hasPort ? apiUri.port : null,
          )
          .toString(),
    );
  });

  test('preserves image URLs on external hosts', () {
    const url = 'https://cdn.example.test/storage/installations/site.jpg';

    expect(ImageUrlHelper.resolve({'image_url': url}), url);
  });

  test('submits the installation payload without photos', () async {
    final requests = <RequestOptions>[];
    final repository = InstallationApplicationRepository(
      _dio((options) {
        requests.add(options);
        if (options.method == 'GET') {
          return _jsonResponse(
            '{"data":[{"id":11,"user_id":8,"contact_name":"Applicant Name",'
            '"package_detail":{"product_id":"249","product_name":"100M"},'
            '"address":"Installation address",'
            '"contact_phone":"09123456789","photos":[],"status":"under_review"}]}',
          );
        }
        if (options.method == 'POST') {
          return _jsonResponse(
            '{"code":"MSG-REQ-002","level":"success",'
            '"message":"Installation application submitted.",'
            '"data":{"id":12,"user_id":8,"contact_name":"Applicant Name",'
            '"package_detail":{"product_id":"249","product_name":"100M"},'
            '"address":"Installation address",'
            '"contact_phone":"09123456789","photos":[],"status":"under_review"}}',
          );
        }
        if (options.method == 'PUT') {
          return _jsonResponse(
            '{"code":"MSG-REQ-003","level":"success",'
            '"message":"Installation application updated.",'
            '"data":{"id":12,"status":"under_review"}}',
          );
        }
        if (options.method == 'PATCH') {
          return _jsonResponse(
            '{"code":"MSG-REQ-001","level":"success",'
            '"message":"Installation application cancelled.",'
            '"data":{"id":12,"status":"cancelled"}}',
          );
        }
        return _jsonResponse('{}');
      }),
    );
    const request = InstallationApplicationModel(
      id: '',
      userId: 8,
      serviceType: 'FTTH',
      productId: '249',
      productName: '办公移动网_100M_月',
      packageDetail: {
        'product_id': '249',
        'product_name': '办公移动网_100M_月',
        'product_line': '移动网_办公',
        'product_speed': '100M',
        'product_price': 2000,
        'installation_fee': 500,
        'month_cycle': 1,
        'month_cycle_unit': '月',
      },
      name: 'Applicant Name',
      address: 'Installation address',
      phone: '09123456789',
      photos: [],
      note: null,
      latitude: 16.8661,
      longitude: 96.1951,
      quantity: 3,
    );

    final loaded = await repository.fetchRequests();
    final created = await repository.createRequest(request);
    final updated = await repository.updateRequest(created.request);
    final code = await repository.cancelRequest(created.request.id);
    expect(code, 'MSG-REQ-001');
    expect(created.code, 'MSG-REQ-002');
    expect(updated.code, 'MSG-REQ-003');

    expect(loaded.single.id, '11');
    expect(created.request.id, '12');
    expect(updated.request.id, created.request.id);
    expect(
      requests.map((item) => (item.method, item.path)),
      [
        ('GET', ApiEndpoints.installationApplicationRequests),
        ('POST', ApiEndpoints.createInstallationApplicationRequest),
        ('PUT', ApiEndpoints.installationApplicationRequest('12')),
        ('PATCH', ApiEndpoints.cancelInstallationRequest('12')),
      ],
    );
    expect(requests[1].data, {
      'service_type': 'FTTH',
      'contact_name': 'Applicant Name',
      'package_detail': {
        'product_id': '249',
        'product_name': '办公移动网_100M_月',
        'product_line': '移动网_办公',
        'product_speed': '100M',
        'product_price': 2000,
        'installation_fee': 500,
        'month_cycle': 1,
        'month_cycle_unit': '月',
      },
      'address': 'Installation address',
      'contact_phone': '09123456789',
      'latitude': '16.8661000',
      'longitude': '96.1951000',
      'quantity': 3,
    });
  });

  test('uploads one installation photo as multipart form data', () async {
    final requests = <RequestOptions>[];
    final tempDirectory = await Directory.systemTemp.createTemp(
      'installation-photo-test-',
    );
    addTearDown(() => tempDirectory.delete(recursive: true));
    final image = File('${tempDirectory.path}\\site.jpg');
    await image.writeAsBytes([1, 2, 3]);
    final repository = InstallationApplicationRepository(
      _dio((options) {
        requests.add(options);
        return _jsonResponse(
          '{"data":{"id":12,"contact_name":"Applicant Name",'
          '"image_url":"/storage/installations/site.jpg"}}',
        );
      }),
    );
    final request = InstallationApplicationModel(
      id: '',
      userId: 8,
      serviceType: 'FTTH',
      productId: '249',
      productName: '100M',
      packageDetail: const {
        'product_id': '249',
        'product_name': '100M',
        'product_price': 2000,
        'installation_fee': 500,
        'month_cycle': 1,
      },
      name: 'Applicant Name',
      address: 'Installation address',
      phone: '09123456789',
      photos: [
        {'image_url': image.path},
      ],
      note: null,
    );
    final updateRequest = InstallationApplicationModel(
      id: '12',
      userId: request.userId,
      serviceType: request.serviceType,
      productId: request.productId,
      productName: request.productName,
      packageDetail: request.packageDetail,
      name: request.name,
      address: request.address,
      phone: request.phone,
      photos: request.photos,
      note: request.note,
    );

    final created = await repository.createRequest(request);
    await repository.updateRequest(updateRequest);

    expect(requests, hasLength(2));
    expect(requests[0].method, 'POST');
    expect(requests[1].method, 'POST');
    expect(
      requests[1].path,
      ApiEndpoints.installationApplicationRequest('12'),
    );
    final formData = requests[0].data as FormData;
    final fields = Map<String, String>.fromEntries(formData.fields);
    expect(fields['package_detail'], isNull);
    expect(fields['package_detail[product_id]'], '249');
    expect(fields['package_detail[product_name]'], '100M');
    expect(fields['package_detail[product_price]'], '2000');
    expect(fields['package_detail[installation_fee]'], '500');
    expect(fields['package_detail[month_cycle]'], '1');
    expect(formData.files, hasLength(1));
    expect(formData.files.single.key, 'image');
    expect(formData.files.single.value.filename, 'installation_photo.jpeg');
    expect(formData.files.single.value.contentType.toString(), 'image/jpeg');
    expect(
      Map<String, String>.fromEntries(
        (requests[1].data as FormData).fields,
      )['_method'],
      'PUT',
    );
    expect(
      created.request.photos.single,
      {
        'image_url': ImageUrlHelper.resolve({
          'image_url': '/storage/installations/site.jpg',
        }),
      },
    );
  });

  test('loads FTTH products from Laravel web-app/products/ftth', () async {
    final requests = <RequestOptions>[];
    final repository = InstallationApplicationRepository(
      _dio((options) {
        requests.add(options);
        return _jsonResponse(
          '{"ErrCode":0,"result":[{"productID":"249","productName":"办公移动网_100M_月",'
          '"productNameEn":"Office mobile 100M",'
          '"productNameMy":"ရုံးမိုဘိုင်း 100M","productNameZh":"办公移动网_100M_月",'
          '"productPrice":2000.0,"monthCycle":1,"monthCycleUnit":"月",'
          '"productLine":"移动网_办公","productLineEn":"Office mobile",'
          '"productLineMy":"ရုံးမိုဘိုင်း","productLineZh":"移动网_办公",'
          '"productSpeed":"100M","installationFee":500}]}',
        );
      }),
    );

    final options = await repository.fetchProducts('FTTH');

    expect(options.single.productId, '249');
    expect(options.single.productName, '办公移动网_100M_月');
    expect(options.single.nameLabelFor('my'), 'ရုံးမိုဘိုင်း 100M');
    expect(options.single.productSpeed, '100M');
    expect(options.single.productLine, '移动网_办公');
    expect(options.single.lineLabelFor('my'), 'ရုံးမိုဘိုင်း');
    expect(options.single.productPrice, 2000);
    expect(options.single.installationFee, 500);
    expect(requests.single.path, ApiEndpoints.ftthProducts);
    expect(requests.single.queryParameters, isEmpty);
  });

  test('loads CG products from Laravel web-app/products/cg', () async {
    final requests = <RequestOptions>[];
    final repository = InstallationApplicationRepository(
      _dio((options) {
        requests.add(options);
        return _jsonResponse(
          '{"ErrCode":0,"result":[{"productID":"12","productName":"CG-Router",'
          '"productLine":"CG-Router","productSpeed":"100M",'
          '"productPrice":100,"monthCycle":1,"monthCycleUnit":"月",'
          '"installationFee":0}]}',
        );
      }),
    );

    final options = await repository.fetchProducts('CG');

    expect(options.single.productId, '12');
    expect(options.single.productLine, 'CG-Router');
    expect(requests.single.path, ApiEndpoints.cgRouterProducts);
  });

  test('loads a reverse-geocoded address from Laravel', () async {
    final requests = <RequestOptions>[];
    final repository = InstallationApplicationRepository(
      _dio((options) {
        requests.add(options);
        return _jsonResponse(
          '{"data":{"address":"Pyay Road, Kamayut, Yangon"}}',
        );
      }),
    );

    final address = await repository.reverseGeocode(
      latitude: 16.825,
      longitude: 96.131,
    );

    expect(address, 'Pyay Road, Kamayut, Yangon');
    expect(requests.single.path, ApiEndpoints.installationReverseGeocode);
    expect(requests.single.queryParameters['latitude'], 16.825);
    expect(requests.single.queryParameters['longitude'], 96.131);
  });

  test('loads a forward-geocoded pin from Laravel', () async {
    final requests = <RequestOptions>[];
    final repository = InstallationApplicationRepository(
      _dio((options) {
        requests.add(options);
        return _jsonResponse(
          '{"data":{"latitude":16.825,"longitude":96.131,"address":"Pyay Road, Kamayut, Yangon"}}',
        );
      }),
    );

    final hit = await repository.geocode('Pyay Road Kamayut');

    expect(hit?.latitude, 16.825);
    expect(hit?.longitude, 96.131);
    expect(hit?.address, 'Pyay Road, Kamayut, Yangon');
    expect(requests.single.path, ApiEndpoints.installationGeocode);
    expect(requests.single.queryParameters['q'], 'Pyay Road Kamayut');
  });
}

Dio _dio(ResponseBody Function(RequestOptions options) respond) {
  final dio = Dio(BaseOptions(baseUrl: 'https://api.example.test/api'));
  dio.httpClientAdapter = _ResponseAdapter(respond);
  return dio;
}

ResponseBody _jsonResponse(String body) {
  return ResponseBody.fromString(
    body,
    200,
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
    await requestStream?.drain<void>();
    return respond(options);
  }

  @override
  void close({bool force = false}) {}
}
