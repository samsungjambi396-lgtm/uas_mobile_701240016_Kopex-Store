import { FREE_SHIPPING_MIN, SHIPPING_FLAT } from '../config.js';
import { db } from '../db.js';

export function cartRows(userId) {
  return db
    .prepare(`
      SELECT ci.id, ci.product_variant_id, ci.qty,
             pv.color, pv.color_hex, pv.size, pv.price AS unit_price,
             p.id AS product_id, p.name AS product_name,
             (SELECT url FROM product_images
              WHERE product_id = p.id ORDER BY position LIMIT 1) AS image_url
      FROM cart_items ci
      JOIN product_variants pv ON pv.id = ci.product_variant_id
      JOIN products p ON p.id = pv.product_id
      WHERE ci.user_id = ? ORDER BY ci.id DESC
    `)
    .all(userId);
}

export function calculateTotals(subtotal) {
  const shippingCost =
    subtotal === 0 || subtotal >= FREE_SHIPPING_MIN ? 0 : SHIPPING_FLAT;
  return {
    subtotal,
    shipping_cost: shippingCost,
    total: subtotal + shippingCost,
  };
}

export function cartSummary(userId) {
  const rows = cartRows(userId);
  const items = rows.map((row) => ({
    ...row,
    subtotal: row.qty * row.unit_price,
  }));
  const subtotal = items.reduce((sum, item) => sum + item.subtotal, 0);
  return { items, ...calculateTotals(subtotal) };
}

export function validateQty(raw) {
  const qty = Number(raw);
  if (!Number.isInteger(qty) || qty < 1 || qty > 99) {
    return { error: 'Jumlah harus antara 1 sampai 99.' };
  }
  return { qty };
}
