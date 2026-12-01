/**
 * Foto profil lewat HTTP + PostgreSQL sungguhan (database *_test, di-rollback).
 * File foto yang dibuat test dihapus di afterAll.
 */
const fs = require('fs/promises');
const path = require('path');
const request = require('supertest');
const sharp = require('sharp');
const { openTestTransaction } = require('../helpers/test-db');

let mockDb;
jest.mock('../../src/config/db', () => ({
  query: (...args) => mockDb.dbModule.query(...args),
  pool: { connect: (...args) => mockDb.dbModule.pool.connect(...args) },
  testConnection: (...args) => mockDb.dbModule.testConnection(...args),
}));

const app = require('../../src/app');
const { hashPassword } = require('../../src/utils/password');

const API = '/api/v1';
const PASSWORD = 'Rahasia123';
const PHOTO_DIR = path.resolve(__dirname, '../../uploads/profile-photos');
const suffix = Date.now().toString().slice(-7);
const ids = {};
const createdFiles = new Set();

const db = (text, params) => mockDb.client.query(text, params);
const auth = (token) => ({ Authorization: `Bearer ${token}` });
const binary = (req) => req.buffer(true).parse((res, done) => {
  const chunks = [];
  res.on('data', (chunk) => chunks.push(chunk));
  res.on('end', () => done(null, Buffer.concat(chunks)));
});

async function createUser(identifier, role) {
  const id = (await db(
    `INSERT INTO users (identifier, role, password_hash, must_change_password)
     VALUES ($1, $2, $3, false) RETURNING id`,
    [identifier, role, await hashPassword(PASSWORD)],
  )).rows[0].id;
  const table = role === 'student' ? 'students' : 'lecturers';
  await db(`INSERT INTO ${table} (user_id, full_name) VALUES ($1, 'Pengguna Uji')`, [id]);
  return id;
}

async function tokenFor(identifier) {
  const response = await request(app).post(`${API}/auth/login`).send({ identifier, password: PASSWORD });
  expect(response.status).toBe(200);
  return response.body.data.token;
}

async function photoFilename(userId) {
  const name = (await db('SELECT photo_filename FROM users WHERE id = $1', [userId])).rows[0].photo_filename;
  if (name) createdFiles.add(name);
  return name;
}

const jpeg = (color) => sharp({ create: { width: 800, height: 600, channels: 3, background: color } }).jpeg().toBuffer();
const upload = (token, buffer, filename = 'foto.jpg', contentType = 'image/jpeg') => request(app)
  .put(`${API}/me/photo`).set(auth(token)).attach('photo', buffer, { filename, contentType });

beforeAll(async () => {
  mockDb = await openTestTransaction();
  ids.student = await createUser(`P${suffix}S`, 'student');
  ids.lecturer = await createUser(`P${suffix}L`, 'lecturer');
  ids.tokenStudent = await tokenFor(`P${suffix}S`);
  ids.tokenLecturer = await tokenFor(`P${suffix}L`);
});

afterAll(async () => {
  if (!mockDb) return;
  for (const id of [ids.student, ids.lecturer]) await photoFilename(id);
  await mockDb.rollback();
  await Promise.all([...createdFiles].map((name) => fs.rm(path.join(PHOTO_DIR, name), { force: true })));
});

it('unggah foto: /me melaporkan hasPhoto dan GET /me/photo mengembalikan JPEG 512x512 privat', async () => {
  const response = await upload(ids.tokenStudent, await jpeg('#2563EB'));
  expect(response.status).toBe(200);
  expect(response.body.data.hasPhoto).toBe(true);
  expect(response.body.data.photoUpdatedAt).toBeTruthy();

  const me = await request(app).get(`${API}/me`).set(auth(ids.tokenStudent));
  expect(me.body.data).toMatchObject({ hasPhoto: true });
  expect(me.body.data.photoUpdatedAt).toBeTruthy();

  const photo = await binary(request(app).get(`${API}/me/photo`).set(auth(ids.tokenStudent)));
  expect(photo.status).toBe(200);
  expect(photo.headers['content-type']).toMatch(/^image\/jpeg/);
  expect(photo.headers['cache-control']).toBe('private, no-store');
  const meta = await sharp(photo.body).metadata();
  expect([meta.width, meta.height]).toEqual([512, 512]);
});

