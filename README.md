# KOPEX STORE — Aplikasi E-Commerce Distro (Flutter + REST API)

Aplikasi mobile **KOPEX STORE** adalah etalase digital untuk distro/UMKM produk fashion yang menghubungkan katalog, favorit, keranjang, checkout, riwayat pesanan, dan pengelolaan status pesanan oleh admin dalam satu sistem berbasis **REST API**.

- **Mata kuliah**: Pemrograman Mobile (SIF65005), 4 SKS, Semester V
- **Kelas**: `[ISI KELAS: SI 5A / 5B / 5C / 5D]`
- **Nama**: `[ISI NAMA LENGKAP]` · **NIM**: `[ISI NIM]`
- **Dosen pengampu**: Ahmad Nasukha, S.Hum., M.S.I
- **Tema**: Toko online produk distro (katalog, detail, keranjang, checkout sederhana)

## Masalah yang Diselesaikan
UMKM/distro fashion lokal umumnya masih memakai katalog manual (chat/buku catatan) tanpa stok real-time, keranjang, checkout, maupun pemantauan status pesanan. KOPEX STORE menyediakan etalase digital dengan katalog & filter, detail varian warna/ukuran sesuai stok server, favorit, keranjang dengan perhitungan subtotal/ongkir/total di server, checkout tervalidasi, riwayat pesanan, serta **panel admin** untuk mengubah status pesanan (`diproses → dikemas → dikirim → selesai` / `dibatalkan` dengan pengembalian stok).

## Fitur Utama
1. **Autentikasi**: register, login, logout, pemulihan sesi otomatis (`GET /auth/me`), Bearer JWT di `flutter_secure_storage`, `401` otomatis menghapus token & kembali ke login; validasi `422` per field.
2. **Home & Katalog (Shop)**: hero, lookbook, 20 produk, pencarian debounce 300 ms, kategori, filter ukuran/harga, urutan; state `loading` / `empty` / `error + Coba Lagi`.
3. **Detail Produk**: galeri geser `PageView` (`Model`, `Flat-Lay`, `Bahan`), pilihan warna & ukuran mengikuti stok riil server (stok 0 nonaktif), accordion bahan/ukuran/pengiriman, tombol **Simpan ke Tas**.
4. **Favorit**: toggle tersimpan di server (`POST /favorites/toggle`), daftar `GET /favorites`, konsisten di Shop/Detail/Favorit.
5. **Tas Belanja (CRUD lengkap)**: tambah, lihat, ubah qty (`PATCH`), **hapus dengan dialog konfirmasi** (`DELETE`); subtotal/ongkir/total selalu dari server.
6. **Checkout**: form penerima (nama, WhatsApp, alamat) + validasi lokal & `422`, metode bayar `QRIS` / `Transfer Bank` / `COD`, `POST /orders`, layar sukses menampilkan `order_code`.
7. **Akun & Riwayat**: profil, daftar `GET /orders`, detail `GET /orders/{id}`, refresh status, logout.
8. **Panel Admin (web)**: login akun admin yang sama, filter & pencarian pesanan, ubah status dengan transisi tervalidasi, pembatalan otomatis mengembalikan stok.

## Screenshot
Simpan minimal 5 screenshot di folder `screenshots/` dan tampilkan di sini:

| Layar | File |
|---|---|
| Auth (Masuk/Daftar) | `screenshots/01-auth.png` |
| Home | `screenshots/02-home.png` |
| Shop + Filter | `screenshots/03-shop.png` |
| Detail Produk | `screenshots/04-detail.png` |
| Tas Belanja + Konfirmasi Hapus | `screenshots/05-bag.png` |
| Checkout / Order Success | `screenshots/06-checkout.png` |
| Akun / Riwayat Pesanan | `screenshots/07-account.png` |
| Panel Admin (tambahan) | `screenshots/08-admin.png` |

<!--
![Auth](screenshots/01-auth.png)
![Home](screenshots/02-home.png)
![Shop](screenshots/03-shop.png)
![Detail](screenshots/04-detail.png)
![Tas](screenshots/05-bag.png)
-->

## Teknologi & Paket
- **Flutter** 3.50.2 · **Dart** 3.14.2 · **Material 3** (import langsung `package:material_ui/material_ui.dart`).
- **pub.dev**: `dio ^5.11.1`, `provider ^6.1.6`, `flutter_secure_storage ^11.2.0`, `cached_network_image ^4.1.2`, `google_fonts ^9.0.0`, `intl ^0.20.3`, `material_ui ^1.14.0`, `cupertino_icons ^1.0.8`; dev: `flutter_test`, `flutter_lints ^6.0.0`.
- **Font**: *Instrument Serif* (judul/wordmark) & *Plus Jakarta Sans* (teks) melalui `google_fonts`.
- **Backend** (`../kopex_backend`): Node.js ≥ 22.5 (modul bawaan `node:sqlite`), Express 5, `bcryptjs`, `jsonwebtoken`, `cors`, `dotenv`; SQLite file `data/kopex_store.sqlite`.
- **Tanpa** Firebase, tanpa database lokal di Flutter, tanpa mock/hardcoded data di `lib/`.

