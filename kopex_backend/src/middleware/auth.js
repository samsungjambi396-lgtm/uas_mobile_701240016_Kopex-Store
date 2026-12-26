import jwt from 'jsonwebtoken';

import { JWT_SECRET } from '../config.js';
import { db } from '../db.js';
import { HttpError } from '../utils/http.js';

export function auth(req, _res, next) {
  const header = req.get('authorization') || '';
  const token = header.startsWith('Bearer ') ? header.slice(7).trim() : '';

  if (!token) {
    return next(new HttpError(401, 'Token tidak ditemukan.'));
  }

  try {
    const payload = jwt.verify(token, JWT_SECRET);
    const user = db
      .prepare(
        'SELECT id, name, email, phone, role, created_at FROM users WHERE id = ?',
      )
      .get(payload.sub);
    if (!user) throw new Error('Pengguna tidak ditemukan');
    req.user = user;
    return next();
  } catch {
    return next(new HttpError(401, 'Sesi berakhir. Silakan masuk kembali.'));
  }
}
