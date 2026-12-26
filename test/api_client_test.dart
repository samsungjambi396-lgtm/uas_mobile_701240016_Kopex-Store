import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kopex_store/core/api_client.dart';

import 'helpers/fake_api.dart';

void main() {
  group('ApiException', () {
    test('401 dipetakan sebagai unauthorized dengan pesan bawaan', () {
      final ApiException error = ApiException.fromStatusCode(401, null);

      expect(error.kind, ApiExceptionKind.unauthorized);
      expect(error.isUnauthorized, isTrue);
      expect(error.statusCode, 401);
      expect(error.message, 'Sesi berakhir. Silakan masuk kembali.');
      expect(error.isRetryable, isFalse);
    });

    test('422 mengambil message dan error per field dari amplop API', () {
      final ApiException error = ApiException.fromStatusCode(422, {
        'success': false,
        'message': 'Validasi gagal',
        'data': {
          'errors': {
            'email': ['Email tidak valid', 'Format salah'],
            'password': 'Minimal 6 karakter',
          },
        },
      });

      expect(error.kind, ApiExceptionKind.validation);
      expect(error.isValidation, isTrue);
      expect(error.message, 'Validasi gagal');
      expect(error.fieldErrors['email'], 'Email tidak valid Format salah');
      expect(error.fieldErrors['password'], 'Minimal 6 karakter');
    });

    test('403/404/5xx dan error jaringan dipetakan dengan tepat', () {
      expect(ApiException.fromStatusCode(403, null).kind,
          ApiExceptionKind.forbidden);
      expect(ApiException.fromStatusCode(404, null).kind,
          ApiExceptionKind.notFound);

      final ApiException server = ApiException.fromStatusCode(500, null);
      final ApiException timeout = ApiException.fromDioException(
        DioException(
          requestOptions: RequestOptions(path: '/products'),
          type: DioExceptionType.receiveTimeout,
        ),
      );
      final ApiException offline = ApiException.fromDioException(
        DioException(
          requestOptions: RequestOptions(path: '/products'),
          type: DioExceptionType.connectionError,
        ),
      );

      expect(server.kind, ApiExceptionKind.server);
      expect(server.isRetryable, isTrue);
      expect(timeout.kind, ApiExceptionKind.timeout);
      expect(timeout.isRetryable, isTrue);
      expect(offline.kind, ApiExceptionKind.offline);
      expect(offline.message, contains('Gagal terhubung ke server'));
    });
  });

  group('ApiClient', () {
    test('401 menandai sessionExpired tanpa retry loop', () async {
      final ApiClient api = makeApiClient(
        (_) => jsonResponse(401, {
          'success': false,
          'message': 'Token kedaluwarsa',
        }),
      );
      addTearDown(api.dispose);

      try {
        await api.get('/products');
        fail('Request seharusnya melempar ApiException');
      } on ApiException catch (error) {
        expect(error.kind, ApiExceptionKind.unauthorized);
        expect(error.message, 'Token kedaluwarsa');
      }
      expect(api.sessionExpired.value, isTrue);
    });

    test('membuka amplop standar dan mengirim header Accept/Content-Type',
        () async {
      FakeHttpAdapter? adapter;
      final ApiClient api = makeApiClient(
        (_) => jsonResponse(200, {
          'success': true,
          'message': 'OK',
          'data': <String, dynamic>{'status': 'up'},
        }),
        onAdapter: (FakeHttpAdapter a) => adapter = a,
      );
      addTearDown(api.dispose);

      final dynamic data = await api.get('/health');
      expect(data, <String, dynamic>{'status': 'up'});
      expect(adapter!.requests.single.headers['Accept'], 'application/json');
      expect(
        adapter!.requests.single.headers['Content-Type'],
        'application/json',
      );
    });

    test('query filter dan Idempotency-Key diteruskan ke request', () async {
      FakeHttpAdapter? adapter;
      final ApiClient api = makeApiClient(
        (_) => jsonResponse(200, {'success': true, 'data': <dynamic>[]}),
        onAdapter: (FakeHttpAdapter a) => adapter = a,
      );
      addTearDown(api.dispose);

      await api.fetchProducts(
        category: 'Semua',
        q: ' kaos ',
        size: 'L',
        maxPrice: 350000,
        sort: 'price_asc',
      );
      final RequestOptions products = adapter!.requests.last;
      expect(products.queryParameters, <String, dynamic>{
        'q': 'kaos',
        'size': 'L',
        'max_price': 350000,
        'sort': 'price_asc',
      });

      await api.createOrder(
        recipientName: 'Budi',
        recipientPhone: '081234567890',
        address: 'Jl. Melati No. 12, Bandung',
        paymentMethod: 'COD',
        idempotencyKey: 'key-123',
      );
      expect(adapter!.requests.last.headers['Idempotency-Key'], 'key-123');
      expect(adapter!.requests.last.path, '/orders');
    });

    test('parseProducts membaca daftar dari beberapa bentuk data', () {
      const Map<String, dynamic> item = <String, dynamic>{
        'id': 1,
        'name': 'Kaos',
        'price': 100000,
      };
      expect(ApiClient.parseProducts(<dynamic>[item]).single.name, 'Kaos');
      expect(
        ApiClient.parseProducts(<String, dynamic>{'products': <dynamic>[item]})
            .single
            .id,
        '1',
      );
    });
  });
}
