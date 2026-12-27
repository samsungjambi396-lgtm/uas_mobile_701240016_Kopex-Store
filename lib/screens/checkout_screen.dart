import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/helpers.dart';
import '../core/theme.dart';
import '../models.dart';
import '../providers/auth_provider.dart';
import '../providers/store_provider.dart';
import '../widgets/state_views.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({
    super.key,
    required this.onViewOrders,
    required this.onHome,
    required this.onOpenBag,
  });

  final VoidCallback onViewOrders;
  final VoidCallback onHome;
  final VoidCallback onOpenBag;

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  static const List<String> _paymentMethods = <String>[
    'QRIS',
    'Transfer Bank',
    'COD',
  ];

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _name = TextEditingController();
  final TextEditingController _phone = TextEditingController();
  final TextEditingController _address = TextEditingController();

  String _paymentMethod = _paymentMethods.first;

  @override
  void initState() {
    super.initState();
    final AuthProvider auth = context.read<AuthProvider>();
    _name.text = auth.user?.name ?? '';
    _phone.text = auth.user?.phone ?? '';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final StoreProvider store = context.read<StoreProvider>();
      if (store.cartStatus == LoadStatus.initial ||
          store.cartStatus == LoadStatus.error) {
        store.loadCart();
      }
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _address.dispose();
    super.dispose();
  }

  Future<void> _confirmPayment(StoreProvider store) async {
    if (_paymentMethod == 'QRIS' || _paymentMethod == 'Transfer Bank') {
      final bool? confirmed = await showDialog<bool>(
        context: context,
        builder: (BuildContext dialogContext) {
          final ThemeData dialogTheme = Theme.of(dialogContext);
          return AlertDialog(
            title: Text('Instruksi Pembayaran',
                style: dialogTheme.textTheme.titleLarge),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Mode simulasi pembayaran',
                  style: dialogTheme.textTheme.labelSmall?.copyWith(
                    color: AppColors.inkMuted,
                  ),
                ),
                const SizedBox(height: 12),
                if (_paymentMethod == 'QRIS')
                  const Text(
                    'Tampilkan kode QR contoh ke kasir atau scan menggunakan '
                    'aplikasi pembayaran. Tidak ada transaksi nyata yang diproses.',
                  )
                else
                  const Text(
                    'Transfer ke rekening contoh 0000-0000-0000 a.n. KOPEX STORE. '
                    'Tidak ada transaksi nyata yang diproses.',
                  ),
              ],
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('Konfirmasi Pembayaran (Simulasi)'),
              ),
            ],
          );
        },
      );
      if (confirmed != true || !mounted) return;
    }
    await _submit(store);
  }

  Future<void> _submit(StoreProvider store) async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final Order? order = await store.createOrder(
      recipientName: _name.text.trim(),
      recipientPhone: _phone.text.trim(),
      address: _address.text.trim(),
      paymentMethod: _paymentMethod,
    );
    if (!mounted || order == null) return;
    await context.read<AuthProvider>().syncPhone(_phone.text.trim());

    store.clearCart();
    await _showOrderSuccess(order);
  }

  Future<void> _showOrderSuccess(Order order) async {
    final ThemeData theme = Theme.of(context);
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) => PopScope<void>(
        canPop: false,
        child: AlertDialog(
          title: const Text('Pesanan Berhasil'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const CircleAvatar(
                  radius: 32,
                  backgroundColor: AppColors.accent,
                  child: Icon(Icons.check_rounded, color: Colors.white, size: 36),
                ),
                const SizedBox(height: 16),
                Text(
                  'Terima kasih!',
                  style: theme.textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  'Pesananmu berhasil dibuat dan akan segera diproses.',
                  style: theme.textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.card,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.borderHairline),
                  ),
                  child: Column(
                    children: <Widget>[
                      Text(
                        'Kode Pesanan',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: AppColors.inkMuted,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        order.orderCode,
                        style: tabular(
                          theme.textTheme.titleLarge!.copyWith(
                            color: AppColors.accent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      const Divider(height: 1),
                      const SizedBox(height: 10),
                      Row(
                        children: <Widget>[
                          const Text('Metode Bayar'),
                          const Spacer(),
                          Text(order.paymentMethod),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: <Widget>[
                          const Text('Total'),
                          const Spacer(),
                          Text(
                            formatRupiah(order.total),
                            style: tabular(
                              theme.textTheme.titleMedium!.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: <Widget>[
            OutlinedButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                widget.onHome();
              },
              child: const Text('Kembali ke Home'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                widget.onViewOrders();
              },
              child: const Text('Lihat Riwayat'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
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
                  message: 'Tambahkan produk terlebih dahulu sebelum checkout.',
                  icon: Icons.shopping_bag_outlined,
                  actionLabel: 'Kembali ke Tas',
                  onAction: widget.onOpenBag,
                );
              case LoadStatus.success:
                return _content(store, theme);
            }
          },
        ),
      ),
    );
  }

  Widget _content(StoreProvider store, ThemeData theme) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text('Data Penerima', style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            if (_bannerMessage(store) != null) ...<Widget>[
              _ErrorBanner(message: _bannerMessage(store)!),
              const SizedBox(height: 12),
            ],
            TextFormField(
              controller: _name,
              validator: Validators.name,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              decoration: InputDecoration(
                labelText: 'Nama penerima',
                errorText: store.orderFieldErrors['recipient_name'],
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              validator: Validators.whatsapp,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              decoration: InputDecoration(
                labelText: 'Nomor WhatsApp',
                hintText: '0812...',
                errorText: store.orderFieldErrors['recipient_phone'],
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _address,
              keyboardType: TextInputType.multiline,
              maxLines: 3,
              validator: Validators.address,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              decoration: InputDecoration(
                labelText: 'Alamat lengkap',
                alignLabelWithHint: true,
                errorText: store.orderFieldErrors['address'],
              ),
            ),
            const SizedBox(height: 24),
            Text('Metode Pembayaran', style: theme.textTheme.titleMedium),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: <Widget>[
                for (final String method in _paymentMethods)
                  ChoiceChip(
                    label: Text(method),
                    selected: _paymentMethod == method,
                    onSelected: store.isSubmittingOrder
                        ? null
                        : (bool _) => setState(() => _paymentMethod = method),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Mode simulasi pembayaran',
              style: theme.textTheme.bodySmall,
            ),
            if (store.orderFieldErrors['payment_method'] != null) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                store.orderFieldErrors['payment_method']!,
                style: const TextStyle(color: AppColors.error, fontSize: 12),
              ),
            ],
            const SizedBox(height: 24),
            Text('Ringkasan Pesanan', style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            _PriceSummary(
              subtotal: store.subtotal,
              shippingCost: store.shippingCost,
              total: store.total,
            ),
            const SizedBox(height: 24),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: FilledButton(
                onPressed: store.isSubmittingOrder
                    ? null
                    : () => _confirmPayment(store),
                child: Text(
                  store.isSubmittingOrder
                      ? 'Membuat pesanan...'
                      : 'Buat Pesanan',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String? _bannerMessage(StoreProvider store) {
    final String? cartError = store.orderFieldErrors['cart'];
    if (cartError != null) return cartError;
    final bool hasFieldError = store.orderFieldErrors.keys.any(
      (String key) => key.startsWith('stock_'),
    );
    if (hasFieldError || store.orderMessage != null) {
      final String stockDetail = store.orderFieldErrors.entries
          .where((MapEntry<String, String> entry) =>
              entry.key.startsWith('stock_'))
          .map((MapEntry<String, String> entry) => entry.value)
          .join(' ');
      return <String>[
        if (store.orderMessage != null) store.orderMessage!,
        if (stockDetail.isNotEmpty) stockDetail,
      ].join(' ');
    }
    return null;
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
