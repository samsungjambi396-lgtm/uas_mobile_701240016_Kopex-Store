import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../core/helpers.dart';
import '../core/theme.dart';
import '../models.dart';
import '../providers/store_provider.dart';
import '../widgets/state_views.dart';

class AdminProductsScreen extends StatefulWidget {
  const AdminProductsScreen({super.key});

  @override
  State<AdminProductsScreen> createState() => _AdminProductsScreenState();
}

class _AdminProductsScreenState extends State<AdminProductsScreen> {
  late final ApiClient _api;
  List<Product> _items = <Product>[];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _api = context.read<StoreProvider>().api;
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final List<Product> items = ApiClient.parseProducts(await _api.adminFetchProducts());
      if (!mounted) return;
      setState(() { _items = items; _loading = false; });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() { _error = e.message; _loading = false; });
    } catch (_) {
      if (!mounted) return;
      setState(() { _error = 'Gagal memuat produk admin.'; _loading = false; });
    }
  }

  Future<void> _openForm([Product? product]) async {
    final bool? changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => AdminProductFormScreen(product: product)),
    );
    if (changed == true && mounted) {
      _load();
      context.read<StoreProvider>().loadProducts();
    }
  }

  Future<void> _delete(Product product) async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Hapus produk?'),
        content: Text('Produk "${product.name}" akan dihapus.'),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Hapus')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await _api.adminDeleteProduct(product.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Produk dihapus.')));
      _load();
      context.read<StoreProvider>().loadProducts();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kelola Produk'),
        actions: <Widget>[
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh), tooltip: 'Muat ulang'),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openForm(),
        child: const Icon(Icons.add),
      ),
      body: _loading
          ? const LoadingSkeleton()
          : _error != null
              ? ErrorRetryView(message: _error!, onRetry: _load)
              : _items.isEmpty
                  ? const EmptyView(title: 'Belum ada produk', message: 'Tambah produk pertama.')
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: _items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (BuildContext context, int i) {
                        final Product p = _items[i];
                        return Card(
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: AppColors.card,
                              backgroundImage: (p.thumbnailUrl ?? p.imageUrl) != null ? NetworkImage((p.thumbnailUrl ?? p.imageUrl)!) : null,
                              child: (p.thumbnailUrl ?? p.imageUrl) == null ? const Icon(Icons.image_outlined) : null,
                            ),
                            title: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                            subtitle: Text('${p.category} • ${formatRupiah(p.price)}'),
                            trailing: Wrap(spacing: 4, children: <Widget>[
                              IconButton(icon: const Icon(Icons.edit_outlined), onPressed: () => _openForm(p)),
                              IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _delete(p)),
                            ]),
                            onTap: () => _openForm(p),
                          ),
                        );
                      },
                    ),
    );
  }
}

class AdminProductFormScreen extends StatefulWidget {
  const AdminProductFormScreen({super.key, this.product});
  final Product? product;

  @override
  State<AdminProductFormScreen> createState() => _AdminProductFormScreenState();
}

