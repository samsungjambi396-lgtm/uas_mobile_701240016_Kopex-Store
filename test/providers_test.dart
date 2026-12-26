import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kopex_store/core/api_client.dart';
import 'package:kopex_store/models.dart';
import 'package:kopex_store/providers/auth_provider.dart';
import 'package:kopex_store/providers/store_provider.dart';

import 'helpers/fake_api.dart';

const Map<String, dynamic> productJson = <String, dynamic>{
  'id': '1',
  'name': 'Kaos Timeless',
  'category': 'Kaos',
  'price': 249000,
  'images': <dynamic>['https://img/1.jpg'],
  'variants': <dynamic>[
    <String, dynamic>{'id': 'v1', 'color': 'Hitam', 'size': 'M', 'stock': 5},
  ],
};

void main() {
  group('AuthProvider', () {
    test('login menyimpan token dan menandai authenticated', () async {
      final InMemoryTokenStorage storage = InMemoryTokenStorage();
      final ApiClient api = makeApiClient(
        (RequestOptions options) => jsonResponse(200, {
          'success': true,
          'data': <String, dynamic>{
            'token': 'jwt-abc',
            'user': <String, dynamic>{'id': 7, 'name': 'Budi', 'email': 'b@kopex.id'},
          },
        }),
        tokenStorage: storage,
      );
      addTearDown(api.dispose);
      final AuthProvider auth = AuthProvider(api);
      addTearDown(auth.dispose);

      final bool ok = await auth.login(email: 'b@kopex.id', password: 'rahasia123');

      expect(ok, isTrue);
      expect(auth.isAuthenticated, isTrue);
      expect(auth.user?.name, 'Budi');
      expect(storage.token, 'jwt-abc');
    });

    test('422 dipetakan ke fieldErrors', () async {
      final ApiClient api = makeApiClient(
        (_) => jsonResponse(422, {
          'success': false,
          'message': 'Validasi gagal',
          'data': {
            'errors': {'email': ['Email tidak terdaftar']},
          },
        }),
        tokenStorage: InMemoryTokenStorage(),
      );
      addTearDown(api.dispose);
      final AuthProvider auth = AuthProvider(api);
      addTearDown(auth.dispose);

      final bool ok = await auth.login(email: 'x@kopex.id', password: 'salah');

      expect(ok, isFalse);
      expect(auth.fieldErrors['email'], 'Email tidak terdaftar');
    });

    test('restoreSession tanpa token langsung unauthenticated', () async {
      final ApiClient api = makeApiClient(
        (_) => jsonResponse(200, {'success': true, 'data': <String, dynamic>{}}),
        tokenStorage: InMemoryTokenStorage(),
      );
      addTearDown(api.dispose);
      final AuthProvider auth = AuthProvider(api);
      addTearDown(auth.dispose);

      await auth.restoreSession();
      expect(auth.status, AuthStatus.unauthenticated);
    });
  });

  group('StoreProvider', () {
    test('loadProducts mengisi state success', () async {
      final ApiClient api = makeApiClient(
        (_) => jsonResponse(200, {
          'success': true,
          'data': <dynamic>[productJson],
        }),
        tokenStorage: InMemoryTokenStorage(),
      );
      addTearDown(api.dispose);
      final StoreProvider store = StoreProvider(api);
      addTearDown(store.dispose);

      await store.loadProducts();
      expect(store.productStatus, LoadStatus.success);
      expect(store.products.single.name, 'Kaos Timeless');
    });

    test('filter diubah memicu query API terbaru', () async {
      FakeHttpAdapter? adapter;
      final ApiClient api = makeApiClient(
        (_) => jsonResponse(200, {'success': true, 'data': <dynamic>[productJson]}),
        tokenStorage: InMemoryTokenStorage(),
        onAdapter: (FakeHttpAdapter a) => adapter = a,
      );
      addTearDown(api.dispose);
      final StoreProvider store = StoreProvider(api);
      addTearDown(store.dispose);

      await store.setCategory('Kaos');
      await store.setFilters(size: 'M', maxPrice: 300000, sort: 'price_asc');

      expect(store.hasActiveFilter, isTrue);
      expect(adapter!.requests.last.queryParameters['category'], 'Kaos');
      expect(adapter!.requests.last.queryParameters['size'], 'M');
      expect(adapter!.requests.last.queryParameters['max_price'], 300000);
    });

    test('server mati menampilkan state error + pesan', () async {
      final ApiClient api = makeApiClient(
        (_) => throw const FormatException('offline'),
        tokenStorage: InMemoryTokenStorage(),
      );
      addTearDown(api.dispose);
      final StoreProvider store = StoreProvider(api);
      addTearDown(store.dispose);

      await store.loadProducts();
      expect(store.productStatus, LoadStatus.error);
      expect(store.productMessage, contains('Coba lagi'));
    });

    test('toggleFavorite menyinkronkan id favorit', () async {
      final ApiClient api = makeApiClient(
        (RequestOptions options) {
          if (options.method == 'GET') {
            return jsonResponse(200, {'success': true, 'data': <dynamic>[productJson]});
          }
          return jsonResponse(200, {'success': true, 'data': {'is_favorite': true}});
        },
        tokenStorage: InMemoryTokenStorage(),
      );
      addTearDown(api.dispose);
      final StoreProvider store = StoreProvider(api);
      addTearDown(store.dispose);

      await store.loadFavorites();
      expect(store.favoriteStatus, LoadStatus.success);
      expect(store.isFavorite('1'), isTrue);
      expect(await store.toggleFavorite('2'), isTrue);
      expect(store.isFavorite('2'), isTrue);
    });

    test('cart memakai ringkasan subtotal/ongkir/total dari server', () async {
      final ApiClient api = makeApiClient(
        (RequestOptions options) => jsonResponse(200, {
          'success': true,
          'data': <String, dynamic>{
            'items': <dynamic>[
              <String, dynamic>{
                'id': 'ci1',
                'product_name': 'Kaos Timeless',
                'qty': 2,
                'unit_price': 249000,
                'subtotal': 498000,
              },
            ],
            'subtotal': 498000,
            'shipping_cost': 0,
            'total': 498000,
          },
        }),
        tokenStorage: InMemoryTokenStorage(),
      );
      addTearDown(api.dispose);
      final StoreProvider store = StoreProvider(api);
      addTearDown(store.dispose);

      await store.loadCart();
      expect(store.cartStatus, LoadStatus.success);
      expect(store.itemCount, 2);
      expect(store.subtotal, 498000);
      expect(store.shippingCost, 0);
      expect(store.total, 498000);
    });

    test('createOrder memetakan fieldErrors 422 dan sukses mengembalikan Order',
        () async {
      int call = 0;
      final ApiClient api = makeApiClient(
        (RequestOptions options) {
          call++;
          if (call == 1) {
            return jsonResponse(422, {
              'message': 'Stok berubah',
              'data': {
                'errors': {'cart': ['Stok tidak mencukupi']},
              },
            });
          }
          return jsonResponse(200, {
            'success': true,
            'data': <String, dynamic>{
              'id': 'o1',
              'order_code': 'KPX-001',
              'status': 'diproses',
              'total': 264000,
              'shipping_cost': 15000,
              'items': <dynamic>[],
            },
          });
        },
        tokenStorage: InMemoryTokenStorage(),
      );
      addTearDown(api.dispose);
      final StoreProvider store = StoreProvider(api);
      addTearDown(store.dispose);

      Future<Order?> submit() => store.createOrder(
            recipientName: 'Budi',
            recipientPhone: '081234567890',
            address: 'Jl. Melati No. 12, Bandung',
            paymentMethod: 'COD',
          );

      expect(await submit(), isNull);
      expect(store.orderFieldErrors['cart'], 'Stok tidak mencukupi');
      final Order? order = await submit();
      expect(order?.orderCode, 'KPX-001');
      expect(store.lastCreatedOrder?.orderCode, 'KPX-001');
    });

    test('clearUserData mengosongkan state user saat logout', () async {
      final ApiClient api = makeApiClient(
        (RequestOptions options) => jsonResponse(200, {
          'success': true,
          'data': options.path == '/products'
              ? <dynamic>[productJson]
              : <dynamic>[],
        }),
        tokenStorage: InMemoryTokenStorage(),
      );
      addTearDown(api.dispose);
      final StoreProvider store = StoreProvider(api);
      addTearDown(store.dispose);

      await store.loadProducts();
      await store.loadFavorites();
      await store.loadCart();
      await store.loadOrders();
      store.clearUserData();

      expect(store.favoriteStatus, LoadStatus.initial);
      expect(store.cartStatus, LoadStatus.initial);
      expect(store.orderStatus, LoadStatus.initial);
      expect(store.products.single.name, 'Kaos Timeless');
    });
  });
}
