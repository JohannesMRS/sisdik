/**
 * Periode akademik: dikelola admin jurusan, satu periode aktif (database uji, di-rollback).
 */
const request = require('supertest');
const { openTestTransaction } = require('../helpers/test-db');

let mockDb;
jest.mock('../../src/config/db', () => ({
  query: (...args) => mockDb.dbModule.query(...args),
  pool: { connect: (...args) => mockDb.dbModule.pool.connect(...args) },
  testConnection: (...args) => mockDb.dbModule.testConnection(...args),
}));

const app = require('../../src/app');
const { API, createUser, tokenFor, auth } = require('../helpers/api-fixtures');

const suffix = Date.now().toString().slice(-6);
const id = (name) => `P${suffix}${name}`;
const tokens = {};
const as = (who) => (req) => req.set(auth(tokens[who]));
const created = {};

beforeAll(async () => {
  mockDb = await openTestTransaction();
  await mockDb.client.query('DELETE FROM academic_periods');
  await createUser(mockDb, { identifier: id('AD'), role: 'admin', fullName: 'Admin Jurusan' });
  await createUser(mockDb, { identifier: id('AT'), role: 'admin', fullName: 'Admin TRPL', adminStudyProgramCode: 'TRPL' });
  tokens.dept = await tokenFor(app, id('AD'));
  tokens.trpl = await tokenFor(app, id('AT'));
});
afterAll(async () => { if (mockDb) await mockDb.rollback(); });

const ganjil = { startYear: 2091, term: 'ganjil', startsOn: '2091-08-01', endsOn: '2092-01-31' };
const genap = { startYear: 2091, term: 'genap', startsOn: '2092-02-01', endsOn: '2092-07-31' };

it('admin jurusan membuat periode; admin prodi → 403', async () => {
  const forbidden = await as('trpl')(request(app).post(`${API}/admin/academic-periods`).send(ganjil));
  expect(forbidden.status).toBe(403);
  const first = await as('dept')(request(app).post(`${API}/admin/academic-periods`).send(ganjil));
  expect(first.status).toBe(201);
  expect(first.body.data).toMatchObject({ startYear: 2091, term: 'ganjil', label: '2091/2092 Ganjil', isActive: false });
  created.ganjil = first.body.data.id;
  created.genap = (await as('dept')(request(app).post(`${API}/admin/academic-periods`).send(genap))).body.data.id;
});

it('periode duplikat → 409 PERIOD_EXISTS', async () => {
  const response = await as('dept')(request(app).post(`${API}/admin/academic-periods`).send(ganjil));
  expect(response.status).toBe(409);
  expect(response.body.error.code).toBe('PERIOD_EXISTS');
});

it('tanggal selesai sebelum mulai → 400 di field endsOn', async () => {
  const response = await as('dept')(request(app).post(`${API}/admin/academic-periods`)
    .send({ startYear: 2093, term: 'ganjil', startsOn: '2093-08-01', endsOn: '2093-07-01' }));
  expect(response.status).toBe(400);
  expect(response.body.error.details[0].field).toBe('endsOn');
});

it('mengaktifkan periode menonaktifkan periode lain; admin prodi boleh melihat', async () => {
  expect((await as('dept')(request(app).post(`${API}/admin/academic-periods/${created.ganjil}/activate`))).status).toBe(200);
  expect((await as('dept')(request(app).post(`${API}/admin/academic-periods/${created.genap}/activate`))).status).toBe(200);
  const active = await mockDb.client.query('SELECT id FROM academic_periods WHERE is_active');
  expect(active.rows.map((row) => row.id)).toEqual([created.genap]);
  const list = await as('trpl')(request(app).get(`${API}/admin/academic-periods`));
  expect(list.status).toBe(200);
  expect(list.body.data.find((row) => row.id === created.genap).isActive).toBe(true);
  const audit = await mockDb.client.query("SELECT 1 FROM audit_logs WHERE action = 'ADMIN_PERIOD_ACTIVATED' AND entity_id = $1", [created.genap]);
  expect(audit.rowCount).toBe(1);
});

it('periode aktif tidak bisa dihapus atau diubah tahun/semesternya', async () => {
  const deleted = await as('dept')(request(app).delete(`${API}/admin/academic-periods/${created.genap}`));
  expect(deleted.status).toBe(409);
  expect(deleted.body.error.code).toBe('PERIOD_ACTIVE_LOCKED');
  const moved = await as('dept')(request(app).put(`${API}/admin/academic-periods/${created.genap}`).send({ ...genap, startYear: 2094 }));
  expect(moved.status).toBe(409);
  const datesOnly = await as('dept')(request(app).put(`${API}/admin/academic-periods/${created.genap}`).send({ ...genap, endsOn: '2092-08-15' }));
  expect(datesOnly.status).toBe(200);
  expect(datesOnly.body.data.endsOn).toBe('2092-08-15');
});

it('periode tidak aktif bisa dihapus', async () => {
  expect((await as('dept')(request(app).delete(`${API}/admin/academic-periods/${created.ganjil}`))).status).toBe(200);
});
