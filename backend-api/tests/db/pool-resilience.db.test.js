/**
 * Availability: saat koneksi database diputus dari sisi server (seperti PostgreSQL dimatikan),
 * proses Express tidak boleh mati dan harus pulih sendiri. Memakai pool asli ke database uji.
 */
const { testDatabaseUrl, assertTestDatabase } = require('../helpers/test-db');

const url = testDatabaseUrl();
assertTestDatabase(url);
// Arahkan pool aplikasi ke database uji sebelum modul db dimuat (dotenv tidak menimpa nilai ini).
process.env.DATABASE_URL = url;

const request = require('supertest');
const { Client } = require('pg');
const app = require('../../src/app');
const { pool } = require('../../src/config/db');

const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

afterAll(async () => {
  await pool.end();
});

it('koneksi pool diputus server: proses tetap hidup dan /health pulih tanpa restart', async () => {
  expect((await request(app).get('/api/v1/health')).status).toBe(200);
  expect(pool.idleCount).toBeGreaterThan(0);

  // Putus semua koneksi aplikasi ke database uji, kecuali koneksi admin ini sendiri.
  const admin = new Client({ connectionString: url });
  await admin.connect();
  const terminated = await admin.query(
    `SELECT pg_terminate_backend(pid) FROM pg_stat_activity
     WHERE datname = current_database() AND pid <> pg_backend_pid()`,
  );
  await admin.end();
  expect(terminated.rowCount).toBeGreaterThan(0);

  // Beri waktu event 'error' dari koneksi idle; tanpa handler, proses akan crash di sini.
  await sleep(300);

  const after = await request(app).get('/api/v1/health');
  expect(after.status).toBe(200);
  expect(after.body.data).toEqual({ status: 'ok', db: 'up' });
});
