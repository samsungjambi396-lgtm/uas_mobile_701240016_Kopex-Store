import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../models.dart';
import '../providers/auth_provider.dart';
import '../providers/store_provider.dart';
import '../widgets/bottom_nav_bar.dart';
import '../widgets/product_card.dart';
import '../widgets/state_views.dart';

class ShopScreen extends StatefulWidget {
  const ShopScreen({
    super.key,
    required this.onProductTap,
    required this.onOpenBag,
    required this.onRequireAuth,
  });

  final ValueChanged<Product> onProductTap;
  final VoidCallback onOpenBag;
  final VoidCallback onRequireAuth;

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  static const List<String> _categories = <String>[
    'Semua',
    'Kaos',
    'Kemeja',
    'Hoodie',
    'Celana',
  ];

  final TextEditingController _search = TextEditingController();
  Timer? _debounce;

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
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(
      const Duration(milliseconds: 300),
      () => context.read<StoreProvider>().setQuery(value),
    );
  }

  Future<void> _reset() async {
    _debounce?.cancel();
    _search.clear();
    await context.read<StoreProvider>().clearFilters();
  }

  void _showFilterSheet() {
    final StoreProvider store = context.read<StoreProvider>();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (BuildContext sheetContext) => _FilterSheet(
        initialSize: store.size,
        initialMaxPrice: store.maxPrice,
        initialSort: store.sort,
        onApply: (String? size, int? maxPrice, String sort) async {
          await context.read<StoreProvider>().setFilters(
                size: size,
                maxPrice: maxPrice,
                sort: sort,
              );
          if (sheetContext.mounted) Navigator.pop(sheetContext);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Shop'),
        actions: <Widget>[
          CartActionButton(onPressed: widget.onOpenBag),
          IconButton(
            tooltip: 'Filter & urutkan',
            icon: const Icon(Icons.tune),
            onPressed: _showFilterSheet,
          ),
        ],
      ),
      body: SafeArea(
        child: Consumer<StoreProvider>(
          builder: (BuildContext context, StoreProvider store, Widget? _) {
            return Column(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: TextField(
                    controller: _search,
                    onChanged: _onSearchChanged,
                    decoration: const InputDecoration(
                      hintText: 'Cari produk...',
                      prefixIcon: Icon(Icons.search),
                    ),
                  ),
                ),
                SizedBox(
                  height: 52,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: _categories.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (BuildContext context, int index) {
                      final String category = _categories[index];
                      return ChoiceChip(
                        label: Text(category),
                        selected: store.category == category,
                        onSelected: (_) => store.setCategory(category),
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          '${store.products.length} produk',
                          style: theme.textTheme.bodySmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _showFilterSheet,
                        icon: const Icon(Icons.tune, size: 16),
                        label: const Text('Filter'),
                      ),
                    ],
                  ),
                ),
                Expanded(child: _content(store)),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _content(StoreProvider store) {
    switch (store.productStatus) {
      case LoadStatus.loading:
      case LoadStatus.initial:
        return const SingleChildScrollView(
          padding: EdgeInsets.all(16),
          child: LoadingSkeleton(),
        );
      case LoadStatus.error:
        return ErrorRetryView(
          message: store.productMessage ?? 'Gagal memuat produk.',
          onRetry: store.refreshProducts,
        );
      case LoadStatus.empty:
        return EmptyView(
          title: 'Produk tidak ditemukan',
          message: 'Coba kata kunci atau filter lain.',
          actionLabel: 'Reset Filter',
          onAction: _reset,
        );
      case LoadStatus.success:
        return NotificationListener<ScrollNotification>(
          onNotification: (ScrollNotification n) {
            if (n.metrics.pixels >= n.metrics.maxScrollExtent - 300) {
              context.read<StoreProvider>().loadMoreProducts();
            }
            return false;
          },
          child: Column(
            children: <Widget>[
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  itemCount: store.products.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    mainAxisExtent: 388,
                  ),
                  itemBuilder: (BuildContext context, int index) {
                    final Product item = store.products[index];
                    return ProductCard(
                      product: item,
                      isFavorite: store.isFavorite(item.id),
                      onFavoriteTap: () {
                        if (!context.read<AuthProvider>().isAuthenticated) {
                          widget.onRequireAuth();
                          return;
                        }
                        store.toggleFavorite(item.id);
                      },
                      onTap: () => widget.onProductTap(item),
                    );
                  },
                ),
              ),
              if (store.isLoadingMoreProducts)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Center(child: CircularProgressIndicator()),
                ),
            ],
          ),
        );
    }
  }
}

typedef _FilterApply = Future<void> Function(
  String? size,
  int? maxPrice,
  String sort,
);

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({
    required this.initialSize,
    required this.initialMaxPrice,
    required this.initialSort,
    required this.onApply,
  });

  final String? initialSize;
  final int? initialMaxPrice;
  final String initialSort;
  final _FilterApply onApply;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  static const List<String> _sizes = <String>[
    'Semua',
    'S',
    'M',
    'L',
    'XL',
    'XXL',
  ];
  static const List<(String, int?)> _prices = <(String, int?)>[
    ('Semua', null),
    ('≤ Rp 250.000', 250000),
    ('≤ Rp 350.000', 350000),
    ('≤ Rp 500.000', 500000),
  ];
  static const List<(String, String)> _sorts = <(String, String)>[
    ('Terbaru', 'newest'),
    ('Harga Terendah', 'price_asc'),
    ('Harga Tertinggi', 'price_desc'),
    ('Nama A-Z', 'name'),
  ];

  late String? _size = widget.initialSize;
  late int? _maxPrice = widget.initialMaxPrice;
  late String _sort = widget.initialSort;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text('Filter & Urutkan', style: theme.textTheme.headlineSmall),
              const SizedBox(height: 16),
              Text('Ukuran', style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: _sizes.map((String size) {
                  return ChoiceChip(
                    label: Text(size),
                    selected: _size == (size == 'Semua' ? null : size),
                    onSelected: (_) =>
                        setState(() => _size = size == 'Semua' ? null : size),
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),
              Text('Harga maksimal', style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: _prices.map((item) {
                  return ChoiceChip(
                    label: Text(item.$1),
                    selected: _maxPrice == item.$2,
                    onSelected: (_) => setState(() => _maxPrice = item.$2),
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),
              Text('Urutkan', style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: _sorts.map((item) {
                  return ChoiceChip(
                    label: Text(item.$1),
                    selected: _sort == item.$2,
                    onSelected: (_) => setState(() => _sort = item.$2),
                  );
                }).toList(),
              ),
              const SizedBox(height: 24),
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => setState(() {
                        _size = null;
                        _maxPrice = null;
                        _sort = 'newest';
                      }),
                      child: const Text('Reset'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      onPressed: () => widget.onApply(_size, _maxPrice, _sort),
                      child: const Text('Terapkan'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
