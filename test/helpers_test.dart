import 'package:flutter_test/flutter_test.dart';
import 'package:kopex_store/core/helpers.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('formatRupiah Indonesia tanpa desimal', () {
    expect(formatRupiah(249000), 'Rp 249.000');
    expect(formatRupiah(1500000), 'Rp 1.500.000');
    expect(formatRupiah(0), 'Rp 0');
  });

  test('tabular menambahkan FontFeature.tabularFigures', () {
    final TextStyle styled = tabular(const TextStyle(fontSize: 14));
    expect(
      styled.fontFeatures,
      <FontFeature>[const FontFeature.tabularFigures()],
    );
  });

  test('formatDate tanpa intl', () {
    expect(formatDate(DateTime(2026, 12, 25)), '25 Des 2026');
    expect(formatDate(DateTime(2026, 12, 25, 9, 5), withTime: true),
        '25 Des 2026, 09:05');
    expect(formatDate(null), '');
  });

  test('sanitizeInput membersihkan tag HTML dan spasi berlebih', () {
    expect(sanitizeInput('  <script>  Budi   Santoso </script> '), 'Budi Santoso');
    expect(sanitizeInput(null), '');
  });

  test('newIdempotencyKey menghasilkan kunci unik', () {
    expect(newIdempotencyKey(), isNot(newIdempotencyKey()));
  });

  test('email wajib diisi dan berformat benar', () {
    expect(Validators.email(null), 'Email wajib diisi.');
    expect(Validators.email('bukan-email'), 'Format email tidak valid.');
    expect(Validators.email(' user@kopexstore.id '), isNull);
  });

  test('kata sandi minimal enam karakter', () {
    expect(Validators.password('12345'), 'Kata sandi minimal 6 karakter.');
    expect(Validators.password('rahasia123'), isNull);
  });

  test('nomor WhatsApp menerima format 08 dan 62', () {
    expect(Validators.whatsapp('081234567890'), isNull);
    expect(Validators.whatsapp('+62 812-3456-7890'), isNull);
    expect(Validators.whatsapp('12345'), isNotNull);
  });

  test('alamat terlalu singkat ditolak', () {
    expect(Validators.address('Jl. A'), isNotNull);
    expect(Validators.address('Jl. Melati No. 12, Bandung'), isNull);
  });
}
