import bcrypt from 'bcryptjs';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

import { db } from './db.js';

const here = path.dirname(fileURLToPath(import.meta.url));
const imageDir = path.join(here, '..', 'public', 'images');
const kopexStoreImageDir = path.join(imageDir, 'kopex_store');
const sourceAssetDir = path.join(here, '..', '..', 'kopex_store', 'assets');

const categoryFolders = {
  Kaos: 'kaos',
  Kemeja: 'kemeja',
  Hoodie: 'hoodie',
  Celana: 'celana',
};

const products = [
  ['Kaos Timeless Essentials', 'Kaos', 249000],
  ['Kaos Heavyweight Cotton', 'Kaos', 289000],
  ['Kaos Ribbed Basic', 'Kaos', 219000],
  ['Kaos Oversized Logo', 'Kaos', 269000],
  ['Kaos Stripe Minimal', 'Kaos', 239000],
  ['Kemeja Oxford Natural', 'Kemeja', 359000],
  ['Kemeja Linen Cream', 'Kemeja', 389000],
  ['Kemeja Denim Light', 'Kemeja', 379000],
  ['Kemeja Flanel Rust', 'Kemeja', 349000],
  ['Kemeja Poplin White', 'Kemeja', 329000],
  ['Hoodie Essential Grey', 'Hoodie', 449000],
  ['Hoodie Heavy Fleece', 'Hoodie', 499000],
  ['Hoodie Zip Navy', 'Hoodie', 469000],
  ['Hoodie Embroidered', 'Hoodie', 519000],
  ['Hoodie Lightweight', 'Hoodie', 399000],
  ['Celana Chino Khaki', 'Celana', 329000],
  ['Celana Cargo Olive', 'Celana', 369000],
  ['Celana Wide Leg Black', 'Celana', 349000],
  ['Celana Denim Straight', 'Celana', 399000],
  ['Celana Jogger Grey', 'Celana', 319000],
];

const categoryStyle = {
  Kaos: [
    ['Hitam', '#141413'],
    ['Cream', '#E8E2D5'],
  ],
  Kemeja: [
    ['Navy', '#2B3A54'],
    ['Putih', '#FAFAF8'],
  ],
  Hoodie: [
    ['Abu', '#6E6E68'],
    ['Hitam', '#141413'],
  ],
  Celana: [
    ['Khaki', '#8B7B5A'],
    ['Hitam', '#141413'],
  ],
};

const sizes = ['S', 'M', 'L', 'XL', 'XXL'];
const views = [
  ['model', 'model'],
  ['flatlay', 'flat'],
  ['fabric', 'flat'],
];

function slugify(text) {
  return text.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '');
}

// Salin asset JPG dari folder `kopex_store/assets` ke `public/images/kopex_store`.
/// Backend tetap mandiri: setelah disalin, API melayani file dari foldernya sendiri.
function syncAssets() {
  fs.mkdirSync(kopexStoreImageDir, { recursive: true });

  if (fs.existsSync(sourceAssetDir)) {
    for (const folder of ['banner', ...Object.values(categoryFolders)]) {
      const from = path.join(sourceAssetDir, folder);
      const to = path.join(kopexStoreImageDir, folder);
      if (!fs.existsSync(from)) continue;
      fs.mkdirSync(to, { recursive: true });
      for (const file of fs.readdirSync(from)) {
        if (!file.toLowerCase().endsWith('.jpg')) continue;
        fs.copyFileSync(path.join(from, file), path.join(to, file));
      }
    }
  }

  // Hapus SVG generasi lama yang dibuat seed sebelumnya.
  for (const file of fs.readdirSync(imageDir)) {
    if (file.toLowerCase().endsWith('.svg')) {
      fs.unlinkSync(path.join(imageDir, file));
    }
  }

  const modelAsset = path.join(
    kopexStoreImageDir,
    'kaos',
    '01-kaos-timeless-essentials-model.jpg',
  );
  if (!fs.existsSync(modelAsset)) {
    throw new Error(
      `Asset produk tidak ditemukan di ${modelAsset}. Salin folder kopex_store/assets terlebih dahulu.`,
    );
  }
}

export function seed() {
  syncAssets();

  db.exec('BEGIN IMMEDIATE');
  try {
    for (const table of [
      'order_items',
      'orders',
      'cart_items',
      'favorites',
      'product_variants',
      'product_images',
      'products',
      'users',
    ]) {
      db.prepare(`DELETE FROM ${table}`).run();
    }
    db.exec('DELETE FROM sqlite_sequence');

    const hash = bcrypt.hashSync('rahasia123', 10);
    db.prepare(
      'INSERT INTO users (name, email, password_hash, phone) VALUES (?, ?, ?, ?)',
    ).run('Aurel User', 'aurel@kopex.id', hash, '081234567890');

    const adminHash = bcrypt.hashSync('adminrahasia123', 10);
    db.prepare(
      'INSERT INTO users (name, email, password_hash, phone, role) VALUES (?, ?, ?, ?, ?)',
    ).run('Aurel Admin', 'admin@kopex.id', adminHash, '081234567890', 'admin');

    const insertProduct = db.prepare(`
      INSERT INTO products (name, slug, category, description, price, compare_at_price)
      VALUES (?, ?, ?, ?, ?, ?)
    `);
    const insertImage = db.prepare(`
      INSERT INTO product_images (product_id, url, view_type, position)
      VALUES (?, ?, ?, ?)
    `);
    const insertVariant = db.prepare(`
      INSERT INTO product_variants (product_id, color, color_hex, size, stock, price)
      VALUES (?, ?, ?, ?, ?, ?)
    `);

    products.forEach(([name, category, price], productIndex) => {
      const slug = slugify(name);
      const number = String(productIndex + 1).padStart(2, '0');
      const folder = categoryFolders[category];
      const product = insertProduct.run(
        name,
        slug,
        category,
        `${name} — potongan timeless dari KOPEX STORE. Bahan nyaman untuk pemakaian harian.`,
        price,
        productIndex % 3 === 0 ? price + 30000 : 0,
      );
      const productId = Number(product.lastInsertRowid);
      const colors = categoryStyle[category];

      views.forEach(([view, suffix], viewIndex) => {
        const file = `${number}-${slug}-${suffix}.jpg`;
        insertImage.run(
          productId,
          `/images/kopex_store/${folder}/${file}`,
          view,
          viewIndex,
        );
      });

      colors.forEach(([color, colorHex], colorIndex) => {
        sizes.forEach((size, sizeIndex) => {
          const slot = productIndex * 13 + colorIndex * 5 + sizeIndex;
          // Satu produk sengaja habis agar UI bisa diuji (stock == 0).
          const stock = productIndex === 3 || slot % 13 === 0
            ? 0
            : (slot % 9) + 1;
          insertVariant.run(productId, color, colorHex, size, stock, price);
        });
      });
    });

    db.exec('COMMIT');
  } catch (error) {
    db.exec('ROLLBACK');
    throw error;
  }
}

const invokedDirectly =
  process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url);
if (invokedDirectly) {
  seed();
  console.log(
    'Seed selesai: 20 produk, user demo (aurel@kopex.id / rahasia123), admin (admin@kopex.id / adminrahasia123).',
  );
}
