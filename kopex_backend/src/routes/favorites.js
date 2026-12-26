import { Router } from 'express';

import { db } from '../db.js';
import { auth } from '../middleware/auth.js';
import { HttpError, ok } from '../utils/http.js';
import { mapProduct } from './products.js';

const router = Router();
router.use(auth);

router.get('/', (req, res) => {
  const rows = db
    .prepare(`
      SELECT p.* FROM favorites f
      JOIN products p ON p.id = f.product_id
      WHERE f.user_id = ? ORDER BY f.id DESC
    `)
    .all(req.user.id);
  ok(res, rows.map((row) => mapProduct(row, req, true)));
});

router.post('/toggle', (req, res) => {
  const productId = Number(req.body?.product_id);
  const product = db.prepare('SELECT id FROM products WHERE id = ?').get(productId);
  if (!product) throw new HttpError(404, 'Produk tidak ditemukan.');

  const existing = db
    .prepare('SELECT id FROM favorites WHERE user_id = ? AND product_id = ?')
    .get(req.user.id, productId);

  let isFavorite;
  if (existing) {
    db.prepare('DELETE FROM favorites WHERE id = ?').run(existing.id);
    isFavorite = false;
  } else {
    db.prepare('INSERT INTO favorites (user_id, product_id) VALUES (?, ?)').run(
      req.user.id,
      productId,
    );
    isFavorite = true;
  }

  ok(res, { product_id: productId, is_favorite: isFavorite });
});

export default router;
