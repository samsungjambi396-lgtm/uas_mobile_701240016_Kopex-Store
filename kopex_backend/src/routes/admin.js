import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { spawnSync } from 'node:child_process';

import multer from 'multer';
import { Router } from 'express';

import { db } from '../db.js';
import { auth } from '../middleware/auth.js';
import { admin } from '../middleware/admin.js';
import { mapOrder } from './orders.js';
import { mapProduct } from './products.js';
import { HttpError, asyncHandler, ok } from '../utils/http.js';

const router = Router();
router.use(auth, admin);

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const uploadDir = path.join(__dirname, '..', '..', 'public', 'images', 'kopex_store', 'uploads');
const uploadThumbDir = path.join(__dirname, '..', '..', 'public', 'images', 'kopex_store', 'thumbs', 'uploads');
fs.mkdirSync(uploadDir, { recursive: true });
fs.mkdirSync(uploadThumbDir, { recursive: true });

function makeThumb(fileName) {
  const src = path.join(uploadDir, fileName);
  const dst = path.join(uploadThumbDir, fileName);
  const script = `
from PIL import Image, ImageOps
import sys, os
src, dst = sys.argv[1], sys.argv[2]
img = Image.open(src).convert('RGB')
img = ImageOps.fit(img, (432, 576), Image.Resampling.LANCZOS, centering=(0.5, 0.2))
ext = os.path.splitext(dst)[1].lower()
if ext in ('.jpg', '.jpeg'):
    img.save(dst, 'JPEG', quality=82, optimize=True)
elif ext == '.webp':
    img.save(dst, 'WEBP', quality=82)
else:
    img.save(dst, 'PNG', optimize=True)
`;
  const r = spawnSync('python', ['-c', script, src, dst], { encoding: 'utf8' });
  return r.status === 0;
}

const storage = multer.diskStorage({
  destination: (_req, _file, cb) => cb(null, uploadDir),
  filename: (_req, file, cb) => {
    const ext = path.extname(file.originalname || '').toLowerCase() || '.jpg';
    const safe = ['.jpg', '.jpeg', '.png', '.webp'].includes(ext) ? ext : '.jpg';
    cb(null, `${Date.now()}-${Math.random().toString(36).slice(2, 10)}${safe}`);
  },
});

const upload = multer({
  storage,
  limits: { fileSize: 5 * 1024 * 1024 },
  fileFilter: (_req, file, cb) => {
    if (/^image\/(jpeg|png|webp)$/.test(file.mimetype)) return cb(null, true);
    cb(new HttpError(422, 'Validasi gagal.', { image: ['File harus gambar jpg/png/webp.'] }));
  },
});

export const ORDER_STATUSES = [
  'diproses',
  'dikemas',
  'dikirim',
  'selesai',
  'dibatalkan',
];

const ALLOWED_TRANSITIONS = {
  diproses: ['dikemas', 'dibatalkan'],
  dikemas: ['dikirim', 'dibatalkan'],
  dikirim: ['selesai'],
  selesai: [],
  dibatalkan: [],
};

const orderStatement = db.prepare(`
  SELECT o.*, u.name AS customer_name, u.email AS customer_email
  FROM orders o JOIN users u ON u.id = o.user_id
  WHERE o.id = ?
`);

