import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../providers/auth_provider.dart';
import '../providers/store_provider.dart';
import '../widgets/product_card.dart';
import '../widgets/state_views.dart';

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({
    super.key,
    required this.onProductTap,
    required this.onRequireAuth,
  });

  final ValueChanged<Product> onProductTap;
  final VoidCallback onRequireAuth;

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && context.read<AuthProvider>().isAuthenticated) {
        context.read<StoreProvider>().loadFavorites();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Favorit')),
      body: SafeArea(
        child: Consumer<StoreProvider>(
          builder: (BuildContext context, StoreProvider store, Widget? _) {
            if (!context.watch<AuthProvider>().isAuthenticated) {
              return EmptyView(
                title: 'Masuk untuk melihat favorit',
                message: 'Simpan produk favorit setelah masuk ke akun Anda.',
                icon: Icons.favorite_border,
                actionLabel: 'Masuk / Daftar',
                onAction: widget.onRequireAuth,
              );
            }
            switch (store.favoriteStatus) {
              case LoadStatus.initial:
              case LoadStatus.loading:
                return const SingleChildScrollView(
                  padding: EdgeInsets.all(16),
                  child: LoadingSkeleton(),
                );
              case LoadStatus.error:
                return ErrorRetryView(
                  message: store.favoriteMessage ?? 'Gagal memuat favorit.',
                  onRetry: store.loadFavorites,
                );
              case LoadStatus.empty:
                return EmptyView(
                  title: 'Belum ada favorit',
                  message: 'Simpan produk yang Anda suka lewat tombol hati.',
                  icon: Icons.favorite_border,
                  actionLabel: 'Muat Ulang',
                  onAction: store.loadFavorites,
                );
              case LoadStatus.success:
                return GridView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  itemCount: store.favoriteItems.length,
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    mainAxisExtent: 388,
                  ),
                  itemBuilder: (BuildContext context, int index) {
                    final Product product = store.favoriteItems[index];
                    return ProductCard(
                      product: product,
                      isFavorite: true,
                      onFavoriteTap: () => store.toggleFavorite(product.id),
                      onTap: () => widget.onProductTap(product),
                    );
                  },
                );
            }
          },
        ),
      ),
    );
  }
}
