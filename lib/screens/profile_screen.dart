import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/helpers.dart';
import '../core/theme.dart';
import '../models.dart';
import '../providers/auth_provider.dart';
import '../providers/store_provider.dart';
import '../widgets/state_views.dart';
import 'admin_products_screen.dart';

/// Tab Akun: form Masuk/Daftar untuk guest, profil & riwayat untuk user login.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.onOpenBag});

  final VoidCallback onOpenBag;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && context.read<AuthProvider>().isAuthenticated) {
        context.read<StoreProvider>().loadOrders();
      }
    });
  }

  Future<void> _showOrderDetail(String orderId) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (BuildContext _) => _OrderDetailSheet(orderId: orderId),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthProvider>(
      builder: (BuildContext context, AuthProvider auth, Widget? _) {
        if (!auth.isAuthenticated) {
          return const _AuthView();
        }
        return _AccountView(
          onOpenBag: widget.onOpenBag,
          onOrderTap: _showOrderDetail,
        );
      },
    );
  }
}

// ---- Form Masuk / Daftar -------------------------------------------------

class _AuthView extends StatefulWidget {
  const _AuthView();

  @override
  State<_AuthView> createState() => _AuthViewState();
}

class _AuthViewState extends State<_AuthView>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  final GlobalKey<FormState> _loginFormKey = GlobalKey<FormState>();
  final GlobalKey<FormState> _registerFormKey = GlobalKey<FormState>();

  final TextEditingController _loginEmail = TextEditingController();
  final TextEditingController _loginPassword = TextEditingController();
  final TextEditingController _registerName = TextEditingController();
  final TextEditingController _registerEmail = TextEditingController();
  final TextEditingController _registerPhone = TextEditingController();
  final TextEditingController _registerPassword = TextEditingController();
  final TextEditingController _registerConfirmation = TextEditingController();

  bool _loginObscure = true;
  bool _registerObscure = true;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    _loginEmail.dispose();
    _loginPassword.dispose();
    _registerName.dispose();
    _registerEmail.dispose();
    _registerPhone.dispose();
    _registerPassword.dispose();
    _registerConfirmation.dispose();
    super.dispose();
  }

  Future<void> _submitLogin(AuthProvider auth) async {
    FocusScope.of(context).unfocus();
    if (!_loginFormKey.currentState!.validate()) return;
    await auth.login(
      email: _loginEmail.text.trim(),
      password: _loginPassword.text,
    );
  }

  Future<void> _submitRegister(AuthProvider auth) async {
    FocusScope.of(context).unfocus();
    if (!_registerFormKey.currentState!.validate()) return;
    final bool ok = await auth.register(
      name: _registerName.text.trim(),
      email: _registerEmail.text.trim(),
      phone: _registerPhone.text.trim(),
      password: _registerPassword.text,
    );
    if (ok && mounted) {
      _tabs.animateTo(0);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Akun berhasil dibuat. Selamat datang!')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: Consumer<AuthProvider>(
          builder: (BuildContext context, AuthProvider auth, Widget? _) {
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    'KOPEX STORE',
                    style: theme.textTheme.displayMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Timeless Essentials',
                    style: theme.textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 32),
                  if (auth.message != null) ...<Widget>[
                    _MessageBanner(message: auth.message!),
                    const SizedBox(height: 16),
                  ],
                  TabBar(
                    controller: _tabs,
                    labelColor: AppColors.accent,
                    unselectedLabelColor: AppColors.inkMuted,
                    indicatorColor: AppColors.accent,
                    labelStyle: theme.textTheme.titleSmall,
                    tabs: const <Widget>[
                      Tab(text: 'Masuk'),
                      Tab(text: 'Daftar'),
                    ],
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 520,
                    child: TabBarView(
                      controller: _tabs,
                      children: <Widget>[
                        _buildLoginForm(auth),
                        _buildRegisterForm(auth),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildLoginForm(AuthProvider auth) {
    return Form(
      key: _loginFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _field(
            label: 'Email',
            controller: _loginEmail,
            errorKey: 'email',
            auth: auth,
            keyboardType: TextInputType.emailAddress,
            validator: Validators.email,
          ),
          const SizedBox(height: 16),
          _field(
            label: 'Kata sandi',
            controller: _loginPassword,
            errorKey: 'password',
            auth: auth,
            obscure: true,
            obscureToggle: () =>
                setState(() => _loginObscure = !_loginObscure),
            isObscured: _loginObscure,
            validator: Validators.password,
          ),
          const SizedBox(height: 28),
          _submitButton(
            label: 'Masuk',
            loading: auth.isLoading,
            onPressed: () => _submitLogin(auth),
          ),
        ],
      ),
    );
  }

  Widget _buildRegisterForm(AuthProvider auth) {
    return Form(
      key: _registerFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _field(
            label: 'Nama lengkap',
            controller: _registerName,
            errorKey: 'name',
            auth: auth,
            validator: Validators.name,
          ),
          const SizedBox(height: 16),
          _field(
            label: 'Email',
            controller: _registerEmail,
            errorKey: 'email',
            auth: auth,
            keyboardType: TextInputType.emailAddress,
            validator: Validators.email,
          ),
          const SizedBox(height: 16),
          _field(
            label: 'Nomor WhatsApp',
            controller: _registerPhone,
            errorKey: 'phone',
            auth: auth,
            keyboardType: TextInputType.phone,
            validator: Validators.whatsapp,
          ),
          const SizedBox(height: 16),
          _field(
            label: 'Kata sandi',
            controller: _registerPassword,
            errorKey: 'password',
            auth: auth,
            obscure: true,
            obscureToggle: () =>
                setState(() => _registerObscure = !_registerObscure),
            isObscured: _registerObscure,
            validator: Validators.password,
          ),
          const SizedBox(height: 16),
          _field(
            label: 'Ulangi kata sandi',
            controller: _registerConfirmation,
            errorKey: 'password_confirmation',
            auth: auth,
            obscure: true,
            isObscured: _registerObscure,
            obscureToggle: () =>
                setState(() => _registerObscure = !_registerObscure),
            textInputAction: TextInputAction.done,
            validator: (String? value) {
              final String? requiredError = Validators.required(
                value,
                label: 'Konfirmasi kata sandi',
              );
              if (requiredError != null) return requiredError;
              return value != _registerPassword.text
                  ? 'Kata sandi tidak sama.'
                  : null;
            },
          ),
          const SizedBox(height: 24),
          _submitButton(
            label: 'Buat Akun',
            loading: auth.isLoading,
            onPressed: () => _submitRegister(auth),
          ),
        ],
      ),
    );
  }

  Widget _field({
    required String label,
    required TextEditingController controller,
    required String errorKey,
    required AuthProvider auth,
    required String? Function(String?) validator,
    TextInputType keyboardType = TextInputType.text,
    TextInputAction textInputAction = TextInputAction.next,
    bool obscure = false,
    bool isObscured = false,
    VoidCallback? obscureToggle,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      obscureText: obscure && isObscured,
      validator: validator,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      decoration: InputDecoration(
        labelText: label,
        errorText: auth.fieldErrors[errorKey],
        suffixIcon: obscure && obscureToggle != null
            ? IconButton(
                onPressed: obscureToggle,
                tooltip: isObscured ? 'Tampilkan sandi' : 'Sembunyikan sandi',
                icon: Icon(
                  isObscured ? Icons.visibility_off : Icons.visibility,
                ),
              )
            : null,
      ),
    );
  }

  Widget _submitButton({
    required String label,
    required bool loading,
    required Future<void> Function() onPressed,
  }) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: FilledButton(
        onPressed: loading ? null : onPressed,
        child: loading
            ? const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : Text(label),
      ),
    );
  }
}

