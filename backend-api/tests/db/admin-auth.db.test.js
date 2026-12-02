/**
 * Login dan profil akun admin (database uji, di-rollback).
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

const identifier = `T${Date.now().toString().slice(-7)}AD`;

beforeAll(async () => {
  mockDb = await openTestTransaction();
  await createUser(mockDb, { identifier, role: 'admin', fullName: 'Admin Uji' });
});
afterAll(async () => { if (mockDb) await mockDb.rollback(); });

it('login admin mengembalikan role admin dan nama dari tabel admins', async () => {
  const response = await request(app).post(`${API}/auth/login`).send({ identifier, password: 'Rahasia123' });
  expect(response.status).toBe(200);
  const { user } = response.body.data;
  expect(user).toMatchObject({ role: 'admin', name: 'Admin Uji', identifier });
  expect(user).not.toHaveProperty('nim');
  expect(user).not.toHaveProperty('nip');
  expect(user).not.toHaveProperty('studyProgram');
});

it('GET /me admin mengembalikan profil admin', async () => {
  const token = await tokenFor(app, identifier);
  const response = await request(app).get(`${API}/me`).set(auth(token));
  expect(response.status).toBe(200);
  expect(response.body.data).toMatchObject({ role: 'admin', name: 'Admin Uji', identifier, hasPhoto: false, faceEnrolled: false });
  expect(response.body.data).not.toHaveProperty('studyProgram');
});