class _AdminProductFormScreenState extends State<AdminProductFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _category = TextEditingController();
  final _description = TextEditingController();
  final _price = TextEditingController();
  final _compareAt = TextEditingController();
  final _color = TextEditingController(text: 'Hitam');
  final _colorHex = TextEditingController(text: '#141413');
  final _size = TextEditingController(text: 'M');
  final _stock = TextEditingController(text: '10');

  String? _imageUrl;
  bool _saving = false;
  bool _uploading = false;
  String? _error;

  bool get _isEdit => widget.product != null;

  @override
  void initState() {
    super.initState();
    final Product? p = widget.product;
    if (p != null) {
      _name.text = p.name;
      _category.text = p.category;
      _description.text = p.description;
      _price.text = p.price.toString();
      _compareAt.text = p.compareAtPrice > 0 ? p.compareAtPrice.toString() : '';
      _imageUrl = p.imageUrl;
      final ProductVariant? v = p.variants.isNotEmpty ? p.variants.first : null;
      if (v != null) {
        _color.text = v.color;
        _colorHex.text = v.colorHex.isEmpty ? '#141413' : v.colorHex;
        _size.text = v.size;
        _stock.text = v.stock.toString();
      }
    }
  }

  @override
  void dispose() {
    _name.dispose(); _category.dispose(); _description.dispose(); _price.dispose();
    _compareAt.dispose(); _color.dispose(); _colorHex.dispose(); _size.dispose(); _stock.dispose();
    super.dispose();
  }

  Future<void> _pickAndUpload() async {
    final ImagePicker picker = ImagePicker();
    final XFile? file = await picker.pickImage(source: ImageSource.gallery, imageQuality: 85, maxWidth: 1600);
    if (file == null || !mounted) return;
    setState(() { _uploading = true; _error = null; });
    try {
      final String url = await context.read<StoreProvider>().api.adminUploadImage(file.path);
      if (!mounted) return;
      setState(() { _imageUrl = url; _uploading = false; });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() { _error = e.message; _uploading = false; });
    } catch (_) {
      if (!mounted) return;
      setState(() { _error = 'Gagal upload gambar.'; _uploading = false; });
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_imageUrl == null || _imageUrl!.isEmpty) {
      setState(() => _error = 'Pilih gambar produk dulu.');
      return;
    }
    setState(() { _saving = true; _error = null; });
    final Map<String, dynamic> body = <String, dynamic>{
      'name': _name.text.trim(),
      'category': _category.text.trim(),
      'description': _description.text.trim(),
      'price': int.tryParse(_price.text.trim()) ?? 0,
      'compare_at_price': int.tryParse(_compareAt.text.trim()) ?? 0,
      'images': <Map<String, dynamic>>[
        <String, dynamic>{'url': _imageUrl, 'view_type': 'model'}
      ],
      'variants': <Map<String, dynamic>>[
        <String, dynamic>{
          'color': _color.text.trim(),
          'color_hex': _colorHex.text.trim(),
          'size': _size.text.trim(),
          'stock': int.tryParse(_stock.text.trim()) ?? 0,
          'price': int.tryParse(_price.text.trim()) ?? 0,
        }
      ],
    };
    try {
      final api = context.read<StoreProvider>().api;
      if (_isEdit) {
        await api.adminUpdateProduct(widget.product!.id, body);
      } else {
        await api.adminCreateProduct(body);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_isEdit ? 'Produk diperbarui.' : 'Produk ditambahkan.')));
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() { _error = e.message; _saving = false; });
    } catch (_) {
      if (!mounted) return;
      setState(() { _error = 'Gagal menyimpan produk.'; _saving = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Edit Produk' : 'Tambah Produk')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: <Widget>[
              if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(_error!, style: TextStyle(color: theme.colorScheme.error))),
              TextFormField(controller: _name, decoration: const InputDecoration(labelText: 'Nama produk'), validator: (v) => (v == null || v.trim().length < 2) ? 'Nama minimal 2 karakter.' : null),
              const SizedBox(height: 12),
              TextFormField(controller: _category, decoration: const InputDecoration(labelText: 'Kategori (Kaos/Kemeja/Hoodie/Celana)'), validator: (v) => (v == null || v.trim().isEmpty) ? 'Kategori wajib diisi.' : null),
              const SizedBox(height: 12),
              TextFormField(controller: _description, decoration: const InputDecoration(labelText: 'Deskripsi'), maxLines: 3),
              const SizedBox(height: 12),
              TextFormField(controller: _price, decoration: const InputDecoration(labelText: 'Harga (angka)'), keyboardType: TextInputType.number, validator: (v) => (int.tryParse((v ?? '').trim()) ?? 0) <= 0 ? 'Harga tidak valid.' : null),
              const SizedBox(height: 12),
              TextFormField(controller: _compareAt, decoration: const InputDecoration(labelText: 'Harga coret (opsional)'), keyboardType: TextInputType.number),
              const SizedBox(height: 16),
              Text('Gambar Produk', style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              if (_imageUrl != null && _imageUrl!.isNotEmpty)
                ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.network(_imageUrl!.startsWith('http') ? _imageUrl! : '${ApiConfig.baseUrl.replaceAll('/api/v1', '')}$_imageUrl', height: 180, fit: BoxFit.cover)),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _uploading ? null : _pickAndUpload,
                icon: _uploading ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.upload_file),
                label: Text(_uploading ? 'Mengupload...' : 'Pilih Gambar dari Galeri'),
              ),
              const SizedBox(height: 16),
              Text('Varian Utama', style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              TextFormField(controller: _color, decoration: const InputDecoration(labelText: 'Warna')),
              const SizedBox(height: 12),
              TextFormField(controller: _colorHex, decoration: const InputDecoration(labelText: 'Kode warna hex (#141413)')),
              const SizedBox(height: 12),
              TextFormField(controller: _size, decoration: const InputDecoration(labelText: 'Ukuran (S/M/L/XL)')),
              const SizedBox(height: 12),
              TextFormField(controller: _stock, decoration: const InputDecoration(labelText: 'Stok'), keyboardType: TextInputType.number),
              const SizedBox(height: 24),
              FilledButton(onPressed: _saving ? null : _save, child: Text(_saving ? 'Menyimpan...' : (_isEdit ? 'Simpan Perubahan' : 'Tambah Produk'))),
            ],
          ),
        ),
      ),
    );
  }
}
