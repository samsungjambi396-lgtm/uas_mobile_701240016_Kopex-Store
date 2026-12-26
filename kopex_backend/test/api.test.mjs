import assert from 'node:assert/strict';
import { after, before, test } from 'node:test';

import { app } from '../src/app.js';
import { seed } from '../src/seed.js';

let server;
let base;

before(async () => {
  seed();
  await new Promise((resolve) => {
    server = app.listen(0, '127.0.0.1', resolve);
  });
  base = `http://127.0.0.1:${server.address().port}/api/v1`;
});

after(async () => {
  await new Promise((resolve) => server.close(resolve));
});

async function request(path, { method = 'GET', token, body } = {}) {
  const headers = {};
  if (token) headers.Authorization = `Bearer ${token}`;
  if (body) headers['Content-Type'] = 'application/json';
  const response = await fetch(`${base}${path}`, {
    method,
    headers,
    body: body ? JSON.stringify(body) : undefined,
  });
  return { status: response.status, json: await response.json() };
}

let token;
let createdOrder;

test('health OK', async () => {
  const response = await fetch(
    `http://127.0.0.1:${server.address().port}/health`,
  );
  assert.equal(response.status, 200);
});

test('register validasi 422 per field', async () => {
  const { status, json } = await request('/auth/register', {
    method: 'POST',
    body: { name: 'A', email: 'salah', password: '123' },
  });
  assert.equal(status, 422);
  assert.ok(json.errors.name);
  assert.ok(json.errors.email);
  assert.ok(json.errors.password);
});

test('login demo dan GET /auth/me dengan Bearer', async () => {
  const login = await request('/auth/login', {
    method: 'POST',
    body: { email: 'aurel@kopex.id', password: 'rahasia123' },
  });
  assert.equal(login.status, 200);
  assert.ok(login.json.data.token);
  assert.equal(login.json.data.user.email, 'aurel@kopex.id');
  token = login.json.data.token;

  const me = await request('/auth/me', { token });
  assert.equal(me.status, 200);
  assert.equal(me.json.data.name, 'Aurel User');

  const unauthorized = await request('/auth/me');
  assert.equal(unauthorized.status, 401);
  assert.equal(unauthorized.json.success, false);
});

test('GET /products dengan filter category, q, size, max_price, sort', async () => {
  const all = await request('/products');
  assert.equal(all.status, 200);
  assert.equal(all.json.data.length, 20);
  assert.deepEqual(all.json.data[0].gallery.map((g) => g.label), [
    'Model',
    'Flat-Lay',
    'Bahan',
  ]);

  const kaos = await request('/products?category=Kaos');
  assert.equal(kaos.json.data.length, 5);

  const search = await request('/products?q=hoodie');
  assert.equal(search.json.data.length, 5);

  const size = await request('/products?size=XXL');
  assert.ok(size.json.data.length > 0 && size.json.data.length <= 20);

  const cheap = await request('/products?max_price=250000&sort=price_asc');
  assert.ok(cheap.json.data.length > 0);
  assert.ok(cheap.json.data.every((p) => p.price <= 250000));

  const missing = await request('/products/99999');
  assert.equal(missing.status, 404);
});

test('favorites toggle', async () => {
  const productId = 1;
  const on = await request('/favorites/toggle', {
    method: 'POST',
    token,
    body: { product_id: productId },
  });
  assert.equal(on.json.data.is_favorite, true);

  const list = await request('/favorites', { token });
  assert.equal(list.json.data.length, 1);
  assert.equal(list.json.data[0].is_favorite, true);

  const off = await request('/favorites/toggle', {
    method: 'POST',
    token,
    body: { product_id: productId },
  });
  assert.equal(off.json.data.is_favorite, false);
});

let variantId;
let unitPrice;

