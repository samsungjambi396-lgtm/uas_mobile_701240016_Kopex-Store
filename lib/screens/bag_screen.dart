import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/helpers.dart';
import '../core/theme.dart';
import '../models.dart';
import '../providers/store_provider.dart';
import '../widgets/state_views.dart';

class BagScreen extends StatefulWidget {
  const BagScreen({
    super.key,
    required this.onCheckout,
    required this.onOpenShop,
  });

  final VoidCallback onCheckout;
  final VoidCallback onOpenShop;

  @override
  State<BagScreen> createState() => _BagScreenState();
}

class _BagScreenState extends State<BagScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<StoreProvider>().loadCart();
    });
  }

  Future<void> _changeQty(StoreProvider store, CartItem item, int next) async {
    final bool ok = next < 1
        ? await store.removeFromCart(item.id)
        : await store.updateQty(itemId: item.id, qty: next);
    if (!mounted || !ok || store.cartMessage == null) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(store.cartMessage!)));
  }

  Future<void> _confirmRemove(StoreProvider store, CartItem item) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        final ThemeData dialogTheme = Theme.of(dialogContext);
        return AlertDialog(
          title: Text(
            'Hapus item dari tas?',
            style: dialogTheme.textTheme.titleLarge,
          ),
          content: Text(
            '"${item.productName}" akan dihapus dari tas belanja.',
            style: dialogTheme.textTheme.bodyMedium,
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Hapus'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;
    await _changeQty(store, item, 0);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tas Belanja')),
      body: SafeArea(
        child: Consumer<StoreProvider>(
          builder: (BuildContext context, StoreProvider store, Widget? _) {
            switch (store.cartStatus) {
              case LoadStatus.initial:
              case LoadStatus.loading:
                return const SingleChildScrollView(
                  padding: EdgeInsets.all(16),
                  child: LoadingSkeleton(),
                );
              case LoadStatus.error:
                return ErrorRetryView(
                  message: store.cartMessage ?? 'Gagal memuat tas.',
                  onRetry: store.loadCart,
                );
              case LoadStatus.empty:
                return EmptyView(
                  title: 'Tas masih kosong',
                  message: 'Temukan potongan favoritmu lalu simpan ke tas.',
                  icon: Icons.shopping_bag_outlined,
                  actionLabel: 'Jelajahi Katalog',
                  onAction: widget.onOpenShop,
                );
              case LoadStatus.success:
                return _content(store);
            }
          },
        ),
      ),
    );
  }

  Widget _content(StoreProvider store) {
    return Column(
      children: <Widget>[
        if (store.cartMessage != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: _ErrorBanner(message: store.cartMessage!),
          ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            itemCount: store.cartItems.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (BuildContext context, int index) =>
                _itemTile(store, store.cartItems[index]),
          ),
        ),
        DecoratedBox(
          decoration: const BoxDecoration(
            color: AppColors.card,
            border: Border(top: BorderSide(color: AppColors.borderHairline)),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                _PriceSummary(
                  subtotal: store.subtotal,
                  shippingCost: store.shippingCost,
                  total: store.total,
                ),
                const SizedBox(height: 16),
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: FilledButton(
                    onPressed: store.isMutatingCart ? null : widget.onCheckout,
                    child: Text(
                      store.isMutatingCart
                          ? 'Memperbarui tas...'
                          : 'Lanjut Checkout (${store.itemCount})',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _itemTile(StoreProvider store, CartItem item) {
    final ThemeData theme = Theme.of(context);
    final String variant = <String>[
      if (item.color.isNotEmpty) item.color,
      if (item.size.isNotEmpty) item.size,
    ].join(' / ');

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 72,
              height: 96,
              child: (item.thumbnailUrl ?? item.imageUrl) == null
                  ? const ColoredBox(color: AppColors.card)
                  : CachedNetworkImage(
                      imageUrl: (item.thumbnailUrl ?? item.imageUrl)!,
                      fit: BoxFit.cover,
                      memCacheWidth: 144,
                      memCacheHeight: 192,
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
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  item.productName,
                  style: theme.textTheme.titleSmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (variant.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(variant, style: theme.textTheme.bodySmall),
                ],
                const SizedBox(height: 6),
                Text(
                  formatRupiah(item.unitPrice),
                  style: tabular(theme.textTheme.bodyMedium!),
                ),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    _QtyButton(
                      icon: Icons.remove,
                      tooltip: item.qty == 1 ? 'Hapus item' : 'Kurangi jumlah',
                      onPressed: store.isMutatingCart
                          ? null
                          : () => item.qty == 1
                              ? _confirmRemove(store, item)
                              : _changeQty(store, item, item.qty - 1),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Text(
                        '${item.qty}',
                        style: tabular(theme.textTheme.titleSmall!),
                      ),
                    ),
                    _QtyButton(
                      icon: Icons.add,
                      tooltip: 'Tambah jumlah',
                      onPressed: store.isMutatingCart || item.qty >= 99
                          ? null
                          : () => _changeQty(store, item, item.qty + 1),
                    ),
                    const Spacer(),
                    Text(
                      formatRupiah(item.subtotal),
                      style: tabular(
                        theme.textTheme.titleSmall!.copyWith(
                          color: AppColors.accent,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      tooltip: 'Hapus item',
                      onPressed: store.isMutatingCart
                          ? null
                          : () => _confirmRemove(store, item),
                      icon: const Icon(
                        Icons.delete_outline,
                        color: AppColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QtyButton extends StatelessWidget {
  const _QtyButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: SizedBox(
        width: 44,
        height: 44,
        child: OutlinedButton(
          onPressed: onPressed,
          style: OutlinedButton.styleFrom(
            padding: EdgeInsets.zero,
            minimumSize: const Size(44, 44),
          ),
          child: Icon(icon, size: 18),
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: <Widget>[
          const Icon(Icons.error_outline, color: AppColors.error, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: AppColors.error, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

/// Ringkasan subtotal/ongkir/total hasil perhitungan server.
class _PriceSummary extends StatelessWidget {
  const _PriceSummary({
    required this.subtotal,
    required this.shippingCost,
    required this.total,
  });

  final int subtotal;
  final int shippingCost;
  final int total;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _row('Subtotal', formatRupiah(subtotal), theme),
        const SizedBox(height: 8),
        _row('Ongkir', formatRupiah(shippingCost), theme),
        const SizedBox(height: 12),
        const Divider(height: 1),
        const SizedBox(height: 12),
        _row('Total', formatRupiah(total), theme, emphasize: true),
      ],
    );
  }

  Widget _row(String label, String value, ThemeData theme,
      {bool emphasize = false}) {
    final TextStyle valueStyle = emphasize
        ? tabular(
            theme.textTheme.titleLarge!.copyWith(
              color: AppColors.accent,
              fontWeight: FontWeight.w700,
            ),
          )
        : tabular(theme.textTheme.bodyLarge!);
    return Row(
      children: <Widget>[
        Text(
          label,
          style: emphasize
              ? theme.textTheme.titleMedium
              : theme.textTheme.bodyMedium,
        ),
        const Spacer(),
        Text(value, style: valueStyle),
      ],
    );
  }
}
