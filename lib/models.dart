/// Pembaca JSON yang tahan terhadap variasi kecil kontrak backend.
abstract final class JsonParsers {
  static String str(dynamic value, {String fallback = ''}) {
    if (value == null) return fallback;
    if (value is String) return value;
    return value.toString();
  }

  static String? strOrNull(dynamic value) {
    if (value == null) return null;
    final String text = str(value).trim();
    return text.isEmpty ? null : text;
  }

  static int integer(dynamic value, {int fallback = 0}) {
    if (value is int) return value;
    if (value is num) return value.round();
    if (value is String) {
      final String text = value.trim();
      return int.tryParse(text) ?? num.tryParse(text)?.round() ?? fallback;
    }
    return fallback;
  }

  static bool boolean(dynamic value, {bool fallback = false}) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final String text = value.trim().toLowerCase();
      if (<String>['1', 'true', 'yes', 'y', 'aktif'].contains(text)) return true;
      if (<String>['0', 'false', 'no', 'n'].contains(text)) return false;
    }
    return fallback;
  }

  static List<dynamic> list(dynamic value) =>
      value is List ? value : const <dynamic>[];

  static Map<String, dynamic> map(dynamic value) =>
      value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

  static dynamic firstOf(Map<String, dynamic> json, List<String> keys) {
    for (final String key in keys) {
      final dynamic value = json[key];
      if (value != null) return value;
    }
    return null;
  }

  static DateTime? date(dynamic value) {
    if (value is String) return DateTime.tryParse(value);
    if (value is num) return DateTime.fromMillisecondsSinceEpoch(value.round());
    return null;
  }
}

/// Turunan URL thumbnail 432x576 dari URL aset KOPEX STORE.
String? thumbnailOf(String? url) {
  if (url == null || url.isEmpty) return null;
  return url.replaceFirst(
    '/images/kopex_store/',
    '/images/kopex_store/thumbs/',
  );
}

/// Label tampilan untuk status pesanan dari server.
abstract final class OrderStatusLabel {
  static const Map<String, String> _labels = <String, String>{
    'diproses': 'Diproses',
    'dikemas': 'Dikemas',
    'dikirim': 'Dikirim',
    'selesai': 'Selesai',
    'dibatalkan': 'Dibatalkan',
  };

  static String of(String status) => _labels[status.toLowerCase()] ?? status;
}

class User {
  const User({
    required this.id,
    required this.name,
    required this.email,
    this.phone = '',
    this.role = 'customer',
    this.avatarUrl,
  });

  final String id;
  final String name;
  final String email;
  final String phone;
  final String role;
  final String? avatarUrl;

  factory User.fromJson(Map<String, dynamic> json) => User(
        id: JsonParsers.str(JsonParsers.firstOf(json, <String>['id', 'user_id'])),
        name: JsonParsers.str(
          JsonParsers.firstOf(json, <String>['name', 'full_name', 'username']),
        ),
        email: JsonParsers.str(json['email']),
        phone: JsonParsers.str(
          JsonParsers.firstOf(json, <String>[
            'phone',
            'whatsapp',
            'phone_number',
          ]),
        ),
        role: JsonParsers.str(json['role']).isEmpty
            ? 'customer'
            : JsonParsers.str(json['role']),
        avatarUrl: JsonParsers.strOrNull(
          JsonParsers.firstOf(json, <String>[
            'avatar',
            'avatar_url',
            'photo_url',
          ]),
        ),
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'email': email,
        'phone': phone,
        'role': role,
        if (avatarUrl != null) 'avatar_url': avatarUrl,
      };
}

class ProductVariant {
  const ProductVariant({
    required this.id,
    required this.productId,
    required this.color,
    required this.size,
    required this.stock,
    this.colorHex = '',
    this.price = 0,
    this.imageUrl,
  });

  final String id;
  final String productId;
  final String color;
  final String colorHex;
  final String size;
  final int stock;
  final int price;
  final String? imageUrl;

  bool get isSoldOut => stock <= 0;

  factory ProductVariant.fromJson(Map<String, dynamic> json) => ProductVariant(
        id: JsonParsers.str(JsonParsers.firstOf(json, <String>['id', 'variant_id'])),
        productId: JsonParsers.str(
          JsonParsers.firstOf(json, <String>['product_id', 'productId']),
        ),
        color: JsonParsers.str(json['color']),
        colorHex: JsonParsers.str(
          JsonParsers.firstOf(json, <String>['color_hex', 'hex', 'code_color']),
        ),
        size: JsonParsers.str(json['size']),
        stock: JsonParsers.integer(json['stock']),
        price: JsonParsers.integer(
          JsonParsers.firstOf(json, <String>['price', 'unit_price']),
        ),
        imageUrl: JsonParsers.strOrNull(
          JsonParsers.firstOf(json, <String>['image', 'image_url', 'photo']),
        ),
      );
}