it('dosen juga bisa unggah, dan unggah ulang menghapus file lama', async () => {
  await upload(ids.tokenLecturer, await jpeg('#16A34A'));
  const first = await photoFilename(ids.lecturer);
  await upload(ids.tokenLecturer, await jpeg('#DC2626'));
  const second = await photoFilename(ids.lecturer);
  expect(second).not.toBe(first);
  await expect(fs.access(path.join(PHOTO_DIR, first))).rejects.toThrow();
  await expect(fs.access(path.join(PHOTO_DIR, second))).resolves.toBeUndefined();
});

it('setiap pengguna hanya mendapat fotonya sendiri; tidak ada rute foto berdasarkan ID', async () => {
  const student = await binary(request(app).get(`${API}/me/photo`).set(auth(ids.tokenStudent)));
  const lecturer = await binary(request(app).get(`${API}/me/photo`).set(auth(ids.tokenLecturer)));
  expect(Buffer.compare(student.body, lecturer.body)).not.toBe(0);
  const byId = await request(app).get(`${API}/me/photo/${ids.lecturer}`).set(auth(ids.tokenStudent));
  expect(byId.status).toBe(404);
  expect((await request(app).get(`${API}/me/photo`)).status).toBe(401);
});

it('kolom terisi tetapi file hilang di disk → GET /me/photo 404', async () => {
  const name = await photoFilename(ids.student);
  await fs.rm(path.join(PHOTO_DIR, name), { force: true });
  const response = await request(app).get(`${API}/me/photo`).set(auth(ids.tokenStudent));
  expect(response.status).toBe(404);
  expect(response.body.error.code).toBe('NOT_FOUND');
});

it('hapus foto mengosongkan kolom dan file, dan idempoten', async () => {
  const name = await photoFilename(ids.lecturer);
  const removed = await request(app).delete(`${API}/me/photo`).set(auth(ids.tokenLecturer));
  expect(removed.status).toBe(200);
  expect(removed.body.data).toEqual({ hasPhoto: false, photoUpdatedAt: null });
  await expect(fs.access(path.join(PHOTO_DIR, name))).rejects.toThrow();
  expect((await request(app).get(`${API}/me/photo`).set(auth(ids.tokenLecturer))).status).toBe(404);
  expect((await request(app).delete(`${API}/me/photo`).set(auth(ids.tokenLecturer))).status).toBe(200);
});

it('validasi: tanpa file 400, > 2 MB 413, bukan gambar berekstensi .jpg 400', async () => {
  const noFile = await request(app).put(`${API}/me/photo`).set(auth(ids.tokenStudent));
  expect(noFile.status).toBe(400);
  expect(noFile.body.error.code).toBe('VALIDATION_ERROR');

  const tooBig = await upload(ids.tokenStudent, Buffer.alloc(2.5 * 1024 * 1024, 1));
  expect(tooBig.status).toBe(413);
  expect(tooBig.body.error.code).toBe('FILE_TOO_LARGE');

  const fake = await upload(ids.tokenStudent, Buffer.from('MZ program windows'), 'virus.jpg');
  expect(fake.status).toBe(400);
  expect(fake.body.error.code).toBe('FILE_TYPE_NOT_ALLOWED');
});

it('audit mencatat PROFILE_PHOTO_UPDATED dan PROFILE_PHOTO_DELETED tanpa metadata file', async () => {
  const rows = (await db(
    "SELECT action, metadata FROM audit_logs WHERE user_id = $1 AND action LIKE 'PROFILE_PHOTO_%'",
    [ids.lecturer],
  )).rows;
  const actions = rows.map((row) => row.action);
  expect(actions).toEqual(expect.arrayContaining(['PROFILE_PHOTO_UPDATED', 'PROFILE_PHOTO_DELETED']));
  for (const row of rows) expect(row.metadata).toBeNull();
});