// ---- Profil & Riwayat Pesanan --------------------------------------------

class _AccountView extends StatefulWidget {
  const _AccountView({
    required this.onOpenBag,
    required this.onOrderTap,
  });

  final VoidCallback onOpenBag;
  final Future<void> Function(String orderId) onOrderTap;

  @override
  State<_AccountView> createState() => _AccountViewState();
}

class _AccountViewState extends State<_AccountView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<StoreProvider>().loadOrders();
    });
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Akun')),
      body: SafeArea(
        child: Consumer<AuthProvider>(
          builder: (BuildContext context, AuthProvider auth, Widget? _) {
            final StoreProvider store = context.watch<StoreProvider>();
            return RefreshIndicator(
              onRefresh: store.loadOrders,
              child: CustomScrollView(
                slivers: <Widget>[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                      child: _profileCard(auth.user, theme),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.shopping_bag_outlined),
                        title: const Text('Tas Belanja'),
                        subtitle: Text('${store.itemCount} item dalam tas'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: widget.onOpenBag,
                      ),
                    ),
                  ),
                  if (auth.user?.role == 'admin')
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
                        child: Card(
                          child: ListTile(
                            leading: const Icon(Icons.inventory_2_outlined),
                            title: const Text('Kelola Produk'),
                            subtitle: const Text('Tambah, edit, hapus produk'),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const AdminProductsScreen(),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
                      child: Text(
                        'Riwayat Pesanan',
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                  ),
                  _ordersSection(store, theme),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: OutlinedButton.icon(
                          onPressed: auth.isLoading
                              ? null
                              : () => auth.logout(),
                          icon: const Icon(Icons.logout_outlined),
                          label: const Text('Keluar'),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _profileCard(User? user, ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borderHairline),
      ),
      child: Row(
        children: <Widget>[
          CircleAvatar(
            radius: 26,
            backgroundColor: AppColors.navBar,
            child: Text(
              (user?.name ?? 'A').substring(0, 1).toUpperCase(),
              style: const TextStyle(color: Colors.white, fontSize: 20),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  user?.name ?? 'Pelanggan KOPEX STORE',
                  style: theme.textTheme.titleMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  user?.email ?? '',
                  style: theme.textTheme.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if ((user?.phone ?? '').isNotEmpty) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(
                    user!.phone,
                    style: theme.textTheme.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _ordersSection(StoreProvider store, ThemeData theme) {
    switch (store.orderStatus) {
      case LoadStatus.initial:
      case LoadStatus.loading:
        return const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: LoadingSkeleton(itemCount: 2),
          ),
        );
      case LoadStatus.error:
        return SliverToBoxAdapter(
          child: ErrorRetryView(
            message: store.orderMessage ?? 'Gagal memuat riwayat pesanan.',
            onRetry: store.loadOrders,
          ),
        );
      case LoadStatus.empty:
        return const SliverToBoxAdapter(
          child: EmptyView(
            title: 'Belum ada pesanan',
            message: 'Pesanan yang Anda buat akan muncul di sini.',
            icon: Icons.receipt_long_outlined,
          ),
        );
      case LoadStatus.success:
        return SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          sliver: SliverList.separated(
            itemCount: store.orders.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (BuildContext context, int index) {
              final Order order = store.orders[index];
              return _OrderCard(
                order: order,
                theme: theme,
                onTap: () => widget.onOrderTap(order.id),
              );
            },
          ),
        );
    }
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({
    required this.order,
    required this.theme,
    required this.onTap,
  });

  final Order order;
  final ThemeData theme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final String date = formatDate(order.createdAt);
    return Semantics(
      button: true,
      label: 'Pesanan ${order.orderCode}',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.borderHairline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      order.orderCode,
                      style: tabular(
                        theme.textTheme.titleSmall!.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  Text(
                    OrderStatusLabel.of(order.status),
                    style: theme.textTheme.labelSmall,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  Text(
                    <String>[
                      if (date.isNotEmpty) date,
                      '${order.items.length} item',
                      order.paymentMethod,
                    ].join(' · '),
                    style: theme.textTheme.bodySmall,
                  ),
                  const Spacer(),
                  Text(
                    formatRupiah(order.total),
                    style: tabular(
                      theme.textTheme.titleSmall!.copyWith(
                        color: AppColors.accent,
                      ),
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

// ---- Bottom sheet detail pesanan -----------------------------------------

class _OrderDetailSheet extends StatefulWidget {
  const _OrderDetailSheet({required this.orderId});

  final String orderId;

  @override
  State<_OrderDetailSheet> createState() => _OrderDetailSheetState();
}

class _OrderDetailSheetState extends State<_OrderDetailSheet> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<StoreProvider>().loadOrder(widget.orderId);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Consumer<StoreProvider>(
        builder: (BuildContext context, StoreProvider store, Widget? _) {
          Widget body;
          switch (store.orderDetailStatus) {
            case LoadStatus.initial:
            case LoadStatus.loading:
              body = const SingleChildScrollView(
                padding: EdgeInsets.all(16),
                child: LoadingSkeleton(),
              );
            case LoadStatus.error:
              body = ErrorRetryView(
                message: store.orderDetailMessage ?? 'Gagal memuat pesanan.',
                onRetry: () => store.loadOrder(widget.orderId),
              );
            case LoadStatus.empty:
              body = const EmptyView(title: 'Pesanan tidak ditemukan');
            case LoadStatus.success:
              final Order? order = store.orderDetail;
              body = order == null
                  ? const EmptyView(title: 'Pesanan tidak ditemukan')
                  : RefreshIndicator(
                      onRefresh: () => store.loadOrder(widget.orderId),
                      child: _orderDetailContent(order),
                    );
          }
          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.85,
            minChildSize: 0.5,
            maxChildSize: 0.95,
            builder: (BuildContext context, ScrollController controller) =>
                Column(
              children: <Widget>[
                const SizedBox(height: 12),
                const Text('Detail Pesanan', style: TextStyle(fontSize: 18)),
                const Divider(height: 16),
                Expanded(child: body),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _orderDetailContent(Order order) {
    final ThemeData theme = Theme.of(context);
    final String date = formatDate(order.createdAt, withTime: true);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.borderHairline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('Kode Pesanan', style: theme.textTheme.labelSmall),
                const SizedBox(height: 4),
                Text(
                  order.orderCode,
                  style: tabular(
                    theme.textTheme.titleLarge!.copyWith(
                      color: AppColors.accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    Chip(
                      label: Text(OrderStatusLabel.of(order.status)),
                      visualDensity: VisualDensity.compact,
                    ),
                    const Spacer(),
                    if (date.isNotEmpty)
                      Text(date, style: theme.textTheme.bodySmall),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Text('Item Pesanan', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final CartItem item in order.items) ...<Widget>[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(item.productName,
                            style: theme.textTheme.titleSmall),
                        if (item.color.isNotEmpty || item.size.isNotEmpty)
                          Text(
                            <String>[
                              if (item.color.isNotEmpty) item.color,
                              if (item.size.isNotEmpty) item.size,
                            ].join(' / '),
                            style: theme.textTheme.bodySmall,
                          ),
                        Text(
                          '${item.qty} × ${formatRupiah(item.unitPrice)}',
                          style: tabular(theme.textTheme.bodySmall!),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    formatRupiah(item.subtotal),
                    style: tabular(theme.textTheme.bodyMedium!),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
          ],
          const SizedBox(height: 20),
          Text('Penerima & Pembayaran', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(order.recipientName, style: theme.textTheme.bodyMedium),
          Text(order.recipientPhone, style: theme.textTheme.bodyMedium),
          const SizedBox(height: 6),
          Text(order.address, style: theme.textTheme.bodyMedium),
          const SizedBox(height: 8),
          Text(
            'Metode bayar: ${order.paymentMethod}',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 24),
          _PriceSummary(
            subtotal: order.subtotal,
            shippingCost: order.shippingCost,
            total: order.total,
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

class _MessageBanner extends StatelessWidget {
  const _MessageBanner({required this.message});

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
