import { Router } from 'express';

import { PAYMENT_METHODS } from '../config.js';
import { db } from '../db.js';
import { auth } from '../middleware/auth.js';
import { calculateTotals, cartRows } from '../services/cart.js';
import { absoluteUrl, thumbnailUrl } from './products.js';
import { HttpError, ok } from '../utils/http.js';

const router = Router();
router.use(auth);

const orderStatement = db.prepare('SELECT * FROM orders WHERE id = ? AND user_id = ?');
const itemsStatement = db.prepare(`
  SELECT oi.*,
         (SELECT url FROM product_images pi
          JOIN product_variants pv ON pv.product_id = pi.product_id
          WHERE pv.id = oi.product_variant_id ORDER BY pi.position LIMIT 1) AS image_url
  FROM order_items oi WHERE oi.order_id = ? ORDER BY oi.id
`);

export function mapOrder(row, req) {
  const items = itemsStatement.all(row.id).map((item) => ({
    id: item.id,
    product_variant_id: item.product_variant_id,
    product_name: item.product_name,
    color: item.color,
    size: item.size,
    unit_price: item.unit_price,
    qty: item.qty,
    subtotal: item.subtotal,
    image_url: item.image_url ? absoluteUrl(req, item.image_url) : null,
    thumbnail_url: item.image_url
      ? thumbnailUrl(absoluteUrl(req, item.image_url))
      : null,
  }));

  return {
    id: row.id,
    order_code: row.order_code,
    status: row.status,
    subtotal: row.subtotal,
    shipping_cost: row.shipping_cost,
    total: row.total,
    payment_method: row.payment_method,
    recipient_name: row.recipient_name,
    recipient_phone: row.recipient_phone,
    address: row.address,
    created_at: row.created_at,
    updated_at: row.updated_at ?? null,
    items,
  };
}

function nextOrderCode() {
  const date = new Date().toISOString().slice(2, 10).replace(/-/g, '');
  for (let attempt = 0; attempt < 10; attempt++) {
    const code = `AUR-${date}-${Math.floor(1000 + Math.random() * 9000)}`;
    if (!db.prepare('SELECT id FROM orders WHERE order_code = ?').get(code)) {
      return code;
    }
  }
  return `AUR-${Date.now()}`;
}

router.post('/', (req, res) => {
  const body = req.body ?? {};
  const errors = {};

  if (typeof body.recipient_name !== 'string' || body.recipient_name.trim().length < 2) {
    errors.recipient_name = ['Nama penerima wajib diisi.'];
  }
  const phoneDigits = String(body.recipient_phone ?? '').replace(/\D/g, '');
  if (phoneDigits.length < 9 || phoneDigits.length > 15 ||
      (!phoneDigits.startsWith('0') && !phoneDigits.startsWith('62'))) {
    errors.recipient_phone = ['Nomor WhatsApp tidak valid.'];
  }
  if (typeof body.address !== 'string' || body.address.trim().length < 10) {
    errors.address = ['Alamat lengkap wajib diisi.'];
  }
  if (!PAYMENT_METHODS.includes(body.payment_method)) {
    errors.payment_method = ['Metode pembayaran tidak didukung.'];
  }
  if (Object.keys(errors).length > 0) {
    throw new HttpError(422, 'Validasi gagal.', errors);
  }

  db.exec('BEGIN IMMEDIATE');
  try {
    const rows = cartRows(req.user.id);
    if (rows.length === 0) {
      throw new HttpError(422, 'Keranjang masih kosong.', {
        cart: ['Tambahkan produk ke tas sebelum checkout.'],
      });
    }

    for (const row of rows) {
      const variant = db
        .prepare('SELECT stock FROM product_variants WHERE id = ?')
        .get(row.product_variant_id);
      if (row.qty > variant.stock) {
        throw new HttpError(422, 'Stok tidak mencukupi.', {
          [`stock_${row.product_variant_id}`]: [
            `Stok ${row.product_name} hanya ${variant.stock} potong.`,
          ],
        });
      }
    }

    const subtotal = rows.reduce((sum, row) => sum + row.qty * row.unit_price, 0);
    const totals = calculateTotals(subtotal);
    const result = db
      .prepare(`
        INSERT INTO orders (
          user_id, order_code, status, subtotal, shipping_cost, total,
          payment_method, recipient_name, recipient_phone, address
        ) VALUES (?, ?, 'diproses', ?, ?, ?, ?, ?, ?, ?)
      `)
      .run(
        req.user.id,
        nextOrderCode(),
        totals.subtotal,
        totals.shipping_cost,
        totals.total,
        body.payment_method,
        body.recipient_name.trim(),
        phoneDigits,
        body.address.trim(),
      );
    const orderId = Number(result.lastInsertRowid);

    const insertItem = db.prepare(`
      INSERT INTO order_items (
        order_id, product_variant_id, product_name, color, size,
        unit_price, qty, subtotal
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
    `);
    const reduceStock = db.prepare(
      'UPDATE product_variants SET stock = stock - ? WHERE id = ?',
    );
    for (const row of rows) {
      insertItem.run(
        orderId,
        row.product_variant_id,
        row.product_name,
        row.color,
        row.size,
        row.unit_price,
        row.qty,
        row.qty * row.unit_price,
      );
      reduceStock.run(row.qty, row.product_variant_id);
    }

    db.prepare('DELETE FROM cart_items WHERE user_id = ?').run(req.user.id);
    db.exec('COMMIT');

    return ok(res, mapOrder(orderStatement.get(orderId, req.user.id), req),
      'Pesanan berhasil dibuat.', 201);
  } catch (error) {
    db.exec('ROLLBACK');
    throw error;
  }
});

router.get('/', (req, res) => {
  const rows = db
    .prepare('SELECT * FROM orders WHERE user_id = ? ORDER BY id DESC')
    .all(req.user.id);
  ok(res, rows.map((row) => mapOrder(row, req)));
});

router.get('/:id', (req, res) => {
  const row = orderStatement.get(req.params.id, req.user.id);
  if (!row) throw new HttpError(404, 'Pesanan tidak ditemukan.');
  ok(res, mapOrder(row, req));
});

export default router;