// ---- Upload gambar ---------------------------------------------------------
router.post('/uploads', (req, res) => {
  const handler = upload.fields([{ name: 'images', maxCount: 3 }, { name: 'image', maxCount: 1 }]);
  handler(req, res, (err) => {
    if (err) {
      if (err instanceof HttpError) return res.status(err.status).json({ success: false, message: err.message, errors: err.errors });
      if (err.code === 'LIMIT_FILE_SIZE') return res.status(422).json({ success: false, message: 'Validasi gagal.', errors: { image: ['Ukuran gambar maksimal 5MB.'] } });
      if (err.code === 'LIMIT_UNEXPECTED_FILE') return res.status(422).json({ success: false, message: 'Validasi gagal.', errors: { image: ['Maksimal 3 gambar.'] } });
      return res.status(400).json({ success: false, message: err.message || 'Upload gagal.' });
    }
    const files = [
      ...((req.files?.images) || []),
      ...((req.files?.image) || []),
    ];
    if (files.length === 0) return res.status(422).json({ success: false, message: 'Validasi gagal.', errors: { image: ['Gambar wajib dipilih.'] } });

    const items = files.map((file) => {
      const thumbOk = makeThumb(file.filename);
      const url = `/images/kopex_store/uploads/${file.filename}`;
      const thumbnail_url = thumbOk ? `/images/kopex_store/thumbs/uploads/${file.filename}` : url;
      return { url, thumbnail_url };
    });

    return ok(res, { url: items[0].url, thumbnail_url: items[0].thumbnail_url, items }, 'Gambar berhasil diupload.', 201);
  });
});

// ---- Produk admin CRUD -----------------------------------------------------
function slugify(value) {
  return String(value || '')
    .toLowerCase()
    .trim()
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '')
    .slice(0, 60) || 'produk';
}

function asInt(value) {
  const n = Number(value);
  return Number.isFinite(n) ? Math.trunc(n) : NaN;
}

function validateProduct(body) {
  const errors = {};
  const name = typeof body.name === 'string' ? body.name.trim() : '';
  const category = typeof body.category === 'string' ? body.category.trim() : '';
  const description = typeof body.description === 'string' ? body.description.trim() : '';
  const price = asInt(body.price);
  const compareAt = body.compare_at_price === undefined || body.compare_at_price === null || body.compare_at_price === ''
    ? 0 : asInt(body.compare_at_price);

  if (name.length < 2) errors.name = ['Nama produk minimal 2 karakter.'];
  if (!category) errors.category = ['Kategori wajib diisi.'];
  if (!Number.isFinite(price) || price <= 0) errors.price = ['Harga harus lebih dari 0.'];
  if (!Number.isFinite(compareAt) || compareAt < 0) errors.compare_at_price = ['Harga coret tidak valid.'];

  const imagesIn = Array.isArray(body.images) ? body.images : [];
  const images = imagesIn
    .map((img, i) => ({
      url: typeof img?.url === 'string' ? img.url.trim() : '',
      view_type: typeof img?.view_type === 'string' && img.view_type ? img.view_type : (i === 0 ? 'model' : 'flat'),
      position: i,
    }))
    .filter((img) => img.url);
  if (images.length === 0) errors.images = ['Minimal 1 gambar produk.'];

  const variantsIn = Array.isArray(body.variants) ? body.variants : [];
  const variants = variantsIn.map((v) => ({
    color: typeof v?.color === 'string' ? v.color.trim() : '',
    color_hex: typeof v?.color_hex === 'string' && v.color_hex.trim() ? v.color_hex.trim() : '#141413',
    size: typeof v?.size === 'string' ? v.size.trim() : '',
    stock: asInt(v?.stock),
    price: asInt(v?.price ?? price),
  }));
  if (variants.length === 0) errors.variants = ['Minimal 1 varian produk.'];
  variants.forEach((v, i) => {
    if (!v.color) errors[`variants.${i}.color`] = ['Warna wajib diisi.'];
    if (!v.size) errors[`variants.${i}.size`] = ['Ukuran wajib diisi.'];
    if (!Number.isFinite(v.stock) || v.stock < 0) errors[`variants.${i}.stock`] = ['Stok tidak valid.'];
    if (!Number.isFinite(v.price) || v.price <= 0) errors[`variants.${i}.price`] = ['Harga varian tidak valid.'];
  });

  if (Object.keys(errors).length > 0) throw new HttpError(422, 'Validasi gagal.', errors);
  return { name, category, description, price, compare_at_price: compareAt, images, variants };
}

