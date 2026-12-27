import bcrypt from 'bcryptjs';
import { Router } from 'express';
import jwt from 'jsonwebtoken';

import { JWT_EXPIRES_IN, JWT_SECRET } from '../config.js';
import { db } from '../db.js';
import { auth } from '../middleware/auth.js';
import { HttpError, asyncHandler, ok } from '../utils/http.js';

const router = Router();

const emailPattern = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

function sign(user) {
  return jwt.sign({ sub: user.id }, JWT_SECRET, { expiresIn: JWT_EXPIRES_IN });
}

function publicUser(row) {
  return {
    id: row.id,
    name: row.name,
    email: row.email,
    phone: row.phone,
    role: row.role ?? 'customer',
    created_at: row.created_at,
  };
}

router.post(
  '/register',
  asyncHandler(async (req, res) => {
    const { name, email, password, phone } = req.body ?? {};
    const errors = {};

    if (typeof name !== 'string' || name.trim().length < 2) {
      errors.name = ['Nama minimal 2 karakter.'];
    }
    if (typeof email !== 'string' || !emailPattern.test(email.trim())) {
      errors.email = ['Format email tidak valid.'];
    }
    const phoneDigits = String(phone ?? '').replace(/\D/g, '');
    if (phoneDigits.length < 9 || phoneDigits.length > 15 ||
        (!phoneDigits.startsWith('0') && !phoneDigits.startsWith('62'))) {
      errors.phone = ['Nomor WhatsApp tidak valid.'];
    }
    if (typeof password !== 'string' || password.length < 6) {
      errors.password = ['Kata sandi minimal 6 karakter.'];
    }
    if (Object.keys(errors).length > 0) {
      throw new HttpError(422, 'Validasi gagal.', errors);
    }

    const cleanEmail = email.trim().toLowerCase();
    if (db.prepare('SELECT id FROM users WHERE email = ?').get(cleanEmail)) {
      throw new HttpError(422, 'Validasi gagal.', {
        email: ['Email sudah terdaftar.'],
      });
    }

    const hash = await bcrypt.hash(password, 10);
    const result = db
      .prepare('INSERT INTO users (name, email, phone, password_hash) VALUES (?, ?, ?, ?)')
      .run(name.trim(), cleanEmail, phoneDigits, hash);
    const user = db
      .prepare('SELECT * FROM users WHERE id = ?')
      .get(Number(result.lastInsertRowid));

    ok(
      res,
      { token: sign(user), user: publicUser(user) },
      'Registrasi berhasil.',
      201,
    );
  }),
);

router.post(
  '/login',
  asyncHandler(async (req, res) => {
    const { email, password } = req.body ?? {};
    const errors = {};
    if (!email || typeof email !== 'string') {
      errors.email = ['Email wajib diisi.'];
    }
    if (!password || typeof password !== 'string') {
      errors.password = ['Kata sandi wajib diisi.'];
    }
    if (Object.keys(errors).length > 0) {
      throw new HttpError(422, 'Validasi gagal.', errors);
    }

    const user = db
      .prepare('SELECT * FROM users WHERE email = ?')
      .get(email.trim().toLowerCase());
    const matches = user && (await bcrypt.compare(password, user.password_hash));
    if (!matches) {
      throw new HttpError(401, 'Email atau kata sandi salah.');
    }

    ok(res, { token: sign(user), user: publicUser(user) }, 'Login berhasil.');
  }),
);

router.post('/logout', auth, (req, res) => {
  ok(res, null, 'Logout berhasil.');
});

router.get('/me', auth, (req, res) => {
  ok(res, req.user, 'OK');
});

router.patch(
  '/me',
  auth,
  asyncHandler(async (req, res) => {
    const phoneDigits = String(req.body?.phone ?? '').replace(/\D/g, '');
    if (phoneDigits.length < 9 || phoneDigits.length > 15 ||
        (!phoneDigits.startsWith('0') && !phoneDigits.startsWith('62'))) {
      throw new HttpError(422, 'Validasi gagal.', {
        phone: ['Nomor WhatsApp tidak valid.'],
      });
    }
    db.prepare('UPDATE users SET phone = ? WHERE id = ?').run(phoneDigits, req.user.id);
    const user = db.prepare('SELECT * FROM users WHERE id = ?').get(req.user.id);
    ok(res, publicUser(user), 'Profil diperbarui.');
  }),
);

export default router;
