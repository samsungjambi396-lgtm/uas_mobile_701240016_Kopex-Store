import 'package:flutter_test/flutter_test.dart';
import 'package:kopex_store/core/api_client.dart';
import 'package:kopex_store/core/theme.dart';
import 'package:kopex_store/models.dart';
import 'package:kopex_store/providers/auth_provider.dart';
import 'package:kopex_store/providers/store_provider.dart';
import 'package:kopex_store/screens/home_screen.dart';
import 'package:kopex_store/screens/profile_screen.dart';
import 'package:kopex_store/screens/shop_screen.dart';
import 'package:kopex_store/widgets/bottom_nav_bar.dart';
import 'package:kopex_store/widgets/product_card.dart';
import 'package:kopex_store/widgets/state_views.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'helpers/fake_api.dart';

Widget wrap(Widget child, {List<Widget>? overrides}) {
  final ApiClient api = makeApiClient(
    (_) => jsonResponse(200, {'success': true, 'data': <dynamic>[]}),
    tokenStorage: InMemoryTokenStorage(),
  );
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>(create: (_) => AuthProvider(api)),
      ChangeNotifierProvider<StoreProvider>(create: (_) => StoreProvider(api)),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(body: child),
    ),
  );
}

const Product sampleProduct = Product(
  id: '1',
  name: 'Kaos Timeless',
  category: 'Kaos',
  description: 'Katun combed',
  price: 249000,
  images: <String>['https://img/1.jpg'],
  variants: <ProductVariant>[],
);

void main() {
  testWidgets('ProductCard menampilkan nama, kategori, dan harga',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      wrap(
        Center(
          child: SizedBox(
            width: 180,
            child: ProductCard(product: sampleProduct, isFavorite: true),
          ),
        ),
      ),
    );
    expect(find.text('KAOS'), findsOneWidget);
    expect(find.text('Kaos Timeless'), findsOneWidget);
    expect(find.text('Rp 249.000'), findsOneWidget);
    expect(find.byTooltip('Hapus favorit'), findsOneWidget);
  });

  testWidgets('EmptyView dan ErrorRetryView menampilkan aksi',
      (WidgetTester tester) async {
    await tester.pumpWidget(wrap(
      Column(
        children: <Widget>[
          EmptyView(
            title: 'Tas kosong',
            actionLabel: 'Jelajahi',
            onAction: () {},
          ),
          ErrorRetryView(message: 'Server mati', onRetry: () {}),
        ],
      ),
    ));
    expect(find.text('Tas kosong'), findsOneWidget);
    expect(find.text('Jelajahi'), findsOneWidget);
    expect(find.text('Server mati'), findsOneWidget);
    expect(find.text('Coba Lagi'), findsOneWidget);
  });

  testWidgets('BottomNavBar menampilkan empat tab', (WidgetTester tester) async {
    await tester.pumpWidget(wrap(
      BottomNavBar(selectedIndex: 0, onDestinationSelected: (_) {}),
    ));
    expect(find.byType(NavigationDestination), findsNWidgets(4));
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Akun'), findsOneWidget);
  });

  testWidgets('ProfileScreen guest menampilkan form Masuk/Daftar',
      (WidgetTester tester) async {
    await tester.pumpWidget(wrap(ProfileScreen(onOpenBag: () {})));
    await tester.pumpAndSettle();
    expect(find.text('Masuk'), findsWidgets);
    expect(find.text('Daftar'), findsWidgets);
    await tester.tap(find.text('Daftar'));
    await tester.pumpAndSettle();
    expect(find.text('Buat Akun'), findsOneWidget);
  });

  testWidgets('ShopScreen guest menekan favorit memanggil onRequireAuth',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    bool requiredAuth = false;
    final ApiClient api = makeApiClient(
      (_) => jsonResponse(200, {
        'success': true,
        'data': <dynamic>[
          <String, dynamic>{
            'id': '1',
            'name': 'Kaos Timeless',
            'category': 'Kaos',
            'price': 249000,
            'images': <dynamic>['https://img/1.jpg'],
          },
        ],
      }),
      tokenStorage: InMemoryTokenStorage(),
    );
    addTearDown(api.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>(create: (_) => AuthProvider(api)),
          ChangeNotifierProvider<StoreProvider>(create: (_) => StoreProvider(api)),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: ShopScreen(
            onProductTap: (_) {},
            onOpenBag: () {},
            onRequireAuth: () => requiredAuth = true,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Simpan favorit'));
    await tester.pumpAndSettle();

    expect(requiredAuth, isTrue);
  });

  testWidgets('ShopScreen menampilkan harga produk tanpa terpotong',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final ApiClient api = makeApiClient(
      (_) => jsonResponse(200, {
        'success': true,
        'data': <dynamic>[
          <String, dynamic>{
            'id': '1',
            'name': 'Kaos Timeless',
            'category': 'Kaos',
            'price': 249000,
            'images': <dynamic>['https://img/1.jpg'],
          },
        ],
      }),
      tokenStorage: InMemoryTokenStorage(),
    );
    addTearDown(api.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>(create: (_) => AuthProvider(api)),
          ChangeNotifierProvider<StoreProvider>(create: (_) => StoreProvider(api)),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: ShopScreen(
            onProductTap: (_) {},
            onOpenBag: () {},
            onRequireAuth: () {},
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final Rect card = tester.getRect(find.byType(ProductCard));
    final Rect price = tester.getRect(find.text('Rp 249.000'));
    expect(price.bottom, lessThanOrEqualTo(card.bottom));
    expect(price.top, greaterThanOrEqualTo(card.top));
  });

  ApiClient discountedApi() => makeApiClient(
        (_) => jsonResponse(200, {
          'success': true,
          'data': <dynamic>[
            <String, dynamic>{
              'id': '1',
              'name': 'Celana Denim Straight',
              'category': 'Celana',
              'price': 399000,
              'compare_at_price': 429000,
              'images': <dynamic>['https://img/1.jpg'],
            },
          ],
        }),
        tokenStorage: InMemoryTokenStorage(),
      );

  testWidgets('ShopScreen menampilkan harga diskon tanpa terpotong',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final ApiClient api = discountedApi();
    addTearDown(api.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>(create: (_) => AuthProvider(api)),
          ChangeNotifierProvider<StoreProvider>(create: (_) => StoreProvider(api)),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: ShopScreen(
            onProductTap: (_) {},
            onOpenBag: () {},
            onRequireAuth: () {},
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final Rect card = tester.getRect(find.byType(ProductCard));
    final Rect discount = tester.getRect(find.text('Rp 429.000'));
    expect(discount.bottom, lessThanOrEqualTo(card.bottom));
  });

  testWidgets('HomeScreen menampilkan harga diskon tanpa terpotong',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final ApiClient api = discountedApi();
    addTearDown(api.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>(create: (_) => AuthProvider(api)),
          ChangeNotifierProvider<StoreProvider>(create: (_) => StoreProvider(api)),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: HomeScreen(
            onOpenShop: () {},
            onProductTap: (_) {},
            onOpenBag: () {},
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
    await tester.pump();
    expect(find.byType(ProductCard), findsWidgets);
    final Rect card = tester.getRect(find.byType(ProductCard).first);
    final Rect discount = tester.getRect(find.text('Rp 429.000').first);
    expect(discount.bottom, lessThanOrEqualTo(card.bottom));
  });
}