router.get('/products', (_req, res) => {
  const rows = db.prepare('SELECT * FROM products ORDER BY id DESC').all();
  ok(res, rows.map((row) => mapProduct(row, _req)));
});

router.post('/products', (req, res) => {
  const data = validateProduct(req.body ?? {});
  db.exec('BEGIN IMMEDIATE');
  try {
    const slug = `${slugify(data.name)}-${Date.now().toString().slice(-5)}`;
    const result = db.prepare(`
      INSERT INTO products (name, slug, category, description, price, compare_at_price)
      VALUES (?, ?, ?, ?, ?, ?)
    `).run(data.name, slug, data.category, data.description, data.price, data.compare_at_price);
    const id = Number(result.lastInsertRowid);
    const imgStmt = db.prepare('INSERT INTO product_images (product_id, url, view_type, position) VALUES (?, ?, ?, ?)');
    const varStmt = db.prepare('INSERT INTO product_variants (product_id, color, color_hex, size, stock, price) VALUES (?, ?, ?, ?, ?, ?)');
    for (const img of data.images) imgStmt.run(id, img.url, img.view_type, img.position);
    for (const v of data.variants) varStmt.run(id, v.color, v.color_hex, v.size, v.stock, v.price);
    const row = db.prepare('SELECT * FROM products WHERE id = ?').get(id);
    db.exec('COMMIT');
    ok(res, mapProduct(row, req), 'Produk berhasil ditambahkan.', 201);
  } catch (error) {
    db.exec('ROLLBACK');
    throw error;
  }
});

router.patch('/products/:id', (req, res) => {
  const id = Number(req.params.id);
  const existing = db.prepare('SELECT * FROM products WHERE id = ?').get(id);
  if (!existing) throw new HttpError(404, 'Produk tidak ditemukan.');
  const data = validateProduct(req.body ?? {});
  db.exec('BEGIN IMMEDIATE');
  try {
    db.prepare(`
      UPDATE products SET name=?, category=?, description=?, price=?, compare_at_price=? WHERE id=?
    `).run(data.name, data.category, data.description, data.price, data.compare_at_price, id);
    db.prepare('DELETE FROM product_images WHERE product_id = ?').run(id);
    db.prepare('DELETE FROM product_variants WHERE product_id = ?').run(id);
    const imgStmt = db.prepare('INSERT INTO product_images (product_id, url, view_type, position) VALUES (?, ?, ?, ?)');
    const varStmt = db.prepare('INSERT INTO product_variants (product_id, color, color_hex, size, stock, price) VALUES (?, ?, ?, ?, ?, ?)');
    for (const img of data.images) imgStmt.run(id, img.url, img.view_type, img.position);
    for (const v of data.variants) varStmt.run(id, v.color, v.color_hex, v.size, v.stock, v.price);
    const row = db.prepare('SELECT * FROM products WHERE id = ?').get(id);
    db.exec('COMMIT');
    ok(res, mapProduct(row, req), 'Produk berhasil diperbarui.');
  } catch (error) {
    db.exec('ROLLBACK');
    throw error;
  }
});

router.delete('/products/:id', (req, res) => {
  const id = Number(req.params.id);
  const existing = db.prepare('SELECT * FROM products WHERE id = ?').get(id);
  if (!existing) throw new HttpError(404, 'Produk tidak ditemukan.');
  const used = db.prepare(`
    SELECT COUNT(*) as n FROM order_items oi
    JOIN product_variants pv ON pv.id = oi.product_variant_id
    WHERE pv.product_id = ?
  `).get(id);
  if ((used?.n ?? 0) > 0) {
    throw new HttpError(409, 'Produk tidak bisa dihapus karena sudah pernah dipesan.');
  }
  db.exec('BEGIN IMMEDIATE');
  try {
    db.prepare('DELETE FROM cart_items WHERE product_variant_id IN (SELECT id FROM product_variants WHERE product_id = ?)').run(id);
    db.prepare('DELETE FROM favorites WHERE product_id = ?').run(id);
    db.prepare('DELETE FROM product_variants WHERE product_id = ?').run(id);
    db.prepare('DELETE FROM product_images WHERE product_id = ?').run(id);
    db.prepare('DELETE FROM products WHERE id = ?').run(id);
    db.exec('COMMIT');
  } catch (error) {
    db.exec('ROLLBACK');
    throw error;
  }
  ok(res, null, 'Produk berhasil dihapus.');
});

