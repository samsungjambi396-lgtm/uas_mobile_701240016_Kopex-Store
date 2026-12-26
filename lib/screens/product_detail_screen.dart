import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/helpers.dart';
import '../core/theme.dart';
import '../models.dart';
import '../providers/auth_provider.dart';
import '../providers/store_provider.dart';
import '../widgets/bottom_nav_bar.dart';
import '../widgets/state_views.dart';

class ProductDetailScreen extends StatefulWidget {
  const ProductDetailScreen({
    super.key,
    required this.productId,
    required this.onOpenBag,
    required this.onRequireAuth,
  });

  final String productId;
  final VoidCallback onOpenBag;
  final VoidCallback onRequireAuth;

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  final PageController _pageController = PageController();

  int _pageIndex = 0;
  int _colorIndex = 0;
  ProductVariant? _selectedVariant;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<StoreProvider>().loadDetail(widget.productId);
      }
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  List<_ColorOption> _colorOptions(Product product) {
    final Set<String> seen = <String>{};
    final List<_ColorOption> options = <_ColorOption>[];
    for (final ProductVariant variant in product.variants) {
      final String key = '${variant.color}|${variant.colorHex}';
      if (seen.add(key)) {
        options.add(
          _ColorOption(
            name: variant.color,
            hex: variant.colorHex.isEmpty ? '#141413' : variant.colorHex,
          ),
        );
      }
    }
    return options;
  }

  List<ProductVariant> _variantsForColor(
    Product product,
    _ColorOption color,
  ) {
    return product.variants
        .where(
          (ProductVariant variant) =>
              variant.color == color.name ||
              (variant.colorHex.isNotEmpty && variant.colorHex == color.hex),
        )
        .toList();
  }

  Future<void> _addToCart() async {
    final ProductVariant? variant = _selectedVariant;
    if (variant == null) {
      _showMessage('Pilih ukuran terlebih dahulu.');
      return;
    }

    final StoreProvider store = context.read<StoreProvider>();
    final bool ok = await store.addToCart(
      productVariantId: variant.id,
      qty: 1,
    );
    if (!mounted) return;
    _showMessage(ok ? 'Berhasil disimpan ke tas.' : store.cartMessage ?? 'Gagal menyimpan ke tas.');
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Produk'),
        actions: <Widget>[
          CartActionButton(onPressed: widget.onOpenBag),
          Selector<StoreProvider, bool>(
            selector: (_, StoreProvider s) => s.isFavorite(widget.productId),
            builder: (BuildContext context, bool favoriteNow, Widget? _) {
              return IconButton(
                tooltip: favoriteNow ? 'Hapus favorit' : 'Simpan favorit',
                icon: Icon(
                  favoriteNow ? Icons.favorite : Icons.favorite_border,
                  color: favoriteNow ? AppColors.accent : null,
                ),
                onPressed: () {
                  if (!context.read<AuthProvider>().isAuthenticated) {
                    widget.onRequireAuth();
                    return;
                  }
                  context.read<StoreProvider>().toggleFavorite(widget.productId);
                },
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Consumer<StoreProvider>(
          builder: (BuildContext context, StoreProvider store, Widget? _) {
            switch (store.detailStatus) {
              case LoadStatus.loading:
              case LoadStatus.initial:
                return const Center(child: CircularProgressIndicator());
              case LoadStatus.error:
                return ErrorRetryView(
                  message: store.detailMessage ?? 'Gagal memuat produk.',
                  onRetry: () => store.loadDetail(widget.productId),
                );
              case LoadStatus.empty:
                return const EmptyView(title: 'Produk tidak ditemukan');
              case LoadStatus.success:
                final Product? product = store.detail;
                if (product == null) {
                  return const EmptyView(title: 'Produk tidak ditemukan');
                }
                return _body(product, theme);
            }
          },
        ),
      ),
    );
  }

  Widget _body(Product product, ThemeData theme) {
    final List<_ColorOption> colors = _colorOptions(product);
    if (_colorIndex >= colors.length) _colorIndex = 0;
    final _ColorOption? activeColor =
        colors.isEmpty ? null : colors[_colorIndex];
    final List<ProductVariant> variants =
        activeColor == null ? <ProductVariant>[] : _variantsForColor(product, activeColor);
    if (_selectedVariant != null &&
        !variants.any((ProductVariant v) => v.id == _selectedVariant!.id)) {
      _selectedVariant = null;
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _gallery(product),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  product.category.toUpperCase(),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: AppColors.inkMuted,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(height: 4),
                Text(product.name, style: theme.textTheme.headlineSmall),
                const SizedBox(height: 8),
                Text(
                  formatRupiah(product.price),
                  style: tabular(
                    theme.textTheme.headlineMedium!.copyWith(
                      color: AppColors.accent,
                    ),
                  ),
                ),
                if (product.compareAtPrice > product.price)
                  Text(
                    formatRupiah(product.compareAtPrice),
                    style: tabular(
                      theme.textTheme.bodyMedium!.copyWith(
                        decoration: TextDecoration.lineThrough,
                      ),
                    ),
                  ),
                const SizedBox(height: 24),
                Text('Warna: ${activeColor?.name ?? '-'}',
                    style: theme.textTheme.titleSmall),
                const SizedBox(height: 10),
                if (colors.isNotEmpty)
                  _ColorSwatchRow(
                    options: colors,
                    selectedIndex: _colorIndex,
                    onSelected: (int index) => setState(() {
                      _colorIndex = index;
                      _selectedVariant = null;
                    }),
                  ),
                const SizedBox(height: 24),
                Text('Ukuran', style: theme.textTheme.titleSmall),
                const SizedBox(height: 8),
                if (variants.isNotEmpty)
                  _SizeSelector(
                    variants: variants,
                    selectedId: _selectedVariant?.id,
                    onSelected: (ProductVariant variant) =>
                        setState(() => _selectedVariant = variant),
                  )
                else
                  Text(
                    'Tidak ada varian tersedia.',
                    style: theme.textTheme.bodyMedium,
                  ),
                if (_selectedVariant != null) ...<Widget>[
                  const SizedBox(height: 8),
                  Text(
                    _selectedVariant!.stock <= 3
                        ? 'Sisa ${_selectedVariant!.stock} potong — stok tipis.'
                        : 'Stok ${_selectedVariant!.stock} potong.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: _selectedVariant!.stock <= 3
                          ? AppColors.accent
                          : AppColors.inkMuted,
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                _AccordionSection(
                  title: 'Detail Bahan & Potongan',
                  initiallyExpanded: true,
                  child: Text(
                    product.description.isEmpty
                        ? 'Detail bahan belum tersedia.'
                        : product.description,
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
                const _AccordionSection(
                  title: 'Panduan Ukuran (cm)',
                  child: _SizeGuide(),
                ),
                const _AccordionSection(
                  title: 'Pengiriman & Tukar Ukuran',
                  child: Text(
                    'Pesanan dikirim setelah pembayaran dikonfirmasi. '
                    'Tukar ukuran dapat diajukan dalam 7 hari selama produk '
                    'masih dalam kondisi baru.',
                  ),
                ),
                const SizedBox(height: 24),
                Consumer<StoreProvider>(
                  builder: (BuildContext _, StoreProvider store, Widget? _) {
                    return ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: FilledButton.icon(
                        onPressed:
                            product.isSoldOut || store.isAddingToCart || variants.isEmpty
                                ? null
                                : () {
                                    if (!context.read<AuthProvider>().isAuthenticated) {
                                      widget.onRequireAuth();
                                      return;
                                    }
                                    _addToCart();
                                  },
                        icon: const Icon(Icons.shopping_bag_outlined),
                        label: Text(
                          store.isAddingToCart
                              ? 'Menyimpan...'
                              : product.isSoldOut
                                  ? 'Stok Habis'
                                  : 'Simpan ke Tas',
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _gallery(Product product) {
    final List<ProductImage> slides = product.gallery.isNotEmpty
        ? product.gallery
        : product.images
            .map((String url) => ProductImage(url: url, label: 'Produk'))
            .toList();
    if (slides.isEmpty) {
      return const SizedBox(
        height: 360,
        child: ColoredBox(color: AppColors.card),
      );
    }

    final int index = _pageIndex.clamp(0, slides.length - 1);
    return Column(
      children: <Widget>[
        SizedBox(
          height: 380,
          child: PageView.builder(
            controller: _pageController,
            onPageChanged: (int value) => setState(() => _pageIndex = value),
            itemCount: slides.length,
            itemBuilder: (BuildContext context, int position) {
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: CachedNetworkImage(
                    imageUrl: slides[position].url,
                    fit: BoxFit.cover,
                    memCacheWidth: 600,
                    memCacheHeight: 800,
                    placeholder: (BuildContext _, String _) =>
                        const ColoredBox(color: AppColors.card),
                    errorWidget: (BuildContext _, String _, Object _) =>
                        const Center(
                      child: Icon(Icons.broken_image_outlined,
                          color: AppColors.borderControl),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            for (int i = 0; i < slides.length; i++)
              Container(
                width: 7,
                height: 7,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i == index ? AppColors.accent : AppColors.borderHairline,
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          slides[index].label,
          style: const TextStyle(fontSize: 12, color: AppColors.inkMuted),
        ),
      ],
    );
  }
}

class _ColorOption {
  const _ColorOption({required this.name, required this.hex});

  final String name;
  final String hex;

  Color get color {
    final String cleaned = hex.replaceFirst('#', '');
    final int? value = int.tryParse('FF$cleaned', radix: 16);
    return value == null ? AppColors.borderControl : Color(value);
  }
}

class _ColorSwatchRow extends StatelessWidget {
  const _ColorSwatchRow({
    required this.options,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<_ColorOption> options;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Pilihan warna',
      child: Wrap(
        spacing: 10,
        children: <Widget>[
          for (int i = 0; i < options.length; i++)
            Semantics(
              label: options[i].name,
              selected: i == selectedIndex,
              child: GestureDetector(
                onTap: () => onSelected(i),
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: i == selectedIndex
                          ? AppColors.accent
                          : AppColors.borderHairline,
                      width: i == selectedIndex ? 2.5 : 1,
                    ),
                  ),
                  child: Center(
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: options[i].color,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Ukuran S–XXL sesuai stok riil dari server. Stok 0 tidak bisa dipilih.
class _SizeSelector extends StatelessWidget {
  const _SizeSelector({
    required this.variants,
    required this.selectedId,
    required this.onSelected,
  });

  final List<ProductVariant> variants;
  final String? selectedId;
  final ValueChanged<ProductVariant> onSelected;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Pilihan ukuran',
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: <Widget>[
          for (final ProductVariant variant in variants)
            SizedBox(
              width: 56,
              height: 44,
              child: OutlinedButton(
                onPressed: variant.isSoldOut ? null : () => onSelected(variant),
                style: OutlinedButton.styleFrom(
                  foregroundColor: selectedId == variant.id
                      ? Colors.white
                      : variant.isSoldOut
                          ? AppColors.inkMuted
                          : AppColors.inkPrimary,
                  backgroundColor: selectedId == variant.id
                      ? AppColors.accent
                      : Colors.transparent,
                  disabledForegroundColor: AppColors.inkMuted,
                  side: BorderSide(
                    color: selectedId == variant.id
                        ? AppColors.accent
                        : variant.stock > 0 && variant.stock <= 3
                            ? AppColors.accent
                            : AppColors.borderControl,
                  ),
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(56, 44),
                ),
                child: Text(
                  variant.size,
                  style: TextStyle(
                    decoration:
                        variant.isSoldOut ? TextDecoration.lineThrough : null,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AccordionSection extends StatefulWidget {
  const _AccordionSection({
    required this.title,
    required this.child,
    this.initiallyExpanded = false,
  });

  final String title;
  final Widget child;
  final bool initiallyExpanded;

  @override
  State<_AccordionSection> createState() => _AccordionSectionState();
}

class _AccordionSectionState extends State<_AccordionSection> {
  late bool _expanded = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Semantics(
          button: true,
          expanded: _expanded,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: InkWell(
              onTap: () => setState(() => _expanded = !_expanded),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        widget.title,
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                    AnimatedRotation(
                      turns: _expanded ? 0.5 : 0,
                      duration: const Duration(milliseconds: 200),
                      child: const Icon(
                        Icons.expand_more,
                        color: AppColors.inkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeInOut,
          alignment: Alignment.topCenter,
          child: _expanded
              ? Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: widget.child,
                )
              : const SizedBox(width: double.infinity),
        ),
        const Divider(height: 1),
      ],
    );
  }
}

class _SizeGuide extends StatelessWidget {
  const _SizeGuide();

  @override
  Widget build(BuildContext context) {
    const List<List<String>> rows = <List<String>>[
      <String>['S', '90', '72', '66'],
      <String>['M', '96', '78', '68'],
      <String>['L', '102', '84', '70'],
      <String>['XL', '108', '90', '72'],
      <String>['XXL', '114', '96', '74'],
    ];
    return Table(
      border: TableBorder.all(color: AppColors.borderHairline),
      children: <TableRow>[
        const TableRow(
          children: <Widget>[
            _Cell(text: 'Ukuran', bold: true),
            _Cell(text: 'Dada', bold: true),
            _Cell(text: 'Pinggang', bold: true),
            _Cell(text: 'Panjang', bold: true),
          ],
        ),
        for (final List<String> row in rows)
          TableRow(
            children: <Widget>[
              for (final String cell in row) _Cell(text: cell),
            ],
          ),
      ],
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({required this.text, this.bold = false});

  final String text;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 12,
          fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
        ),
      ),
    );
  }
}