test('cart tambah, ubah qty, dan hapus dengan hitungan server', async () => {
  const detail = await request('/products/1');
  const variant = detail.json.data.variants.find((v) => v.stock >= 3);
  variantId = variant.id;
  unitPrice = variant.price;

  const added = await request('/cart/items', {
    method: 'POST',
    token,
    body: { product_variant_id: variantId, qty: 2 },
  });
  assert.equal(added.status, 200);
  assert.equal(added.json.data.items.length, 1);
  assert.equal(added.json.data.subtotal, unitPrice * 2);
  assert.equal(added.json.data.shipping_cost, 15000);
  assert.equal(added.json.data.total, unitPrice * 2 + 15000);

  const itemId = added.json.data.items[0].id;
  const patched = await request(`/cart/items/${itemId}`, {
    method: 'PATCH',
    token,
    body: { qty: 3 },
  });
  assert.equal(patched.json.data.subtotal, unitPrice * 3);

  const overStock = await request(`/cart/items/${itemId}`, {
    method: 'PATCH',
    token,
    body: { qty: 99 },
  });
  assert.equal(overStock.status, 422);
  assert.ok(overStock.json.errors.qty);

  const deleted = await request(`/cart/items/${itemId}`, {
    method: 'DELETE',
    token,
  });
  assert.equal(deleted.json.data.items.length, 0);
  assert.equal(deleted.json.data.total, 0);
});

test('checkout 422 saat field kosong, lalu sukses end-to-end', async () => {
  const invalid = await request('/orders', {
    method: 'POST',
    token,
    body: {},
  });
  assert.equal(invalid.status, 422);
  assert.ok(invalid.json.errors.recipient_name);

  await request('/cart/items', {
    method: 'POST',
    token,
    body: { product_variant_id: variantId, qty: 2 },
  });

  const order = await request('/orders', {
    method: 'POST',
    token,
    body: {
      recipient_name: 'Aurel User',
      recipient_phone: '081234567890',
      address: 'Jl. Melati No. 12, Bandung',
      payment_method: 'QRIS',
      total: 1, // harus diabaikan server
    },
  });
  assert.equal(order.status, 201);
  createdOrder = order.json.data;
  assert.match(order.json.data.order_code, /^AUR-/);
  assert.equal(order.json.data.total, unitPrice * 2 + 15000);
  assert.equal(order.json.data.items.length, 1);

  const cart = await request('/cart', { token });
  assert.equal(cart.json.data.items.length, 0);

  const orders = await request('/orders', { token });
  assert.equal(orders.json.data.length, 1);

  const detail = await request(`/orders/${order.json.data.id}`, { token });
  assert.equal(detail.json.data.order_code, order.json.data.order_code);

  const missing = await request('/orders/99999', { token });
  assert.equal(missing.status, 404);
});

test('customer tidak bisa mengakses endpoint admin (403)', async () => {
  const list = await request('/admin/orders', { token });
  assert.equal(list.status, 403);

  const patch = await request(`/admin/orders/${createdOrder.id}/status`, {
    method: 'PATCH',
    token,
    body: { status: 'dikemas' },
  });
  assert.equal(patch.status, 403);
});

test('admin login, daftar orders, dan ubah status dengan transisi valid', async () => {
  const login = await request('/auth/login', {
    method: 'POST',
    body: { email: 'admin@kopex.id', password: 'adminrahasia123' },
  });
  assert.equal(login.status, 200);
  assert.equal(login.json.data.user.role, 'admin');
  const adminToken = login.json.data.token;

  const me = await request('/auth/me', { token: adminToken });
  assert.equal(me.json.data.role, 'admin');

  const list = await request('/admin/orders', { token: adminToken });
  assert.equal(list.status, 200);
  assert.equal(list.json.data.length, 1);
  assert.equal(list.json.data[0].customer_email, 'aurel@kopex.id');

  const invalid = await request(`/admin/orders/${createdOrder.id}/status`, {
    method: 'PATCH',
    token: adminToken,
    body: { status: 'selesai' },
  });
  assert.equal(invalid.status, 422);
  assert.ok(invalid.json.errors.status);

  const packed = await request(`/admin/orders/${createdOrder.id}/status`, {
    method: 'PATCH',
    token: adminToken,
    body: { status: 'dikemas' },
  });
  assert.equal(packed.status, 200);
  assert.equal(packed.json.data.status, 'dikemas');
  assert.ok(packed.json.data.updated_at);

  // Customer melihat status terbaru dari server.
  const customerDetail = await request(`/orders/${createdOrder.id}`, { token });
  assert.equal(customerDetail.json.data.status, 'dikemas');
});