// ---- Orders admin (existing) ----------------------------------------------
router.get('/orders', (req, res) => {
  const status = typeof req.query.status === 'string' ? req.query.status : '';
  const q = typeof req.query.q === 'string' ? req.query.q.trim().toLowerCase() : '';
  const clauses = [];
  const params = [];

  if (status && status !== 'semua') {
    if (!ORDER_STATUSES.includes(status)) {
      throw new HttpError(422, 'Filter status tidak dikenal.', {
        status: ['Status tidak valid.'],
      });
    }
    clauses.push('o.status = ?');
    params.push(status);
  }
  if (q) {
    clauses.push(`(
      LOWER(o.order_code) LIKE ? OR
      LOWER(o.recipient_name) LIKE ? OR
      LOWER(u.email) LIKE ?
    )`);
    const pattern = `%${q}%`;
    params.push(pattern, pattern, pattern);
  }

  const where = clauses.length > 0 ? `WHERE ${clauses.join(' AND ')}` : '';
  const rows = db
    .prepare(`
      SELECT o.*, u.name AS customer_name, u.email AS customer_email
      FROM orders o JOIN users u ON u.id = o.user_id
      ${where}
      ORDER BY o.id DESC
    `)
    .all(...params);

  return ok(
    res,
    rows.map((row) => ({
      ...mapOrder(row, req),
      customer_name: row.customer_name,
      customer_email: row.customer_email,
    })),
  );
});

router.get('/orders/:id', (req, res) => {
  const row = orderStatement.get(Number(req.params.id));
  if (!row) throw new HttpError(404, 'Pesanan tidak ditemukan.');
  return ok(res, {
    ...mapOrder(row, req),
    customer_name: row.customer_name,
    customer_email: row.customer_email,
  });
});

router.patch('/orders/:id/status', (req, res) => {
  const status = req.body?.status;
  if (!ORDER_STATUSES.includes(status)) {
    throw new HttpError(422, 'Status tidak valid.', {
      status: [`Status harus salah satu dari: ${ORDER_STATUSES.join(', ')}.`],
    });
  }

  db.exec('BEGIN IMMEDIATE');
  try {
    const row = orderStatement.get(Number(req.params.id));
    if (!row) throw new HttpError(404, 'Pesanan tidak ditemukan.');

    const allowed = ALLOWED_TRANSITIONS[row.status] ?? [];
    if (!allowed.includes(status)) {
      throw new HttpError(422, 'Transisi status tidak valid.', {
        status: [
          `Dari "${row.status}" hanya bisa ke: ${allowed.length > 0 ? allowed.join(', ') : 'tidak ada'}.`,
        ],
      });
    }

    if (status === 'dibatalkan') {
      const items = db
        .prepare('SELECT product_variant_id, qty FROM order_items WHERE order_id = ?')
        .all(row.id);
      const restore = db.prepare(
        'UPDATE product_variants SET stock = stock + ? WHERE id = ?',
      );
      for (const item of items) {
        restore.run(item.qty, item.product_variant_id);
      }
    }

    db.prepare(
      "UPDATE orders SET status = ?, updated_at = datetime('now') WHERE id = ?",
    ).run(status, row.id);
    db.exec('COMMIT');

    const updated = orderStatement.get(row.id);
    return ok(res, {
      ...mapOrder(updated, req),
      customer_name: updated.customer_name,
      customer_email: updated.customer_email,
    });
  } catch (error) {
    db.exec('ROLLBACK');
    throw error;
  }
});

export default router;