class ProductImage {
  const ProductImage({
    required this.url,
    required this.label,
    this.viewType = '',
  });

  final String url;
  final String label;
  final String viewType;
}

class Product {
  const Product({
    required this.id,
    required this.name,
    required this.category,
    required this.description,
    required this.price,
    required this.images,
    required this.variants,
    this.gallery = const <ProductImage>[],
    this.slug = '',
    this.compareAtPrice = 0,
    this.isFavorite = false,
    this.thumbnailUrl,
  });

  final String id;
  final String name;
  final String slug;
  final String category;
  final String description;
  final int price;
  final int compareAtPrice;
  final List<String> images;
  final List<ProductImage> gallery;
  final String? thumbnailUrl;
  final List<ProductVariant> variants;
  final bool isFavorite;

  String? get imageUrl => images.isEmpty ? null : images.first;

  int get totalStock => variants.fold<int>(
        0,
        (int sum, ProductVariant variant) => sum + variant.stock,
      );

  bool get isSoldOut => totalStock <= 0;

  factory Product.fromJson(Map<String, dynamic> json) {
    final dynamic rawGallery = json['gallery'];
    final dynamic rawImages = JsonParsers.firstOf(json, <String>[
      'images',
      'photos',
    ]);
    final List<String> images = _parseImages(
      rawImages ?? json['image'] ?? json['image_url'],
    );

    return Product(
      id: JsonParsers.str(JsonParsers.firstOf(json, <String>['id', 'product_id'])),
      name: JsonParsers.str(JsonParsers.firstOf(json, <String>['name', 'title'])),
      slug: JsonParsers.str(json['slug']),
      category: JsonParsers.str(
        JsonParsers.firstOf(json, <String>['category', 'category_name']),
      ),
      description: JsonParsers.str(
        JsonParsers.firstOf(json, <String>['description', 'detail']),
      ),
      price: JsonParsers.integer(
        JsonParsers.firstOf(json, <String>['price', 'unit_price']),
      ),
      compareAtPrice: JsonParsers.integer(
        JsonParsers.firstOf(json, <String>['compare_at_price', 'old_price']),
      ),
      images: images,
      thumbnailUrl: JsonParsers.strOrNull(json['thumbnail_url']) ??
          thumbnailOf(images.isEmpty ? null : images.first),
      gallery: _parseGallery(
        rawGallery ?? rawImages ?? json['image'] ?? json['image_url'],
      ),
      variants: JsonParsers.list(
        JsonParsers.firstOf(json, <String>['variants', 'product_variants']),
      )
          .map((dynamic item) => ProductVariant.fromJson(JsonParsers.map(item)))
          .toList(),
      isFavorite: JsonParsers.boolean(
        JsonParsers.firstOf(json, <String>['is_favorite', 'favorite', 'liked']),
      ),
    );
  }

  static List<ProductImage> _parseGallery(dynamic raw) {
    const Map<String, String> labels = <String, String>{
      'model': 'Model',
      'flatlay': 'Flat-Lay',
      'fabric': 'Bahan',
    };
    final List<ProductImage> images = <ProductImage>[];
    for (final dynamic item in JsonParsers.list(raw)) {
      if (item is Map) {
        final Map<String, dynamic> json = JsonParsers.map(item);
        final String url = JsonParsers.str(
          JsonParsers.firstOf(json, <String>['url', 'image', 'image_url', 'src']),
        );
        if (url.isEmpty) continue;
        String label = JsonParsers.str(
          JsonParsers.firstOf(json, <String>['label', 'name']),
        );
        if (label.isEmpty) {
          label = labels[JsonParsers.str(json['view_type'])] ?? 'Produk';
        }
        images.add(
          ProductImage(
            url: url,
            label: label,
            viewType: JsonParsers.str(json['view_type']),
          ),
        );
      } else if (item is String && item.trim().isNotEmpty) {
        images.add(ProductImage(url: item.trim(), label: 'Produk'));
      }
    }
    return images;
  }

  static List<String> _parseImages(dynamic raw) {
    final List<String> images = <String>[];
    for (final dynamic item in JsonParsers.list(raw)) {
      if (item is String && item.trim().isNotEmpty) {
        images.add(item.trim());
      } else if (item is Map) {
        final String? url = JsonParsers.strOrNull(
          JsonParsers.firstOf(
            Map<String, dynamic>.from(item),
            <String>['url', 'image_url', 'image', 'src'],
          ),
        );
        if (url != null) images.add(url);
      }
    }
    if (images.isEmpty && raw is String) {
      final String? url = JsonParsers.strOrNull(raw);
      if (url != null) images.add(url);
    }
    return images;
  }
}

class CartItem {
  const CartItem({
    required this.id,
    required this.variantId,
    required this.productId,
    required this.productName,
    required this.color,
    required this.size,
    required this.unitPrice,
    required this.qty,
    required this.subtotal,
    this.imageUrl,
    this.thumbnailUrl,
  });

