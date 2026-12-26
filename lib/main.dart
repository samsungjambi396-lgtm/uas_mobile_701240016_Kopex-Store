import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/api_client.dart';
import 'core/theme.dart';
import 'models.dart';
import 'providers/auth_provider.dart';
import 'providers/store_provider.dart';
import 'screens/bag_screen.dart';
import 'screens/checkout_screen.dart';
import 'screens/favorites_screen.dart';
import 'screens/home_screen.dart';
import 'screens/product_detail_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/shop_screen.dart';
import 'widgets/bottom_nav_bar.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const KopexStoreApp());
}

class KopexStoreApp extends StatefulWidget {
  const KopexStoreApp({super.key});

  @override
  State<KopexStoreApp> createState() => _KopexStoreAppState();
}

class _KopexStoreAppState extends State<KopexStoreApp> {
  late final ApiClient _apiClient;
  late final AuthProvider _auth;
  late final StoreProvider _store;

  @override
  void initState() {
    super.initState();
    _apiClient = ApiClient();
    _auth = AuthProvider(_apiClient);
    _store = StoreProvider(_apiClient);
    _apiClient.sessionExpired.addListener(_onSessionExpired);
    _auth.addListener(_onAuthChanged);
  }

  void _onSessionExpired() => _auth.expireSession();

  void _onAuthChanged() {
    if (_auth.isAuthenticated && _apiClient.sessionExpired.value) {
      _apiClient.acknowledgeSessionExpired();
    }
    if (!_auth.isAuthenticated) {
      _store.clearUserData();
    }
  }

  @override
  void dispose() {
    _apiClient.sessionExpired.removeListener(_onSessionExpired);
    _auth.removeListener(_onAuthChanged);
    _auth.dispose();
    _store.dispose();
    _apiClient.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: _auth),
        ChangeNotifierProvider<StoreProvider>.value(value: _store),
      ],
      child: MaterialApp(
        title: 'KOPEX STORE',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        home: const _MainShell(),
      ),
    );
  }
}

/// Kerangka utama: empat tab yang juga dapat diakses guest.
/// Aksi yang butuh akun (favorit, tas, checkout) mengarah ke tab Akun.
class _MainShell extends StatefulWidget {
  const _MainShell();

  @override
  State<_MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<_MainShell> {
  int _index = 0;
  AuthProvider? _auth;
  bool _wasAuthenticated = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_auth != null) return;
    _auth = context.read<AuthProvider>();
    _auth!.addListener(_onAuthChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _auth!.restoreSession();
    });
  }

  @override
  void dispose() {
    _auth?.removeListener(_onAuthChanged);
    super.dispose();
  }

  void _onAuthChanged() {
    final bool authenticated = _auth?.isAuthenticated ?? false;
    if (authenticated && !_wasAuthenticated) {
      final StoreProvider store = context.read<StoreProvider>();
      store.loadCart();
      store.loadFavorites();
      store.loadOrders();
    }
    _wasAuthenticated = authenticated;
  }

  void _requireAuth() {
    if (_auth?.isAuthenticated ?? false) return;
    setState(() => _index = 3);
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        const SnackBar(content: Text('Masuk untuk melanjutkan.')),
      );
  }

  void _openShop() => setState(() => _index = 1);

  void _openAccount() => setState(() => _index = 3);

  void _goHome() {
    Navigator.of(context).popUntil((Route<dynamic> route) => route.isFirst);
    setState(() => _index = 0);
  }

  void _openProduct(Product product) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ProductDetailScreen(
          productId: product.id,
          onOpenBag: _openBag,
          onRequireAuth: _requireAuth,
        ),
      ),
    );
  }

  void _openBag() {
    if (!(_auth?.isAuthenticated ?? false)) {
      _requireAuth();
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BagScreen(
          onCheckout: _openCheckout,
          onOpenShop: _openShopFromBag,
        ),
      ),
    );
  }

  void _openShopFromBag() {
    Navigator.of(context).pop();
    setState(() => _index = 1);
  }

  void _openCheckout() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CheckoutScreen(
          onViewOrders: () {
            Navigator.of(context).popUntil(
              (Route<dynamic> route) => route.isFirst,
            );
            _openAccount();
          },
          onHome: _goHome,
          onOpenBag: () => Navigator.of(context).maybePop(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: switch (_index) {
        0 => HomeScreen(
          onOpenShop: _openShop,
          onProductTap: _openProduct,
          onOpenBag: _openBag,
        ),
        1 => ShopScreen(
          onProductTap: _openProduct,
          onOpenBag: _openBag,
          onRequireAuth: _requireAuth,
        ),
        2 => FavoritesScreen(
          onProductTap: _openProduct,
          onRequireAuth: _requireAuth,
        ),
        _ => ProfileScreen(onOpenBag: _openBag),
      },
      bottomNavigationBar: BottomNavBar(
        selectedIndex: _index,
        onDestinationSelected: (int index) => setState(() => _index = index),
      ),
    );
  }
}
