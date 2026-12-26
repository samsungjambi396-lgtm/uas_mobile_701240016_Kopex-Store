import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../models.dart';
import '../providers/store_provider.dart';
import '../widgets/bottom_nav_bar.dart';
import '../widgets/product_card.dart';
import '../widgets/state_views.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.onOpenShop,
    required this.onProductTap,
    required this.onOpenBag,
  });

  final VoidCallback onOpenShop;
  final ValueChanged<Product> onProductTap;
  final VoidCallback onOpenBag;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final StoreProvider store = context.read<StoreProvider>();
      if (store.productStatus == LoadStatus.initial ||
          store.productStatus == LoadStatus.error) {
        store.loadProducts();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Consumer<StoreProvider>(
          builder: (BuildContext context, StoreProvider store, Widget? _) {
            return CustomScrollView(
              slivers: <Widget>[
                SliverToBoxAdapter(child: _hero(theme)),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 28, 20, 0),
                    child: Text('Lookbook', style: theme.textTheme.headlineSmall),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                    child: _lookbook(store),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 32, 20, 12),
                    child: Text(
                      'Pilihan KOPEX STORE',
                      style: theme.textTheme.headlineSmall,
                    ),
                  ),
                ),
                _catalogSection(store),
                const SliverToBoxAdapter(child: SizedBox(height: 24)),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _hero(ThemeData theme) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
      decoration: const BoxDecoration(color: AppColors.navBar),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'KOPEX STORE',
                  style: theme.textTheme.displayMedium?.copyWith(
                    color: Colors.white,
                  ),
                ),
              ),
              IconTheme(
                data: const IconThemeData(color: Colors.white),
                child: CartActionButton(onPressed: widget.onOpenBag),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Timeless Essentials',
            style: theme.textTheme.titleLarge?.copyWith(
              color: AppColors.inkOnDarkMuted,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Potongan sederhana yang tetap relevan, musim demi musim.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: AppColors.inkOnDarkMuted,
            ),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: widget.onOpenShop,
            child: const Text('Lihat Katalog'),
          ),
        ],
      ),
    );
  }

  Widget _lookbook(StoreProvider store) {
    switch (store.productStatus) {
      case LoadStatus.loading:
      case LoadStatus.initial:
        return const SizedBox(height: 220, child: LoadingSkeleton(itemCount: 1));
      case LoadStatus.error:
        return ErrorRetryView(
          message: store.productMessage ?? 'Gagal memuat lookbook.',
          onRetry: store.refreshProducts,
        );
      case LoadStatus.empty:
        return const SizedBox(height: 220, child: EmptyView(title: 'Lookbook kosong'));
      case LoadStatus.success:
        final List<String> photos = store.products
            .map((item) => item.thumbnailUrl ?? item.imageUrl)
            .whereType<String>()
            .take(2)
            .toList();
        if (photos.isEmpty) {
          return const SizedBox(height: 220, child: EmptyView(title: 'Foto belum tersedia'));
        }
        return Row(
          children: <Widget>[
            for (int i = 0; i < photos.length; i++) ...<Widget>[
              if (i > 0) const SizedBox(width: 10),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: AspectRatio(
                    aspectRatio: 3 / 4,
                    child: CachedNetworkImage(
                      imageUrl: photos[i],
                      fit: BoxFit.cover,
                      memCacheWidth: 360,
                      memCacheHeight: 480,
                      placeholder: (BuildContext _, String _) =>
                          const ColoredBox(color: AppColors.card),
                      errorWidget: (BuildContext _, String _, Object _) =>
                          const Center(
                        child: Icon(Icons.broken_image_outlined,
                            color: AppColors.borderControl),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        );
    }
  }

  Widget _catalogSection(StoreProvider store) {
    switch (store.productStatus) {
      case LoadStatus.loading:
      case LoadStatus.initial:
        return const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: LoadingSkeleton(),
          ),
        );
      case LoadStatus.error:
        return SliverToBoxAdapter(
          child: ErrorRetryView(
            message: store.productMessage ?? 'Gagal memuat produk.',
            onRetry: store.refreshProducts,
          ),
        );
      case LoadStatus.empty:
        return const SliverToBoxAdapter(
          child: EmptyView(title: 'Belum ada produk'),
        );
      case LoadStatus.success:
        return SliverToBoxAdapter(
          child: SizedBox(
            height: 400,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: store.products.take(8).length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (BuildContext context, int index) {
                return SizedBox(
                  width: 160,
                  child: ProductCard(
                    product: store.products[index],
                    onTap: () => widget.onProductTap(store.products[index]),
                  ),
                );
              },
            ),
          ),
        );
    }
  }
}
