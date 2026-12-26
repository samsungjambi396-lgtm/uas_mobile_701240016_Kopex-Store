import { Router } from 'express';

import { db } from '../db.js';
import { auth } from '../middleware/auth.js';
import { absoluteUrl, thumbnailUrl } from './products.js';
import { cartSummary, validateQty } from '../services/cart.js';
import { HttpError, ok } from '../utils/http.js';

const router = Router();
router.use(auth);

function summary(req, res) {
  const cart = cartSummary(req.user.id);
  return ok(res, {
    ...cart,
    items: cart.items.map((item) => ({
      ...item,
      image_url: item.image_url ? absoluteUrl(req, item.image_url) : null,
      thumbnail_url: item.image_url
        ? thumbnailUrl(absoluteUrl(req, item.image_url))
        : null,
    })),
  });
}

router.get('/', (req, res) => summary(req, res));

router.post('/items', (req, res) => {
  const variantId = Number(req.body?.product_variant_id);
  const { qty, error } = validateQty(req.body?.qty ?? 1);
  if (error) throw new HttpError(422, 'Validasi gagal.', { qty: [error] });
  if (!Number.isInteger(variantId)) {
    throw new HttpError(422, 'Validasi gagal.', {
      product_variant_id: ['Varian tidak valid.'],
    });
  }

  const variant = db
    .prepare('SELECT id, stock FROM product_variants WHERE id = ?')
    .get(variantId);
  if (!variant) throw new HttpError(404, 'Varian produk tidak ditemukan.');

  const existing = db
    .prepare(
      'SELECT id, qty FROM cart_items WHERE user_id = ? AND product_variant_id = ?',
    )
    .get(req.user.id, variantId);
  const desiredQty = (existing?.qty ?? 0) + qty;
  if (desiredQty > variant.stock) {
    throw new HttpError(422, 'Stok tidak mencukupi.', {
      qty: [`Stok tersedia hanya ${variant.stock} potong.`],
    });
  }

  if (existing) {
    db.prepare('UPDATE cart_items SET qty = ? WHERE id = ?').run(
      desiredQty,
      existing.id,
    );
  } else {
    db.prepare(
      'INSERT INTO cart_items (user_id, product_variant_id, qty) VALUES (?, ?, ?)',
    ).run(req.user.id, variantId, qty);
  }

  return summary(req, res);
});

router.patch('/items/:id', (req, res) => {
  const item = db
    .prepare('SELECT * FROM cart_items WHERE id = ? AND user_id = ?')
    .get(req.params.id, req.user.id);
  if (!item) throw new HttpError(404, 'Item keranjang tidak ditemukan.');

  const { qty, error } = validateQty(req.body?.qty);
  if (error) throw new HttpError(422, 'Validasi gagal.', { qty: [error] });

  const variant = db
    .prepare('SELECT stock FROM product_variants WHERE id = ?')
    .get(item.product_variant_id);
  if (qty > variant.stock) {
    throw new HttpError(422, 'Stok tidak mencukupi.', {
      qty: [`Stok tersedia hanya ${variant.stock} potong.`],
    });
  }

  db.prepare('UPDATE cart_items SET qty = ? WHERE id = ?').run(qty, item.id);
  return summary(req, res);
});

router.delete('/items/:id', (req, res) => {
  const result = db
    .prepare('DELETE FROM cart_items WHERE id = ? AND user_id = ?')
    .run(req.params.id, req.user.id);
  if (result.changes === 0) {
    throw new HttpError(404, 'Item keranjang tidak ditemukan.');
  }
  return summary(req, res);
});

export default router;