  final String id;
  final String variantId;
  final String productId;
  final String productName;
  final String color;
  final String size;
  final int unitPrice;
  final int qty;
  final int subtotal;
  final String? imageUrl;
  final String? thumbnailUrl;

  factory CartItem.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> product = JsonParsers.map(json['product']);
    final Map<String, dynamic> variant = JsonParsers.map(json['variant']);
    final String? imageUrl = JsonParsers.strOrNull(
      _pick(json, product, variant, <String>[
        'image',
        'image_url',
        'photo',
      ]),
    );

    return CartItem(
      id: JsonParsers.str(_pick(json, product, variant, <String>[
        'id',
        'cart_item_id',
      ])),
      variantId: JsonParsers.str(
        json['product_variant_id'] ?? json['variant_id'] ?? variant['id'],
      ),
      productId: JsonParsers.str(
        json['product_id'] ?? json['productId'] ?? product['id'],
      ),
      productName: JsonParsers.str(
        json['product_name'] ?? json['name'] ?? product['name'],
      ),
      color: JsonParsers.str(_pick(json, product, variant, <String>['color'])),
      size: JsonParsers.str(_pick(json, product, variant, <String>['size'])),
      unitPrice: JsonParsers.integer(_pick(json, product, variant, <String>[
        'unit_price',
        'price',
      ])),
      qty: JsonParsers.integer(_pick(json, product, variant, <String>[
        'qty',
        'quantity',
      ])),
      subtotal: JsonParsers.integer(_pick(json, product, variant, <String>[
        'subtotal',
        'line_total',
      ])),
      imageUrl: imageUrl,
      thumbnailUrl: JsonParsers.strOrNull(json['thumbnail_url']) ??
          thumbnailOf(imageUrl),
    );
  }

  static dynamic _pick(
    Map<String, dynamic> item,
    Map<String, dynamic> product,
    Map<String, dynamic> variant,
    List<String> keys,
  ) {
    for (final String key in keys) {
      for (final Map<String, dynamic> source in <Map<String, dynamic>>[
        item,
        product,
        variant,
      ]) {
        final dynamic value = source[key];
        if (value != null) return value;
      }
    }
    return null;
  }
}

class Order {
  const Order({
    required this.id,
    required this.orderCode,
    required this.status,
    required this.items,
    this.subtotal = 0,
    this.shippingCost = 0,
    this.total = 0,
    this.paymentMethod = '',
    this.recipientName = '',
    this.recipientPhone = '',
    this.address = '',
    this.createdAt,
  });

  final String id;
  final String orderCode;
  final String status;
  final List<CartItem> items;
  final int subtotal;
  final int shippingCost;
  final int total;
  final String paymentMethod;
  final String recipientName;
  final String recipientPhone;
  final String address;
  final DateTime? createdAt;

  factory Order.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> recipient = JsonParsers.map(
      JsonParsers.firstOf(json, <String>['recipient', 'shipping_address']),
    );

    return Order(
      id: JsonParsers.str(_pick(json, recipient, <String>['id', 'order_id'])),
      orderCode: JsonParsers.str(
        _pick(json, recipient, <String>['order_code', 'code', 'invoice']),
      ),
      status: JsonParsers.str(json['status']),
      items: JsonParsers.list(
        JsonParsers.firstOf(json, <String>['items', 'products', 'order_items']),
      )
          .map((dynamic item) => CartItem.fromJson(JsonParsers.map(item)))
          .toList(),
      subtotal: JsonParsers.integer(json['subtotal']),
      shippingCost: JsonParsers.integer(
        JsonParsers.firstOf(json, <String>[
          'shipping_cost',
          'ongkir',
          'shipping_fee',
        ]),
      ),
      total: JsonParsers.integer(json['total']),
      paymentMethod: JsonParsers.str(
        _pick(json, recipient, <String>['payment_method', 'payment']),
      ),
      recipientName: JsonParsers.str(
        _pick(json, recipient, <String>['recipient_name', 'name']),
      ),
      recipientPhone: JsonParsers.str(
        _pick(json, recipient, <String>[
          'recipient_phone',
          'whatsapp',
          'phone',
        ]),
      ),
      address: JsonParsers.str(
        _pick(json, recipient, <String>['address', 'full_address']),
      ),
      createdAt: JsonParsers.date(
        JsonParsers.firstOf(json, <String>['created_at', 'createdAt']),
      ),
    );
  }

  static dynamic _pick(
    Map<String, dynamic> json,
    Map<String, dynamic> recipient,
    List<String> keys,
  ) {
    for (final String key in keys) {
      if (json[key] != null) return json[key];
      if (recipient[key] != null) return recipient[key];
    }
    return null;
  }
}
