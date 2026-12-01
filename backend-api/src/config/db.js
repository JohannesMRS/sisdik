require('dotenv').config();
const { Pool } = require('pg');

const pool = new Pool({
  connectionString: process.env.DATABASE_URL,
  connectionTimeoutMillis: 5000,
  idleTimeoutMillis: 30000,
  max: 10,
});

// Koneksi idle bisa diputus server (mis. PostgreSQL dimatikan/restart). Tanpa handler ini pool
// memancarkan 'error' tak tertangani dan proses Express ikut mati. Request berikutnya akan gagal
// (503 lewat /health atau 500 generik) sampai database kembali, lalu pool membuat koneksi baru.
pool.on('error', (error) => {
  if (process.env.NODE_ENV !== 'test') {
    console.error(`[${new Date().toISOString()}] Koneksi database idle terputus: ${error.code || ''} ${error.message}`);
  }
});

async function query(text, params = []) {
  return pool.query(text, params);
}

async function testConnection() {
  await query('SELECT 1');
}

module.exports = { pool, query, testConnection };