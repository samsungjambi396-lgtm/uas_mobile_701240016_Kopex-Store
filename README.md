# KOPEX STORE - Aplikasi Toko Fashion (Flutter + REST API)

Aplikasi mobile **KOPEX STORE** adalah etalase digital produk fashion basic wear yang menghubungkan katalog, favorit, keranjang, checkout, dan riwayat pesanan dalam satu sistem berbasis **REST API**.

- **Mata kuliah**: Pemrograman Mobile (SIF65005), 4 SKS, Semester V
- **Kelas**: 5A Sistem informasi
- **Nama**: Riyansyah sawalludin | **NIM**: 701240016
- **Dosen pengampu**: Ahmad Nasukha, S.Hum., M.S.I
- **Tema**: Toko online produk fashion lokal (katalog, detail, keranjang, checkout sederhana)

## Masalah yang Diselesaikan
UMKM/distro fashion lokal umumnya masih memakai katalog manual (chat/galeri) tanpa detail varian, keranjang, checkout, maupun pemantauan status pesanan. KOPEX STORE menyediakan etalase digital dengan katalog & filter, detail varian warna/ukuran sesuai stok server, favorit, keranjang dengan perhitungan subtotal/ongkir/total di server, checkout tervalidasi, dan riwayat pesanan.

## Fitur Utama
1. **Autentikasi**: register, login, logout, pemulihan sesi (`GET /auth/me`), Bearer token di `flutter_secure_storage`, respons `401` membersihkan sesi; validasi `422` per field.
2. **Home & Katalog (Shop)**: hero, lookbook, katalog produk, pencarian, kategori, filter ukuran/harga, urutan; state `loading` / `empty` / `error + Coba Lagi`.
3. **Detail Produk**: galeri geser `PageView`, pilihan warna & ukuran mengikuti stok server (stok 0 nonaktif), tombol simpan ke tas.
4. **Favorit**: toggle tersimpan di server (`POST /favorites/toggle`), daftar favorit, konsisten di Shop/Detail/Favorit.
5. **Tas Belanja (CRUD lengkap)**: tambah item, lihat keranjang, ubah qty (`PATCH`), hapus item dengan dialog konfirmasi (`DELETE`); subtotal/ongkir/total dari server.
6. **Checkout**: form penerima (nama, WhatsApp, alamat) + validasi lokal & `422`, metode bayar `QRIS` / `Transfer Bank` / `COD`, layar sukses menampilkan kode pesanan.
7. **Akun & Riwayat**: profil, daftar pesanan, detail pesanan + status, logout.
8. **Optimasi**: thumbnail gambar, `CachedNetworkImage` + batas decode memori, cache header gambar (`max-age=7d`), pagination produk.

## Screenshot
Screenshot aplikasi ada di folder `screenshots/`.

| Layar | File |
|---|---|
| Home | `screenshots/Screenshot_2026-12-26-14-13-23-918_com.example.kopex_store.jpg` |
| Shop / Katalog | `screenshots/Screenshot_2026-12-26-14-13-37-504_com.example.kopex_store.jpg` |
| Detail Produk | `screenshots/Screenshot_2026-12-26-14-14-09-707_com.example.kopex_store.jpg` |
| Tas Belanja | `screenshots/Screenshot_2026-12-26-14-14-22-275_com.example.kopex_store.jpg` |
| Checkout | `screenshots/Screenshot_2026-12-26-14-14-34-619_com.example.kopex_store.jpg` |
| Akun / Riwayat | `screenshots/Screenshot_2026-12-26-14-16-45-555_com.example.kopex_store.jpg` |

## Teknologi & Paket
- **Flutter** 3.x | **Dart** 3.x | **Material 3** (`material_ui`)
- **Paket**: `dio`, `provider`, `flutter_secure_storage`, `cached_network_image`, `material_ui`, `cupertino_icons`; dev: `flutter_test`, `flutter_lints`
- **Font lokal**: *Instrument Serif* (judul) & *Plus Jakarta Sans* (teks) via `assets/fonts/`
- **Backend** (`kopex_backend/`): Node.js (ESM), Express 5, `better-sqlite3`, `bcryptjs`, `jsonwebtoken`, `cors`, `dotenv`, `compression`; SQLite file.
- **Tanpa** Firebase, tanpa database lokal di Flutter, tanpa mock/hardcoded data di `lib/`.

