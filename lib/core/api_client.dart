import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../models.dart';

/// Konfigurasi koneksi ke REST API KOPEX STORE.
abstract final class ApiConfig {
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8000/api/v1',
  );
  static const Duration timeout = Duration(seconds: 12);
}

/// Menyimpan **hanya** Bearer token sesi login.
class TokenStorage {
  TokenStorage({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  static const String _tokenKey = 'kopex_store_bearer_token';

  final FlutterSecureStorage _storage;

  Future<String?> readToken() => _storage.read(key: _tokenKey);

  Future<void> saveToken(String token) =>
      _storage.write(key: _tokenKey, value: token.trim());

  Future<void> deleteToken() => _storage.delete(key: _tokenKey);

  Future<bool> hasToken() async => (await readToken())?.isNotEmpty ?? false;
}

/// Kategori kegagalan request agar UI bisa memilih pesan dan tindakan yang tepat.
enum ApiExceptionKind {
  unauthorized,
  forbidden,
  notFound,
  validation,
  server,
  timeout,
  offline,
  cancelled,
  unknown,
}

/// Satu bentuk error untuk seluruh lapisan provider.
class ApiException implements Exception {
  const ApiException({
    required this.kind,
    required this.message,
    this.statusCode,
    this.fieldErrors = const <String, String>{},
  });

  final ApiExceptionKind kind;
  final int? statusCode;
  final String message;
  final Map<String, String> fieldErrors;

  bool get isUnauthorized => kind == ApiExceptionKind.unauthorized;
  bool get isValidation => kind == ApiExceptionKind.validation;
  bool get isRetryable =>
      kind == ApiExceptionKind.server ||
      kind == ApiExceptionKind.timeout ||
      kind == ApiExceptionKind.offline;

  factory ApiException.fromDioException(DioException error) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return const ApiException(
          kind: ApiExceptionKind.timeout,
          message: 'Koneksi terlalu lama. Coba lagi.',
        );
      case DioExceptionType.connectionError:
        return const ApiException(
          kind: ApiExceptionKind.offline,
          message: 'Gagal terhubung ke server. Periksa URL API dan jaringan.',
        );
      case DioExceptionType.badCertificate:
        return const ApiException(
          kind: ApiExceptionKind.offline,
          message: 'Koneksi tidak aman. Periksa sertifikat server.',
        );
      case DioExceptionType.cancel:
        return const ApiException(
          kind: ApiExceptionKind.cancelled,
          message: 'Permintaan dibatalkan.',
        );
      case DioExceptionType.badResponse:
        return ApiException.fromStatusCode(
          error.response?.statusCode ?? 0,
          error.response?.data,
        );
      case DioExceptionType.unknown:
        final Object? source = error.error;
        if (source is ApiException) return source;
        return const ApiException(
          kind: ApiExceptionKind.unknown,
          message: 'Terjadi kesalahan. Coba lagi.',
        );
    }
  }

  factory ApiException.fromStatusCode(int statusCode, Object? body) {
    final _ParsedBody parsed = _parseBody(body);
    final ApiExceptionKind kind = switch (statusCode) {
      401 => ApiExceptionKind.unauthorized,
      403 => ApiExceptionKind.forbidden,
      404 => ApiExceptionKind.notFound,
      >= 400 && < 500 => ApiExceptionKind.validation,
      >= 500 => ApiExceptionKind.server,
      _ => ApiExceptionKind.unknown,
    };

    return ApiException(
      kind: kind,
      statusCode: statusCode,
      message: parsed.message ?? _defaultMessage(kind),
      fieldErrors: parsed.fieldErrors,
    );
  }

  static _ParsedBody _parseBody(Object? body) {
    if (body is String && body.trim().isNotEmpty) {
      return _ParsedBody(message: body.trim());
    }
    if (body is! Map) return const _ParsedBody();

    final Object? rawMessage = body['message'];
    final String? message = rawMessage is String && rawMessage.trim().isNotEmpty
        ? rawMessage.trim()
        : null;

    final Map<String, String> fieldErrors = <String, String>{};
    _collectErrors(body['errors'], fieldErrors);

    final Object? data = body['data'];
    if (data is Map) {
      _collectErrors(data['errors'], fieldErrors);
      if (message == null && data['message'] is String) {
        final String nested = (data['message'] as String).trim();
        if (nested.isNotEmpty) {
          return _ParsedBody(message: nested, fieldErrors: fieldErrors);
        }
      }
    }

    return _ParsedBody(message: message, fieldErrors: fieldErrors);
  }

  static void _collectErrors(Object? raw, Map<String, String> target) {
    if (raw is! Map) return;
    raw.forEach((Object? key, Object? value) {
      if (key is String && value != null) {
        target[key] = _stringify(value);
      }
    });
  }

  static String _stringify(dynamic value) {
    if (value is String) return value;
    if (value is List) {
      return value
          .map((dynamic item) => _stringify(item))
          .where((dynamic item) => item.isNotEmpty)
          .join(' ');
    }
    return value.toString();
  }

