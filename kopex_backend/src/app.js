import path from 'node:path';
import { fileURLToPath } from 'node:url';

import compression from 'compression';
import cors from 'cors';
import express from 'express';

import { errorHandler } from './utils/http.js';
import adminRoutes from './routes/admin.js';
import authRoutes from './routes/auth.js';
import cartRoutes from './routes/cart.js';
import favoriteRoutes from './routes/favorites.js';
import orderRoutes from './routes/orders.js';
import productRoutes from './routes/products.js';

const here = path.dirname(fileURLToPath(import.meta.url));

export const app = express();
// Agar req.protocol / req.get('host') mengikuti HTTPS tunnel atau reverse proxy,
// sehingga URL gambar di respons API selalu https://<host>/images/kopex_store/...
app.set('trust proxy', 1);

app.use(compression());
app.use(cors());
app.use(express.json());
app.use(
  '/images',
  express.static(path.join(here, '..', 'public', 'images'), {
    maxAge: '7d',
  }),
);
app.use('/admin', express.static(path.join(here, '..', 'public', 'admin')));

app.get('/health', (_req, res) => {
  res.json({ success: true, message: 'OK', data: { status: 'up' } });
});

app.use('/api/v1/auth', authRoutes);
app.use('/api/v1/products', productRoutes);
app.use('/api/v1/favorites', favoriteRoutes);
app.use('/api/v1/cart', cartRoutes);
app.use('/api/v1/orders', orderRoutes);
app.use('/api/v1/admin', adminRoutes);

app.use((_req, res) => {
  res.status(404).json({ success: false, message: 'Endpoint tidak ditemukan.' });
});
app.use(errorHandler);
