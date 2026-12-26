import { HttpError } from '../utils/http.js';

// Role selalu dibaca dari database di middleware/auth.js, bukan dari JWT,
// agar perubahan role langsung berlaku tanpa menunggu token kedaluwarsa.
export function admin(req, _res, next) {
  if (req.user?.role !== 'admin') {
    return next(new HttpError(403, 'Akses admin ditolak.'));
  }
  return next();
}