## Struktur Folder
```
lib/
  core/        config, network (api_client, api_exception), storage, theme, utils
  models/      user_model, product_model, product_variant_model, cart_item_model, order_model
  repositories/ auth, product, favorite, cart, order  (satu-satunya pemanggil ApiClient)
  providers/   auth, product, favorite, cart, order    (state + notifyListeners)
  screens/     auth, home, shop, product_detail, favorites, bag, checkout,
               order_success, account, order_detail
  widgets/     bottom_nav_bar, product_card, cart_action_button, price_summary,
               color_swatch_row, size_selector, accordion_section, state_views
test/          unit test repository/provider + widget test (60 test)
assets/        sumber 41 foto JPG produk & banner (disalin backend saat seed)
```

## Cara Menjalankan

### 1. Backend
```cmd
cd "D:\project flutter\kopex_backend"
npm install
copy .env.example .env
npm run seed
npm start
```
API aktif di `http://localhost:8000/api/v1` (`/health` untuk cek). Panel admin: `http://localhost:8000/admin`.

### 2. Flutter
```cmd
cd "D:\project flutter\kopex_store"
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1
```
- Emulator Android: `http://10.0.2.2:8000/api/v1`
- HP fisik (satu Wi-Fi): `http://<IP-LAPTOP>:8000/api/v1`
- Jarak jauh / LTE: jalankan `cloudflared tunnel --url http://localhost:8000` lalu pakai URL `https://<id>.trycloudflare.com/api/v1`

### 3. Build APK Release
```cmd
flutter build apk --release --dart-define=API_BASE_URL=https://<URL-API>/api/v1
```
Hasil: `build/app/outputs/flutter-apk/app-release.apk`.

### 4. Verifikasi
```cmd
npm test          :: 9 test backend
flutter analyze   :: 0 error
flutter test      :: 60 test Flutter
```

## Akun Uji
| Peran | Email | Kata sandi |
|---|---|---|
| Customer | `aurel@kopex.id` | `rahasia123` |
| Admin | `admin@kopex.id` | `adminrahasia123` |

*(Sandi juga tercantum di laporan PDF; jangan dikirim melalui Google Formulir.)*

## Tautan Luaran
- **Repositori GitHub**: `[ISI TAUTAN: https://github.com/<user>/uas-mobile-<NIM>-kopex-store]`
- **APK Release (GitHub Releases `v1.0.0`)**: `[ISI TAUTAN]`
- **Video Penjelasan (8–12 menit)**: `[ISI TAUTAN YouTube unlisted / Google Drive]`
- **Laporan PDF**: `Laporan_UAS_<NIM>_KopexStore.pdf`

## Kontrak API Ringkas (`/api/v1`)
Amplop respons selalu `{ "success": true/false, "message": "...", "data": ... }`; error `422` memuat `"errors": { field: [pesan] }`.

| Method | Path | Auth | Fungsi |
|---|---|---|---|
| POST/GET | `/auth/register`, `/auth/login`, `/auth/me`, `/auth/logout` | Bearer sebagian | Autentikasi |
| GET | `/products`, `/products/:id` | – | Katalog + `gallery` + `variants` |
| GET/POST | `/favorites`, `/favorites/toggle` | Bearer | Favorit |
| GET/POST/PATCH/DELETE | `/cart`, `/cart/items`, `/cart/items/:id` | Bearer | Keranjang + hitungan server |
| POST/GET | `/orders`, `/orders/:id` | Bearer | Checkout & riwayat |
| GET/PATCH | `/admin/orders`, `/admin/orders/:id/status` | Admin | Kelola status pesanan |

Semua perhitungan harga (subtotal, ongkir flat Rp 15.000 / gratis ≥ Rp 500.000, total), pengecekan & pengurangan stok, serta transisi status dilakukan **di server**.

## Sumber Aset & Catatan Pemakaian AI
- **Foto produk (41 JPG)** berasal dari folder `assets/` milik proyek ini (20 pasang `model` + `flat`, 864×1152, dan 1 banner 1344×756). Tidak ada gambar dari internet pihak ketiga.
- **Ikon aplikasi**: monogram "K" buatan sendiri dengan palet warna tema (`#141413`, `#8B3A2B`).
- **Paket & dokumentasi**: pub.dev (`dio`, `provider`, `flutter_secure_storage`, `cached_network_image`, `google_fonts`, `intl`, `material_ui`), dokumentasi resmi Flutter & Dart, Node.js `node:sqlite`, Express, Cloudflare Tunnel.
- **Pemakaian AI**: asisten AI (OpenCode / Claude) dipakai untuk membantu menulis sebagian kode Flutter, backend, tes, dan dokumentasi. Seluruh kode telah ditinjau, diuji (`flutter analyze`, `flutter test`, `npm test`), dan diverifikasi langsung di HP Android fisik oleh mahasiswa; mahasiswa memahami dan mampu menjelaskan setiap bagian kode yang dikumpulkan. Rincian tercantum di Lampiran laporan PDF.
