import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

import { Router } from 'express';

import { db } from '../db.js';
import { HttpError, ok } from '../utils/http.js';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const publicImagesDir = path.join(__dirname, '..', '..', 'public', 'images');

const router = Router();

const imageStatement = db.prepare(
  'SELECT url, view_type FROM product_images WHERE product_id = ? ORDER BY position',
);
const variantStatement = db.prepare(`
  SELECT id, product_id, color, color_hex, size, stock, price
  FROM product_variants WHERE product_id = ? ORDER BY id
`);

const labels = {
  model: 'Model',
  flatlay: 'Flat-Lay',
  fabric: 'Bahan',
};

export function absoluteUrl(req, url) {
  if (/^https?:\/\//i.test(url)) return url;
  return `${req.protocol}://${req.get('host')}${url.startsWith('/') ? '' : '/'}${url}`;
}

/** URL thumbnail 432x576 untuk kartu katalog; null bila path bukan aset KOPEX. */
export function thumbnailUrl(url) {
  if (!url) return null;
  const text = String(url);
  if (!text.includes('/images/kopex_store/')) return text;
  const thumb = text.replace('/images/kopex_store/', '/images/kopex_store/thumbs/');
  // Uploads: pakai thumb jika sudah ada, kalau belum fallback ke gambar asli.
  if (text.includes('/images/kopex_store/uploads/')) {
    const rel = thumb.split('/images/')[1];
    if (rel) {
      const disk = path.join(publicImagesDir, rel.replaceAll('/', path.sep));
      if (!fs.existsSync(disk)) return text;
    }
  }
  return thumb;
}

export function mapProduct(row, req, isFavorite = false) {
  const images = imageStatement
    .all(row.id)
    .map((image) => ({
      url: absoluteUrl(req, image.url),
      thumbnail_url: thumbnailUrl(absoluteUrl(req, image.url)),
      label: labels[image.view_type] ?? 'Produk',
      view_type: image.view_type,
    }));

  return {
    id: row.id,
    name: row.name,
    slug: row.slug,
    category: row.category,
    description: row.description,
    price: row.price,
    compare_at_price: row.compare_at_price,
    images: images.map((image) => image.url),
    thumbnail_url: images.length === 0 ? null : images[0].thumbnail_url,
    gallery: images,
    variants: variantStatement.all(row.id),
    is_favorite: isFavorite,
  };
}

router.get('/', (req, res) => {
  const { category, q, size, max_price, sort, page, limit } = req.query;
  const clauses = [];
  const params = [];

  if (category) {
    clauses.push('LOWER(category) = LOWER(?)');
    params.push(String(category));
  }
  if (q) {
    clauses.push('(LOWER(name) LIKE ? OR LOWER(description) LIKE ?)');
    const pattern = `%${String(q).toLowerCase()}%`;
    params.push(pattern, pattern);
  }
  if (size) {
    clauses.push(`EXISTS (
      SELECT 1 FROM product_variants pv
      WHERE pv.product_id = products.id AND UPPER(pv.size) = UPPER(?) AND pv.stock > 0
    )`);
    params.push(String(size));
  }
  if (max_price) {
    const value = Number(max_price);
    if (!Number.isNaN(value)) {
      clauses.push('price <= ?');
      params.push(value);
    }
  }

  const orders = {
    price_asc: 'price ASC, id ASC',
    price_desc: 'price DESC, id DESC',
    name: 'name ASC',
    oldest: 'id ASC',
  };
  const orderBy = orders[sort] ?? 'id DESC';
  const where = clauses.length > 0 ? `WHERE ${clauses.join(' AND ')}` : '';
  const base = `FROM products ${where}`;

  // Backward compat: tanpa page -> balas list penuh seperti sebelumnya.
  if (page === undefined) {
    const rows = db.prepare(`SELECT * ${base} ORDER BY ${orderBy}`).all(...params);
    return ok(res, rows.map((row) => mapProduct(row, req)));
  }

  const pageNum = Math.max(1, Number.parseInt(String(page), 10) || 1);
  const limitNum = Math.min(50, Math.max(1, Number.parseInt(String(limit ?? 20), 10) || 20));
  const offset = (pageNum - 1) * limitNum;
  const total = db.prepare(`SELECT COUNT(*) as n ${base}`).get(...params).n;
  const rows = db
    .prepare(`SELECT * ${base} ORDER BY ${orderBy} LIMIT ? OFFSET ?`)
    .all(...params, limitNum, offset);

  return ok(res, {
    items: rows.map((row) => mapProduct(row, req)),
    meta: { page: pageNum, limit: limitNum, total, has_more: offset + rows.length < total },
  });
});

router.get('/:id', (req, res) => {
  const row = db.prepare('SELECT * FROM products WHERE id = ?').get(req.params.id);
  if (!row) throw new HttpError(404, 'Produk tidak ditemukan.');
  ok(res, mapProduct(row, req));
});

export default router;
