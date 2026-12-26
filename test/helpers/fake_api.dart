import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:kopex_store/core/api_client.dart';

/// Adapter HTTP statis untuk menguji ApiClient/Provider tanpa jaringan nyata.
typedef FakeResponder = ResponseBody Function(RequestOptions options);

class FakeHttpAdapter implements HttpClientAdapter {
  FakeHttpAdapter(this.responder);

  final FakeResponder responder;
  final List<RequestOptions> requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return responder(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody jsonResponse(int status, Object? body) => ResponseBody.fromBytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: <String, List<String>>{
        'content-type': <String>['application/json'],
      },
    );

/// TokenStorage in-memory agar test tidak memerlukan plugin secure storage.
class InMemoryTokenStorage extends TokenStorage {
  InMemoryTokenStorage() : super(storage: const FlutterSecureStorage());

  String? token;

  @override
  Future<String?> readToken() async => token;

  @override
  Future<void> saveToken(String value) async => token = value.trim();

  @override
  Future<void> deleteToken() async => token = null;

  @override
  Future<bool> hasToken() async => token?.isNotEmpty ?? false;
}

ApiClient makeApiClient(
  FakeResponder responder, {
  TokenStorage? tokenStorage,
  void Function(FakeHttpAdapter adapter)? onAdapter,
}) {
  final Dio dio = Dio(
    BaseOptions(
      baseUrl: 'http://localhost/api/v1',
      headers: const <String, dynamic>{
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
    ),
  );
  final FakeHttpAdapter adapter = FakeHttpAdapter(responder);
  dio.httpClientAdapter = adapter;
  onAdapter?.call(adapter);
  return ApiClient(dio: dio, tokenStorage: tokenStorage);
}
