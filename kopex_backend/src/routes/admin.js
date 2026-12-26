import { Router } from 'express';

import { db } from '../db.js';
import { auth } from '../middleware/auth.js';
import { admin } from '../middleware/admin.js';
import { mapOrder } from './orders.js';
import { HttpError, ok } from '../utils/http.js';

const router = Router();
router.use(auth, admin);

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

    // Pembatalan mengembalikan stok tiap varian yang dipesan.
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
