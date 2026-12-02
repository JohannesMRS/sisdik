const { pool } = require('../../config/db');
const { publicError } = require('../../middlewares/authenticate');

/** Jalankan fn(client) dalam satu transaksi; ROLLBACK bila fn melempar error. */
async function withTransaction(fn) {
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    const result = await fn(client);
    await client.query('COMMIT');
    return result;
  } catch (error) {
    await client.query('ROLLBACK');
    throw error;
  } finally {
    client.release();
  }
}

/** Ubah unique violation PostgreSQL (23505) menjadi 409 dengan kode publik; error lain dilempar ulang. */
function mapUniqueViolation(error, code, message) {
  if (error?.code === '23505') throw publicError(409, code, message);
  throw error;
}

/** Cabut semua sesi, kredensial biometric, dan data wajah aktif milik user. */
async function revokeUserCredentials(client, userId) {
  await client.query('UPDATE sessions SET revoked_at = now() WHERE user_id = $1 AND revoked_at IS NULL', [userId]);
  await client.query('UPDATE biometric_credentials SET revoked_at = now() WHERE user_id = $1 AND revoked_at IS NULL', [userId]);
  await client.query('UPDATE face_credentials SET revoked_at = now() WHERE user_id = $1 AND revoked_at IS NULL', [userId]);
}

/** Catat aksi admin ke audit_logs memakai client transaksi yang sama. */
async function adminAudit(client, { adminId, action, entityType = null, entityId = null, ipAddress = null, metadata = null }) {
  await client.query(
    `INSERT INTO audit_logs (user_id, action, entity_type, entity_id, ip_address, metadata)
     VALUES ($1, $2, $3, $4, $5, $6::jsonb)`,
    [adminId, action, entityType, entityId, ipAddress, metadata ? JSON.stringify(metadata) : null],
  );
}

const notFound = () => publicError(404, 'NOT_FOUND', 'Data tidak ditemukan.');

module.exports = { withTransaction, mapUniqueViolation, revokeUserCredentials, adminAudit, notFound };
