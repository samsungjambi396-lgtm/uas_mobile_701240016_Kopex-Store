import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import '../core/helpers.dart';
import '../models.dart';

enum LoadStatus { initial, loading, success, empty, error }

/// Satu provider untuk katalog, favorit, keranjang, dan pesanan.
/// State diberi prefix domain agar tidak saling menimpa.
class StoreProvider extends ChangeNotifier {
  StoreProvider(this._api);

  final ApiClient _api;
  ApiClient get api => _api;

  // ---- Produk ------------------------------------------------------------

  LoadStatus productStatus = LoadStatus.initial;
  List<Product> products = <Product>[];
  String? productMessage;

  Product? detail;
  LoadStatus detailStatus = LoadStatus.initial;
  String? detailMessage;

  String category = 'Semua';
  String query = '';
  String? size;
  int? maxPrice;
  String sort = 'newest';

  bool get hasActiveFilter =>
      category != 'Semua' ||
      query.isNotEmpty ||
      size != null ||
      maxPrice != null ||
      sort != 'newest';

  int _productGeneration = 0;
  int _detailGeneration = 0;
  int _productPage = 1;
  bool productHasMore = false;
  bool isLoadingMoreProducts = false;
  static const int _productLimit = 20;

  Future<void> loadProducts() async {
    final int generation = ++_productGeneration;
    _productPage = 1;
    productHasMore = false;
    isLoadingMoreProducts = false;
    productStatus = LoadStatus.loading;
    productMessage = null;
    notifyListeners();

    try {
      final dynamic raw = await _api.fetchProducts(
        category: category,
        q: query,
        size: size,
        maxPrice: maxPrice,
        sort: sort,
        page: _productPage,
        limit: _productLimit,
      );
      final List<Product> items = ApiClient.parseProducts(raw);
      if (generation != _productGeneration) return;
      products = items;
      productHasMore = ApiClient.parseProductsHasMore(raw);
      productStatus = items.isEmpty ? LoadStatus.empty : LoadStatus.success;
    } on ApiException catch (error) {
      if (generation != _productGeneration) return;
      productMessage = error.message;
      productStatus = LoadStatus.error;
    } catch (_) {
      if (generation != _productGeneration) return;
      productMessage = 'Gagal memuat produk. Coba lagi.';
      productStatus = LoadStatus.error;
    }
    notifyListeners();
  }

  Future<void> loadMoreProducts() async {
    if (isLoadingMoreProducts || !productHasMore || productStatus != LoadStatus.success) {
      return;
    }
    final int generation = _productGeneration;
    isLoadingMoreProducts = true;
    notifyListeners();
    try {
      final dynamic raw = await _api.fetchProducts(
        category: category,
        q: query,
        size: size,
        maxPrice: maxPrice,
        sort: sort,
        page: _productPage + 1,
        limit: _productLimit,
      );
      final List<Product> items = ApiClient.parseProducts(raw);
      if (generation != _productGeneration) return;
      _productPage += 1;
      products = <Product>[...products, ...items];
      productHasMore = ApiClient.parseProductsHasMore(raw);
    } on ApiException catch (error) {
      if (generation != _productGeneration) return;
      productMessage = error.message;
    } catch (_) {
      if (generation != _productGeneration) return;
      productMessage = 'Gagal memuat produk berikutnya.';
    } finally {
      if (generation == _productGeneration) {
        isLoadingMoreProducts = false;
        notifyListeners();
      }
    }
  }

  Future<void> refreshProducts() => loadProducts();

  Future<void> loadDetail(String id) async {
    final int generation = ++_detailGeneration;
    detailStatus = LoadStatus.loading;
    detailMessage = null;
    notifyListeners();

    try {
      final dynamic raw = await _api.fetchProduct(id);
      if (generation != _detailGeneration) return;
      detail = Product.fromJson(JsonParsers.map(raw));
      detailStatus = LoadStatus.success;
    } on ApiException catch (error) {
      if (generation != _detailGeneration) return;
      detailMessage = error.message;
      detailStatus = LoadStatus.error;
    } catch (_) {
      if (generation != _detailGeneration) return;
      detailMessage = 'Gagal memuat detail produk. Coba lagi.';
      detailStatus = LoadStatus.error;
    }
    notifyListeners();
  }

  Future<void> setCategory(String value) async {
    if (category == value) return;
    category = value;
    await loadProducts();
  }

  Future<void> setQuery(String value) async {
    final String trimmed = value.trim();
    if (query == trimmed) return;
    query = trimmed;
    await loadProducts();
  }

  Future<void> setFilters({
    String? category,
    String? size,
    int? maxPrice,
    String? sort,
  }) async {
    this.category = category ?? this.category;
    this.size = size;
    this.maxPrice = maxPrice;
    this.sort = sort ?? this.sort;
    await loadProducts();
  }

  Future<void> clearFilters() async {
    category = 'Semua';
    query = '';
    size = null;
    maxPrice = null;
    sort = 'newest';
    await loadProducts();
  }

  // ---- Favorit -----------------------------------------------------------

