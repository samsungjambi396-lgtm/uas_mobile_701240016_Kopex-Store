import 'dart:math';

import 'package:material_ui/material_ui.dart';

/// Format harga Indonesia: `Rp 249.000`, tanpa dependency `intl`.
String formatRupiah(num amount) {
  final String digits = amount.round().toString().replaceAllMapped(
        RegExp(r'(\d{1,3})(?=(\d{3})+$)'),
        (Match match) => '${match[1]}.',
      );
  return 'Rp $digits';
}

/// Angka harga/ruang memakai tabular figures agar tidak bergeser.
TextStyle tabular(TextStyle style) => style.copyWith(
      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
    );

/// Sanitasi input pengguna sebelum validasi/pengiriman ke REST API.
String sanitizeInput(String? value) {
  if (value == null) return '';
  return value
      .replaceAll(RegExp(r'[\x00-\x1F\x7F]'), ' ')
      .replaceAll(RegExp(r'<[^>]*>'), '')
      .trim()
      .replaceAll(RegExp(r'\s+'), ' ');
}

const List<String> _months = <String>[
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

/// Format tanggal Indonesia tanpa dependency `intl`.
String formatDate(DateTime? date, {bool withTime = false}) {
  if (date == null) return '';
  final String d = date.day.toString().padLeft(2, '0');
  final String m = _months[date.month - 1];
  final String base = '$d $m ${date.year}';
  if (!withTime) return base;
  final String hh = date.hour.toString().padLeft(2, '0');
  final String mm = date.minute.toString().padLeft(2, '0');
  return '$base, $hh:$mm';
}

/// Kunci unik per percobaan checkout (proteksi double-submit sisi klien).
String newIdempotencyKey() {
  final int salt = Random().nextInt(1 << 32);
  return '${DateTime.now().microsecondsSinceEpoch}-$salt';
}

/// Validasi form lokal sebelum payload dikirim ke REST API.
/// Error 422 dari server tetap ditampilkan per field oleh layer provider.
abstract final class Validators {
  static String? required(String? value, {String label = 'Data'}) {
    if (value == null || value.trim().isEmpty) {
      return '$label wajib diisi.';
    }
    return null;
  }

  static String? email(String? value) {
    final String? emptyError = required(value, label: 'Email');
    if (emptyError != null) return emptyError;
    final bool valid = RegExp(
      r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
    ).hasMatch(value!.trim());
    return valid ? null : 'Format email tidak valid.';
  }

  static String? password(String? value) {
    final String? emptyError = required(value, label: 'Kata sandi');
    if (emptyError != null) return emptyError;
    return value!.length < 6 ? 'Kata sandi minimal 6 karakter.' : null;
  }

  static String? name(String? value) {
    final String? emptyError = required(value, label: 'Nama');
    if (emptyError != null) return emptyError;
    return value!.trim().length < 2 ? 'Nama terlalu pendek.' : null;
  }

  static String? whatsapp(String? value) {
    final String? emptyError = required(value, label: 'Nomor WhatsApp');
    if (emptyError != null) return emptyError;
    final String digits = value!.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 9 || digits.length > 15) {
      return 'Nomor WhatsApp tidak valid.';
    }
    if (!digits.startsWith('0') && !digits.startsWith('62')) {
      return 'Awali nomor dengan 0 atau 62.';
    }
    return null;
  }

  static String? address(String? value) {
    final String? emptyError = required(value, label: 'Alamat');
    if (emptyError != null) return emptyError;
    return value!.trim().length < 10 ? 'Alamat terlalu singkat.' : null;
  }
}
