/**
 * Utilitas database uji. Semua test DB memakai `sisdik_test` (atau TEST_DATABASE_URL),
 * tidak pernah database utama.
 */
const path = require('path');
require('dotenv').config({ path: path.resolve(__dirname, '../../.env'), quiet: true });
const { Client } = require('pg');

function testDatabaseUrl() {
  if (process.env.TEST_DATABASE_URL) return process.env.TEST_DATABASE_URL;
  if (!process.env.DATABASE_URL) {
    throw new Error('Isi TEST_DATABASE_URL atau DATABASE_URL di backend-api/.env untuk menjalankan test.');
  }
  const url = new URL(process.env.DATABASE_URL);
  url.pathname = '/sisdik_test';
  return url.toString();
}

// Pengaman: tolak database yang namanya tidak berakhiran _test.
function assertTestDatabase(url) {
  const databaseName = decodeURIComponent(new URL(url).pathname.slice(1));
  if (!databaseName.endsWith('_test')) {
    throw new Error(`Test hanya boleh memakai database *_test, bukan "${databaseName}".`);
  }
  return databaseName;
}

/**
 * Buka satu transaksi untuk seluruh file test. Transaksi milik kode aplikasi
 * (BEGIN/COMMIT/ROLLBACK lewat pool.connect) diubah menjadi SAVEPOINT agar
 * tidak ikut menyimpan data; afterAll memanggil rollback().
 */
async function openTestTransaction() {
  const url = testDatabaseUrl();
  assertTestDatabase(url);
  const client = new Client({ connectionString: url });
  await client.connect();
  await client.query('BEGIN');

  let savepoint = 0;
  const appClientQuery = (text, params) => {
    const statement = typeof text === 'string' ? text.trim().toUpperCase() : '';
    if (statement === 'BEGIN') return client.query(`SAVEPOINT app_${++savepoint}`);
    if (statement === 'COMMIT') return client.query(`RELEASE SAVEPOINT app_${savepoint--}`);
    if (statement === 'ROLLBACK') return client.query(`ROLLBACK TO SAVEPOINT app_${savepoint--}`);
    return client.query(text, params);
  };

  return {
    client,
    // Bentuk yang sama dengan src/config/db.
    dbModule: {
      query: (text, params) => client.query(text, params),
      pool: { connect: async () => ({ query: appClientQuery, release: () => {} }) },
      testConnection: async () => client.query('SELECT 1'),
    },
    async rollback() {
      await client.query('ROLLBACK');
      await client.end();
    },
  };
}

module.exports = { testDatabaseUrl, assertTestDatabase, openTestTransaction };
