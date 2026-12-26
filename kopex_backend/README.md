# KOPEX STORE REST API (Node.js + SQLite)

Backend untuk aplikasi Flutter KOPEX STORE. Semua data dan perhitungan berada di server; Flutter hanya mengonsumsi JSON.

## Menjalankan

Butuh **Node.js ≥ 22.5** (memakai modul bawaan `node:sqlite`, tanpa native build).

```bash
npm install
cp .env.example .env      # Windows: copy .env.example .env
npm run seed              # buat schema + 20 produk + user demo
npm run dev               # http://localhost:8000/api/v1
```

Akun demo:
- Customer: `aurel@kopex.id` / `rahasia123`
- Admin: `admin@kopex.id` / `adminrahasia123` (panel web: `http://localhost:8000/admin`)

Base URL untuk Flutter:
- Emulator Android: `http://10.0.2.2:8000/api/v1`
- HP fisik (hotspot/LAN): `http://IP-LAPTOP:8000/api/v1` (server listen di `0.0.0.0`)
- Release/HTTPS: pakai tunnel (ngrok/cloudflared)

```bash
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1
```

## Format respons

```json
{ "success": true, "message": "OK", "data": {} }
```

Error validasi:

```json
{
  "success": false,
  "message": "Validasi gagal.",
  "errors": { "email": ["Email sudah terdaftar."] }
}
```

Status: `401` token invalid/expired, `403` akses ditolak, `404` tidak ditemukan, `422` validasi, `5xx` server error.

## Endpoint (`/api/v1`)

| Method | Path | Auth | Keterangan |
| --- | --- | --- | --- |
| POST | `/auth/register` | – | Daftar + token JWT |
| POST | `/auth/login` | – | Login + token JWT |
| POST | `/auth/logout` | Bearer | Logout (token dihapus di client) |
| GET | `/auth/me` | Bearer | Data user |
| GET | `/products` | – | `category`, `q`, `size`, `max_price`, `sort` |
| GET | `/products/:id` | – | Detail + `gallery`, `variants` |
| GET | `/favorites` | Bearer | Produk favorit |
| POST | `/favorites/toggle` | Bearer | Body: `product_id` |
| GET | `/cart` | Bearer | Item + subtotal/ongkir/total |
| POST | `/cart/items` | Bearer | Body: `product_variant_id`, `qty` |
| PATCH | `/cart/items/:id` | Bearer | Body: `qty` |
| DELETE | `/cart/items/:id` | Bearer | Hapus item |
| POST | `/orders` | Bearer | Checkout |
| GET | `/orders` | Bearer | Riwayat pesanan |
| GET | `/orders/:id` | Bearer | Detail pesanan |
| GET | `/admin/orders` | Admin | Semua pesanan (`status`, `q`) |
| GET | `/admin/orders/:id` | Admin | Detail pesanan + data customer |
| PATCH | `/admin/orders/:id/status` | Admin | Body: `status`, transisi tervalidasi |
| GET | `/health` | – | Health check |

## Aturan server

- JWT Bearer, kedaluwarsa 7 hari.
- Ongkir flat `Rp 15.000`, gratis jika subtotal ≥ `Rp 500.000`.
- `POST /orders` **mengabaikan** angka total dari client: subtotal/ongkir/total dihitung ulang di server, stok dicek, stok dikurangi, keranjang dikosongkan.
- Gambar produk disajikan lokal di `/images/kopex_store/...` (JPG dari `kopex_store/assets`, disalin saat `npm run seed`).
- Role admin disimpan di `users.role` dan dibaca dari DB di setiap request; customer selalu mendapat `403` di `/api/v1/admin/*`.
- Alur status: `diproses → dikemas → dikirim → selesai`, atau `dibatalkan` dari `diproses`/`dikemas` (stok otomatis dikembalikan).
- Satu produk (`Kaos Oversized Logo`) sengaja stoknya `0` untuk menguji varian disabled.

## Tes

```bash
npm test
```

Smoke test mencakup register/login/me, 401, filter produk, favorit, keranjang, 422 stok, checkout end-to-end, dan otorisasi + transisi status admin.