  LoadStatus favoriteStatus = LoadStatus.initial;
  List<Product> favoriteItems = <Product>[];
  final Set<String> _favoriteIds = <String>{};
  String? favoriteMessage;
  bool isTogglingFavorite = false;

  int _favoriteGeneration = 0;

  bool isFavorite(String productId) => _favoriteIds.contains(productId);

  void clearFavorites() {
    _favoriteGeneration++;
    favoriteItems = <Product>[];
    _favoriteIds.clear();
    favoriteStatus = LoadStatus.initial;
    favoriteMessage = null;
    isTogglingFavorite = false;
    notifyListeners();
  }

  Future<void> loadFavorites() async {
    final int generation = ++_favoriteGeneration;
    favoriteStatus = LoadStatus.loading;
    favoriteMessage = null;
    notifyListeners();

    try {
      final List<Product> items =
          ApiClient.parseProducts(await _api.fetchFavorites());
      if (generation != _favoriteGeneration) return;
      favoriteItems = items;
      _favoriteIds
        ..clear()
        ..addAll(items.map((Product item) => item.id));
      favoriteStatus =
          items.isEmpty ? LoadStatus.empty : LoadStatus.success;
    } on ApiException catch (error) {
      if (generation != _favoriteGeneration) return;
      favoriteMessage = error.message;
      favoriteStatus = LoadStatus.error;
    } catch (_) {
      if (generation != _favoriteGeneration) return;
      favoriteMessage = 'Gagal memuat favorit. Coba lagi.';
      favoriteStatus = LoadStatus.error;
    }
    notifyListeners();
  }

  Future<bool> toggleFavorite(String productId) async {
    isTogglingFavorite = true;
    notifyListeners();
    try {
      final bool favorite = await _api.toggleFavorite(productId);
      if (favorite) {
        _favoriteIds.add(productId);
      } else {
        _favoriteIds.remove(productId);
        favoriteItems = favoriteItems
            .where((Product item) => item.id != productId)
            .toList();
      }
      if (favoriteStatus == LoadStatus.success && favoriteItems.isEmpty) {
        favoriteStatus = LoadStatus.empty;
      }
      return true;
    } on ApiException catch (error) {
      favoriteMessage = error.message;
      return false;
    } catch (_) {
      favoriteMessage = 'Gagal menyimpan favorit. Coba lagi.';
      return false;
    } finally {
      isTogglingFavorite = false;
      notifyListeners();
    }
  }

  // ---- Keranjang ---------------------------------------------------------

  LoadStatus cartStatus = LoadStatus.initial;
  List<CartItem> cartItems = <CartItem>[];
  int subtotal = 0;
  int shippingCost = 0;
  int total = 0;
  bool isAddingToCart = false;
  bool isMutatingCart = false;
  String? cartMessage;

  int get itemCount => cartItems.fold<int>(
        0,
        (int sum, CartItem item) => sum + item.qty,
      );

  int _cartGeneration = 0;

  void _applyCartSummary(dynamic raw) {
    final Map<String, dynamic> data = JsonParsers.map(raw);
    cartItems = JsonParsers.list(data['items'])
        .map((dynamic item) => CartItem.fromJson(JsonParsers.map(item)))
        .toList();
    subtotal = JsonParsers.integer(data['subtotal']);
    shippingCost = JsonParsers.integer(data['shipping_cost']);
    total = JsonParsers.integer(data['total']);
    cartStatus = cartItems.isEmpty ? LoadStatus.empty : LoadStatus.success;
  }

  void clearCart() {
    _cartGeneration++;
    cartItems = <CartItem>[];
    subtotal = 0;
    shippingCost = 0;
    total = 0;
    cartStatus = LoadStatus.initial;
    cartMessage = null;
    isAddingToCart = false;
    isMutatingCart = false;
    notifyListeners();
  }

  Future<void> loadCart() async {
    final int generation = ++_cartGeneration;
    cartStatus = LoadStatus.loading;
    cartMessage = null;
    notifyListeners();

    try {
      final dynamic data = await _api.fetchCart();
      if (generation != _cartGeneration) return;
      _applyCartSummary(data);
    } on ApiException catch (error) {
      if (generation != _cartGeneration) return;
      cartMessage = error.message;
      cartStatus = LoadStatus.error;
    } catch (_) {
      if (generation != _cartGeneration) return;
      cartMessage = 'Gagal memuat tas. Coba lagi.';
      cartStatus = LoadStatus.error;
    }
    notifyListeners();
  }

  Future<bool> addToCart({
    required String productVariantId,
    required int qty,
  }) =>
      _mutateCart(
        () => _api.addCartItem(productVariantId: productVariantId, qty: qty),
        fallbackMessage: 'Gagal menyimpan ke tas. Coba lagi.',
        adding: true,
      );

  Future<bool> updateQty({required String itemId, required int qty}) =>
      _mutateCart(
        () => _api.updateCartItem(itemId: itemId, qty: qty),
        fallbackMessage: 'Gagal mengubah jumlah. Coba lagi.',
      );

