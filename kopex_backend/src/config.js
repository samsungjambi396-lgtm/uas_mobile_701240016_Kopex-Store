import 'dotenv/config';

export const PORT = Number(process.env.PORT || 8000);
export const JWT_SECRET =
  process.env.JWT_SECRET || 'dev-secret-kopex-store-ganti-di-produksi';
export const JWT_EXPIRES_IN = '7d';

// Aturan hitung ongkir berada di server, bukan di Flutter.
export const SHIPPING_FLAT = 15000;
export const FREE_SHIPPING_MIN = 500000;

export const PAYMENT_METHODS = ['QRIS', 'Transfer Bank', 'COD'];
