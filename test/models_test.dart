import 'package:flutter_test/flutter_test.dart';
import 'package:kopex_store/models.dart';

void main() {
  test('User membaca alias field backend', () {
    final User user = User.fromJson(<String, dynamic>{
      'id': 7,
      'full_name': 'Aurel User',
      'email': 'aurel@kopex.id',
      'whatsapp': '081234567890',
      'role': 'admin',
    });

    expect(user.id, '7');
    expect(user.name, 'Aurel User');
    expect(user.phone, '081234567890');
    expect(user.role, 'admin');
  });

  test('Product memuat varian, stok, dan gambar', () {
    final Product product = Product.fromJson(<String, dynamic>{
      'id': 'p1',
      'name': 'Kaos Timeless',
      'category': 'Kaos',
      'price': '249000',
      'images': <dynamic>[
        <String, dynamic>{'url': 'https://img/1.jpg'},
        'https://img/2.jpg',
      ],
      'variants': <dynamic>[
        <String, dynamic>{'id': 'v1', 'color': 'Hitam', 'size': 'M', 'stock': 3},
        <String, dynamic>{'id': 'v2', 'color': 'Hitam', 'size': 'L', 'stock': 0},
      ],
    });

    expect(product.price, 249000);
    expect(product.images, <String>['https://img/1.jpg', 'https://img/2.jpg']);
    expect(product.gallery.length, 2);
    expect(product.variants.length, 2);
    expect(product.variants.last.isSoldOut, isTrue);
    expect(product.totalStock, 3);
  });

  test('CartItem dan Order memuat data bersarang', () {
    final CartItem item = CartItem.fromJson(<String, dynamic>{
      'id': 'ci1',
      'product_variant_id': 'v1',
      'qty': 2,
      'product': <String, dynamic>{
        'id': 'p1',
        'name': 'Kaos Timeless',
        'image': 'https://img/1.jpg',
      },
      'variant': <String, dynamic>{
        'color': 'Hitam',
        'size': 'M',
        'price': 249000,
      },
    });

    expect(item.productId, 'p1');
    expect(item.productName, 'Kaos Timeless');
    expect(item.unitPrice, 249000);
    expect(item.imageUrl, 'https://img/1.jpg');

    final Order order = Order.fromJson(<String, dynamic>{
      'id': 'o1',
      'order_code': 'AUR-001',
      'status': 'diproses',
      'total': 498000,
      'shipping_cost': 15000,
      'recipient': <String, dynamic>{
        'name': 'Aurel',
        'phone': '081234567890',
        'address': 'Jl. Melati No. 12',
      },
      'items': <dynamic>[
        <String, dynamic>{
          'id': 'ci1',
          'qty': 2,
          'product_name': 'Kaos Timeless',
        },
      ],
    });

    expect(order.orderCode, 'AUR-001');
    expect(order.total, 498000);
    expect(order.recipientName, 'Aurel');
    expect(order.items.single.qty, 2);
  });

  test('thumbnailUrl diambil dari API atau diturunkan dari URL aset', () {
    const String full =
        'https://api.test/images/kopex_store/kaos/01-kaos-model.jpg';
    const String thumb =
        'https://api.test/images/kopex_store/thumbs/kaos/01-kaos-model.jpg';

    final Product fromApi = Product.fromJson(<String, dynamic>{
      'id': '1',
      'name': 'Kaos',
      'price': 100000,
      'images': <dynamic>[full],
      'thumbnail_url': thumb,
    });
    final Product derived = Product.fromJson(<String, dynamic>{
      'id': '2',
      'name': 'Kaos',
      'price': 100000,
      'images': <dynamic>[full],
    });
    final CartItem cart = CartItem.fromJson(<String, dynamic>{
      'id': 'ci1',
      'qty': 1,
      'image_url': full,
    });

    expect(fromApi.thumbnailUrl, thumb);
    expect(derived.thumbnailUrl, thumb);
    expect(cart.thumbnailUrl, thumb);
    expect(thumbnailOf('https://cdn.test/other.jpg'),
        'https://cdn.test/other.jpg');
  });

  test('OrderStatusLabel memetakan status server ke label Indonesia', () {
    expect(OrderStatusLabel.of('diproses'), 'Diproses');
    expect(OrderStatusLabel.of('dikemas'), 'Dikemas');
    expect(OrderStatusLabel.of('dikirim'), 'Dikirim');
    expect(OrderStatusLabel.of('selesai'), 'Selesai');
    expect(OrderStatusLabel.of('dibatalkan'), 'Dibatalkan');
    expect(OrderStatusLabel.of('status_baru'), 'status_baru');
  });
}