  static String _defaultMessage(ApiExceptionKind kind) => switch (kind) {
        ApiExceptionKind.unauthorized => 'Sesi berakhir. Silakan masuk kembali.',
        ApiExceptionKind.forbidden => 'Akses ditolak.',
        ApiExceptionKind.notFound => 'Data tidak ditemukan.',
        ApiExceptionKind.validation => 'Periksa kembali data yang Anda masukkan.',
        ApiExceptionKind.server => 'Server sedang gangguan. Coba lagi nanti.',
        ApiExceptionKind.timeout => 'Koneksi terlalu lama. Coba lagi.',
        ApiExceptionKind.offline => 'Gagal terhubung ke server. Periksa URL API dan jaringan.',
        ApiExceptionKind.cancelled => 'Permintaan dibatalkan.',
        ApiExceptionKind.unknown => 'Terjadi kesalahan. Coba lagi.',
      };

  @override
  String toString() =>
      'ApiException(kind: $kind, status: $statusCode, message: $message)';
}

class _ParsedBody {
  const _ParsedBody({this.message, this.fieldErrors = const <String, String>{}});

  final String? message;
  final Map<String, String> fieldErrors;
}

class AuthResult {
  const AuthResult({required this.token, required this.user});

  final String token;
  final User user;
}

/// Satu pintu keluar seluruh request REST API (/api/v1).
/// Widget tidak pernah menyentuh kelas ini secara langsung:
/// `widget -> provider -> ApiClient`.
class ApiClient {
  ApiClient({Dio? dio, TokenStorage? tokenStorage})
      : _dio = dio ?? Dio(_baseOptions()),
        tokenStorage = tokenStorage ?? TokenStorage() {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: _attachToken,
        onError: _handleUnauthorized,
      ),
    );
  }

  final Dio _dio;
  final TokenStorage tokenStorage;

  /// Berubah menjadi `true` ketika server membalas 401. Tidak ada retry loop.
  final ValueNotifier<bool> sessionExpired = ValueNotifier<bool>(false);

  static BaseOptions _baseOptions() => BaseOptions(
        baseUrl: ApiConfig.baseUrl,
        connectTimeout: ApiConfig.timeout,
        sendTimeout: ApiConfig.timeout,
        receiveTimeout: ApiConfig.timeout,
        headers: const <String, dynamic>{
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
      );

  Future<void> _attachToken(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    try {
      final String? token = await tokenStorage.readToken();
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }
    } catch (_) {
      // Gagal baca storage tidak boleh menggagalkan request publik.
    }
    handler.next(options);
  }

  Future<void> _handleUnauthorized(
    DioException error,
    ErrorInterceptorHandler handler,
  ) async {
    if (error.response?.statusCode == 401) {
      try {
        await tokenStorage.deleteToken();
      } catch (_) {
        // Tetap tandai sesi berakhir walau penghapusan token gagal.
      }
      if (!sessionExpired.value) sessionExpired.value = true;
    }
    handler.next(error);
  }

  Future<dynamic> get(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) =>
      _send(() => _dio.get<dynamic>(path, queryParameters: queryParameters));

  Future<dynamic> post(String path,
          {Object? data, Map<String, dynamic>? headers}) =>
      _send(() => _dio.post<dynamic>(path, data: data, options: Options(headers: headers)));

  Future<dynamic> patch(String path, {Object? data}) =>
      _send(() => _dio.patch<dynamic>(path, data: data));

  Future<dynamic> delete(String path) =>
      _send(() => _dio.delete<dynamic>(path));

  Future<dynamic> _send(Future<Response<dynamic>> Function() run) async {
    try {
      final Response<dynamic> response = await run();
      return _unwrapEnvelope(response.data);
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  static dynamic _unwrapEnvelope(dynamic body) {
    if (body is Map && body.containsKey('success') && body.containsKey('data')) {
      return body['data'];
    }
    return body;
  }

  void acknowledgeSessionExpired() => sessionExpired.value = false;

  void dispose() => sessionExpired.dispose();

  // ---- /auth/* -----------------------------------------------------------

  Future<AuthResult> register({
    required String name,
    required String email,
    required String phone,
    required String password,
  }) async {
    final dynamic data = await post(
      '/auth/register',
      data: <String, dynamic>{
        'name': name,
        'email': email,
        'phone': phone,
        'password': password,
      },
    );
    return _parseAuth(data);
  }

  Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    final dynamic data = await post(
      '/auth/login',
      data: <String, dynamic>{'email': email, 'password': password},
    );
    return _parseAuth(data);
  }

  Future<void> logout() async {
    try {
      await post('/auth/logout');
    } on ApiException {
      // Logout lokal tetap dijalankan walau server gagal merespons.
    }
  }

  Future<User> me() async => User.fromJson(_unwrapUser(await get('/auth/me')));

  Future<User> updatePhone(String phone) async =>
      User.fromJson(_unwrapUser(await patch('/auth/me', data: <String, dynamic>{'phone': phone})));

  static AuthResult _parseAuth(dynamic data) {
    final Map<String, dynamic> json = JsonParsers.map(data);
    final dynamic token = JsonParsers.firstOf(json, <String>[
      'token',
      'access_token',
      'accessToken',
      'bearer_token',
    ]);
    return AuthResult(
      token: JsonParsers.str(token),
      user: User.fromJson(_unwrapUser(json)),
    );
  }

  static Map<String, dynamic> _unwrapUser(dynamic data) {
    final Map<String, dynamic> json = JsonParsers.map(data);
    final dynamic nested = JsonParsers.firstOf(json, <String>[
      'user',
      'profile',
      'data',
    ]);
    if (nested is Map) {
      final Map<String, dynamic> user = JsonParsers.map(nested);
      if (user.containsKey('email') || user.containsKey('name')) return user;
    }
    return json;
  }

  // ---- /products/* -------------------------------------------------------

  Future<dynamic> fetchProducts({
    String? category,
    String? q,
    String? size,
    int? maxPrice,
    String? sort,
    int? page,
    int? limit,
  }) =>
      get(
        '/products',
        queryParameters: <String, dynamic>{
          if (category != null && category.isNotEmpty && category != 'Semua')
            'category': category,
          if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
          if (size != null && size.isNotEmpty) 'size': size,
          'max_price': ?maxPrice,
          if (sort != null && sort.isNotEmpty && sort != 'newest') 'sort': sort,
          'page': ?page,
          'limit': ?limit,
        },
      );

  Future<dynamic> fetchProduct(String id) => get('/products/$id');

  static List<Product> parseProducts(dynamic data) {
    final dynamic source = data is Map
        ? (JsonParsers.firstOf(
                JsonParsers.map(data),
                <String>['products', 'items', 'data'],
              ) ??
            data)
        : data;
    return JsonParsers.list(source)
        .map((dynamic item) => Product.fromJson(JsonParsers.map(item)))
        .toList();
  }

  static bool parseProductsHasMore(dynamic data) {
    if (data is! Map) return false;
    final Map<String, dynamic> meta = JsonParsers.map(
      JsonParsers.firstOf(JsonParsers.map(data), <String>['meta']),
    );
    return JsonParsers.boolean(meta['has_more']);
  }

  // ---- /favorites/* ------------------------------------------------------

  Future<dynamic> fetchFavorites() => get('/favorites');

  Future<bool> toggleFavorite(String productId) async {
    final dynamic data = await post(
      '/favorites/toggle',
      data: <String, dynamic>{'product_id': productId},
    );
    final Map<String, dynamic> json = JsonParsers.map(data);
    return JsonParsers.boolean(
      JsonParsers.firstOf(json, <String>['is_favorite', 'favorite']),
    );
  }

  // ---- /cart/* -----------------------------------------------------------

  Future<dynamic> fetchCart() => get('/cart');

  Future<dynamic> addCartItem({
    required String productVariantId,
    required int qty,
  }) =>
      post(
        '/cart/items',
        data: <String, dynamic>{
          'product_variant_id': productVariantId,
          'qty': qty,
        },
      );

  Future<dynamic> updateCartItem({
    required String itemId,
    required int qty,
  }) =>
      patch('/cart/items/$itemId', data: <String, dynamic>{'qty': qty});

  Future<dynamic> deleteCartItem(String itemId) =>
      delete('/cart/items/$itemId');

  // ---- /orders/* ---------------------------------------------------------

  Future<dynamic> createOrder({
    required String recipientName,
    required String recipientPhone,
    required String address,
    required String paymentMethod,
    String? idempotencyKey,
  }) =>
      post(
        '/orders',
        data: <String, dynamic>{
          'recipient_name': recipientName,
          'recipient_phone': recipientPhone,
          'address': address,
          'payment_method': paymentMethod,
        },
        headers: <String, dynamic>{
          'Idempotency-Key': ?idempotencyKey,
        },
      );

  Future<dynamic> fetchOrders() => get('/orders');

  Future<dynamic> fetchOrder(String id) => get('/orders/$id');

  // ---- /admin/products/* -------------------------------------------------

  Future<dynamic> adminFetchProducts() => get('/admin/products');

  Future<dynamic> adminCreateProduct(Map<String, dynamic> body) =>
      post('/admin/products', data: body);

  Future<dynamic> adminUpdateProduct(String id, Map<String, dynamic> body) =>
      patch('/admin/products/$id', data: body);

  Future<dynamic> adminDeleteProduct(String id) => delete('/admin/products/$id');

  Future<String> adminUploadImage(String filePath) async {
    final FormData form = FormData.fromMap(<String, dynamic>{
      'image': await MultipartFile.fromFile(filePath),
    });
    final dynamic data = await post('/admin/uploads', data: form);
    final Map<String, dynamic> json = JsonParsers.map(data);
    return JsonParsers.str(json['url']);
  }
}
