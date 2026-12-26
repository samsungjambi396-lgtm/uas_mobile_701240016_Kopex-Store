# Screenshot Aplikasi KOPEX STORE

Minimal **5 layar utama** (PDF UAS hlm. 4 & form checklist). Simpan file PNG/JPG dengan nama berikut, lalu tampilkan di `README.md` dan Bab 4 laporan.

| File | Layar | Cara mengambil |
|---|---|---|
| `01-auth.png` | Auth (Masuk/Daftar) | Buka app saat belum login |
| `02-home.png` | Home | Tab Home, hero `KOPEX STORE` + lookbook + pilihan produk |
| `03-shop.png` | Shop | Tab Shop dengan kategori/grid produk + badge tas |
| `04-detail.png` | Detail Produk | Tap produk → galeri, warna/ukuran, accordion |
| `05-bag.png` | Tas Belanja | Tambah produk → buka tas → **tampilkan AlertDialog konfirmasi hapus** |
| `06-checkout.png` | Checkout / Order Success | Form penerima + metode bayar / kode `AUR-...` |
| `07-account.png` | Akun & Riwayat | Tab Akun + daftar pesanan beserta status |
| `08-admin.png` | Panel Admin (bonus) | Browser `http://localhost:8000/admin` atau URL tunnel `/admin` |

## Cara cepat mengambil dari HP yang terhubung via ADB
```cmd
"C:\Users\Bayunt\AppData\Local\Android\Sdk\platform-tools\adb.exe" shell screencap -p /sdcard/shot.png
"C:\Users\Bayunt\AppData\Local\Android\Sdk\platform-tools\adb.exe" pull /sdcard/shot.png screenshots\01-auth.png
```
Ulangi dengan nama file berbeda untuk tiap layar. Pastikan backend (`npm start`) menyala saat mengambil screenshot agar data & foto tampil.