  Future<bool> removeFromCart(String itemId) =>
      _mutateCart(
        () => _api.deleteCartItem(itemId),
        fallbackMessage: 'Gagal menghapus item. Coba lagi.',
      );

  Future<bool> _mutateCart(
    Future<dynamic> Function() run, {
    required String fallbackMessage,
    bool adding = false,
  }) async {
    final int generation = _cartGeneration;
    if (adding) {
      isAddingToCart = true;
    } else {
      isMutatingCart = true;
    }
    cartMessage = null;
    notifyListeners();

    try {
      final dynamic data = await run();
      if (generation == _cartGeneration) _applyCartSummary(data);
      return true;
    } on ApiException catch (error) {
      if (generation == _cartGeneration) cartMessage = error.message;
      return false;
    } catch (_) {
      if (generation == _cartGeneration) cartMessage = fallbackMessage;
      return false;
    } finally {
      isAddingToCart = false;
      isMutatingCart = false;
      notifyListeners();
    }
  }

  // ---- Pesanan -----------------------------------------------------------

  LoadStatus orderStatus = LoadStatus.initial;
  List<Order> orders = <Order>[];
  Order? orderDetail;
  LoadStatus orderDetailStatus = LoadStatus.initial;
  String? orderDetailMessage;
  Order? lastCreatedOrder;
  bool isSubmittingOrder = false;
  String? orderMessage;
  Map<String, String> orderFieldErrors = <String, String>{};

  int _orderListGeneration = 0;
  int _orderDetailGeneration = 0;

  void clearOrders() {
    _orderListGeneration++;
    _orderDetailGeneration++;
    orderStatus = LoadStatus.initial;
    orders = <Order>[];
    orderDetail = null;
    orderDetailStatus = LoadStatus.initial;
    orderDetailMessage = null;
    lastCreatedOrder = null;
    isSubmittingOrder = false;
    orderMessage = null;
    orderFieldErrors = <String, String>{};
    notifyListeners();
  }

  Future<void> loadOrders() async {
    final int generation = ++_orderListGeneration;
    orderStatus = LoadStatus.loading;
    orderMessage = null;
    notifyListeners();

    try {
      final dynamic raw = await _api.fetchOrders();
      if (generation != _orderListGeneration) return;
      orders = JsonParsers.list(raw)
          .map((dynamic item) => Order.fromJson(JsonParsers.map(item)))
          .toList();
      orderStatus = orders.isEmpty ? LoadStatus.empty : LoadStatus.success;
    } on ApiException catch (error) {
      if (generation != _orderListGeneration) return;
      orderMessage = error.message;
      orderStatus = LoadStatus.error;
    } catch (_) {
      if (generation != _orderListGeneration) return;
      orderMessage = 'Gagal memuat riwayat pesanan. Coba lagi.';
      orderStatus = LoadStatus.error;
    }
    notifyListeners();
  }

  Future<void> loadOrder(String id) async {
    final int generation = ++_orderDetailGeneration;
    orderDetailStatus = LoadStatus.loading;
    orderDetailMessage = null;
    notifyListeners();

    try {
      final dynamic raw = await _api.fetchOrder(id);
      if (generation != _orderDetailGeneration) return;
      orderDetail = Order.fromJson(JsonParsers.map(raw));
      orderDetailStatus = LoadStatus.success;
    } on ApiException catch (error) {
      if (generation != _orderDetailGeneration) return;
      orderDetailMessage = error.message;
      orderDetailStatus = LoadStatus.error;
    } catch (_) {
      if (generation != _orderDetailGeneration) return;
      orderDetailMessage = 'Gagal memuat detail pesanan. Coba lagi.';
      orderDetailStatus = LoadStatus.error;
    }
    notifyListeners();
  }

  Future<Order?> createOrder({
    required String recipientName,
    required String recipientPhone,
    required String address,
    required String paymentMethod,
    String? idempotencyKey,
  }) async {
    isSubmittingOrder = true;
    orderMessage = null;
    orderFieldErrors = <String, String>{};
    notifyListeners();

    try {
      final dynamic raw = await _api.createOrder(
        recipientName: recipientName,
        recipientPhone: recipientPhone,
        address: address,
        paymentMethod: paymentMethod,
        idempotencyKey: idempotencyKey ?? newIdempotencyKey(),
      );
      final Order order = Order.fromJson(JsonParsers.map(raw));
      lastCreatedOrder = order;
      // Riwayat akan dimuat ulang saat tab Akun dibuka.
      _orderListGeneration++;
      orderStatus = LoadStatus.initial;
      return order;
    } on ApiException catch (error) {
      orderMessage = error.message;
      orderFieldErrors = Map<String, String>.from(error.fieldErrors);
      return null;
    } catch (_) {
      orderMessage = 'Gagal membuat pesanan. Coba lagi.';
      return null;
    } finally {
      isSubmittingOrder = false;
      notifyListeners();
    }
  }

  /// Dipanggil saat logout atau sesi berakhir.
  void clearUserData() {
    clearFavorites();
    clearCart();
    clearOrders();
  }
}