## Struktur Folder
```text
lib/
  core/        api_client.dart, theme.dart, helpers.dart
  models.dart  model User/Product/Cart/Order + parsing JSON
  providers/   auth_provider.dart, store_provider.dart
  screens/     home, shop, product_detail, favorites, bag, checkout, profile
  widgets/     bottom_nav_bar, product_card, state_views
kopex_backend/ backend Express + SQLite + public/images + test
test/          unit & widget test Flutter
screenshots/   screenshot aplikasi
assets/fonts/  font lokal
```

## Cara Menjalankan

### 1. Backend
```cmd
cd kopex_backend
npm install
copy .env.example .env
npm run seed
npm start
```
API aktif di `http://localhost:8000/api/v1` (`/health` untuk cek).

### 2. Flutter
```cmd
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1
```
- Emulator Android: `http://10.0.2.2:8000/api/v1`
- HP fisik (satu Wi-Fi): `http://<IP-LAPTOP>:8000/api/v1`
- Jarak jauh / LTE: jalankan `cloudflared tunnel --url http://localhost:8000` lalu pakai URL `https://<id>.trycloudflare.com/api/v1`

### 3. Build APK Release
```cmd
flutter build apk --release --split-per-abi --dart-define=API_BASE_URL=https://<URL-API>/api/v1
```
Hasil: `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk` (dan `app-armeabi-v7a-release.apk`).

### 4. Verifikasi
```cmd
cd kopex_backend && npm test    :: 9 test backend
flutter analyze --no-pub        :: 0 issue
flutter test                    :: 39 test Flutter
```

## Akun Uji
| Peran | Email | Kata sandi |
|---|---|---|
| Customer | `aurel@kopex.id` | `rahasia123` |
| Admin | `admin@kopex.id` | `adminrahasia123` |

## Tautan Luaran
- **Repositori GitHub**: `[ISI TAUTAN]`
- **APK Release (GitHub Releases `v1.0.0`)**: `[ISI TAUTAN]`
- **Video Penjelasan**: `[ISI TAUTAN YouTube unlisted / Google Drive]`
- **Laporan PDF**: `Laporan_UAS_<NIM>_KopexStore.pdf`

## Kontrak API Ringkas (`/api/v1`)
Amplop respons: `{ "success": true/false, "message": "...", "data": ... }`; error `422` memuat `"errors": { field: [pesan] }`.

| Method | Path | Auth | Fungsi |
|---|---|---|---|
| POST/GET | `/auth/register`, `/auth/login`, `/auth/me`, `/auth/logout` | Sebagian | Autentikasi |
| GET | `/products`, `/products/:id` | - | Katalog + gallery + variants |
| GET/POST | `/favorites`, `/favorites/toggle` | Bearer | Favorit |
| GET/POST/PATCH/DELETE | `/cart`, `/cart/items`, `/cart/items/:id` | Bearer | Keranjang |
| POST/GET | `/orders`, `/orders/:id` | Bearer | Checkout & riwayat |

Perhitungan harga (subtotal/ongkir/total), pengecekan & pengurangan stok, serta transisi status dilakukan di server.

## Catatan Aset & AI
- Foto produk berasal dari aset proyek (`kopex_backend/public/images/kopex_store/`).
- Pemakaian AI: asisten AI (OpenCode) dipakai untuk membantu sebagian penulisan kode, refactor, optimasi, tes, dan dokumentasi. Seluruh kode ditinjau, diuji (`flutter analyze`, `flutter test`, `npm test`), dan diverifikasi langsung; mahasiswa memahami dan mampu menjelaskan setiap bagian kode yang dikumpulkan.
