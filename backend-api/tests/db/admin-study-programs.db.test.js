/**
 * Modul admin: RBAC, ringkasan, dan CRUD program studi (database uji, di-rollback).
 */
const crypto = require('crypto');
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
const id = (name) => `T${suffix}${name}`;
const ids = {};
let adminToken;

beforeAll(async () => {
  mockDb = await openTestTransaction();
  ids.admin = await createUser(mockDb, { identifier: id('AD'), role: 'admin', fullName: 'Admin Uji' });
  await createUser(mockDb, { identifier: id('AN'), role: 'admin', fullName: 'Admin Baru', mustChangePassword: true });
  await createUser(mockDb, { identifier: id('S1'), role: 'student', fullName: 'Mahasiswa Uji' });
  await createUser(mockDb, { identifier: id('L1'), role: 'lecturer', fullName: 'Dosen Uji' });
  adminToken = await tokenFor(app, id('AD'));
});
afterAll(async () => { if (mockDb) await mockDb.rollback(); });

const asAdmin = (req) => req.set(auth(adminToken));

describe('RBAC /admin/*', () => {
  it('tanpa token → 401', async () => {
    expect((await request(app).get(`${API}/admin/summary`)).status).toBe(401);
  });

  it('mahasiswa dan dosen → 403 FORBIDDEN', async () => {
    for (const identifier of [id('S1'), id('L1')]) {
      const token = await tokenFor(app, identifier);
      const response = await request(app).get(`${API}/admin/summary`).set(auth(token));
      expect(response.status).toBe(403);
      expect(response.body.error.code).toBe('FORBIDDEN');
    }
  });

  it('admin yang wajib ganti password → 403 PASSWORD_CHANGE_REQUIRED', async () => {
    const token = await tokenFor(app, id('AN'));
    const response = await request(app).get(`${API}/admin/summary`).set(auth(token));
    expect(response.status).toBe(403);
    expect(response.body.error.code).toBe('PASSWORD_CHANGE_REQUIRED');
  });
});

describe('GET /admin/summary', () => {
  it('menghitung mahasiswa aktif', async () => {
    const before = (await asAdmin(request(app).get(`${API}/admin/summary`))).body.data;
    expect(before).toEqual(expect.objectContaining({
      students: expect.any(Number), lecturers: expect.any(Number), studyPrograms: expect.any(Number),
      courses: expect.any(Number), pendingResetRequests: expect.any(Number),
    }));
    await createUser(mockDb, { identifier: id('S2'), role: 'student', fullName: 'Mahasiswa Dua' });
    const inactive = await createUser(mockDb, { identifier: id('S3'), role: 'student', fullName: 'Mahasiswa Nonaktif' });
    await mockDb.client.query('UPDATE users SET is_active = false WHERE id = $1', [inactive]);
    const after = (await asAdmin(request(app).get(`${API}/admin/summary`))).body.data;
    expect(after.students).toBe(before.students + 1);
  });
});

describe('CRUD program studi', () => {
  let programId;

  it('membuat prodi dan mencatat audit', async () => {
    const response = await asAdmin(request(app).post(`${API}/admin/study-programs`))
      .send({ code: `ti${suffix.slice(-4)}`, name: `Teknik Informatika ${suffix}`, degreeLevel: 'D4' });
    expect(response.status).toBe(201);
    expect(response.body.data).toMatchObject({ code: `TI${suffix.slice(-4)}`, name: `Teknik Informatika ${suffix}`, degreeLevel: 'D4' });
    programId = response.body.data.id;
    const audit = await mockDb.client.query(
      "SELECT user_id FROM audit_logs WHERE action = 'ADMIN_STUDY_PROGRAM_CREATED' AND entity_id = $1",
      [programId],
    );
    expect(audit.rows[0].user_id).toBe(ids.admin);
  });

  it('kode atau nama duplikat → 409 STUDY_PROGRAM_TAKEN', async () => {
    const byCode = await asAdmin(request(app).post(`${API}/admin/study-programs`)).send({ code: 'TRPL', name: `Lain ${suffix}`, degreeLevel: 'D4' });
    expect(byCode.status).toBe(409);
    expect(byCode.body.error.code).toBe('STUDY_PROGRAM_TAKEN');
    const byName = await asAdmin(request(app).post(`${API}/admin/study-programs`)).send({ code: `X${suffix.slice(-4)}`, name: 'Teknik Komputer', degreeLevel: 'D4' });
    expect(byName.status).toBe(409);
  });

  it('kode kosong → 400 VALIDATION_ERROR', async () => {
    const response = await asAdmin(request(app).post(`${API}/admin/study-programs`)).send({ code: ' ', name: 'Apa Saja', degreeLevel: 'D4' });
    expect(response.status).toBe(400);
    expect(response.body.error.code).toBe('VALIDATION_ERROR');
  });

  it('daftar memuat jumlah mahasiswa dan MK', async () => {
    const response = await asAdmin(request(app).get(`${API}/admin/study-programs`));
    expect(response.status).toBe(200);
    const row = response.body.data.find((item) => item.id === programId);
    expect(row).toMatchObject({ studentCount: 0, courseCount: 0 });
  });

  it('mengubah nama prodi', async () => {
    const response = await asAdmin(request(app).put(`${API}/admin/study-programs/${programId}`))
      .send({ code: `TI${suffix.slice(-4)}`, name: `Informatika ${suffix}`, degreeLevel: 'D4' });
    expect(response.status).toBe(200);
    expect(response.body.data.name).toBe(`Informatika ${suffix}`);
  });

  it('edit ke kode/nama prodi lain yang sudah ada → 409 STUDY_PROGRAM_TAKEN', async () => {
    const response = await asAdmin(request(app).put(`${API}/admin/study-programs/${programId}`))
      .send({ code: 'TRPL', name: `Informatika ${suffix}`, degreeLevel: 'D4' });
    expect(response.status).toBe(409);
    expect(response.body.error.code).toBe('STUDY_PROGRAM_TAKEN');
  });

  it('prodi yang dipakai mahasiswa tidak bisa dihapus → 409 STUDY_PROGRAM_IN_USE', async () => {
    const used = (await mockDb.client.query("SELECT id FROM study_programs WHERE code = 'TK'")).rows[0].id;
    await createUser(mockDb, { identifier: id('S4'), role: 'student', fullName: 'Mahasiswa TK', studyProgramCode: 'TK' });
    const response = await asAdmin(request(app).delete(`${API}/admin/study-programs/${used}`));
    expect(response.status).toBe(409);
    expect(response.body.error.code).toBe('STUDY_PROGRAM_IN_USE');
  });

  it('prodi kosong bisa dihapus', async () => {
    const response = await asAdmin(request(app).delete(`${API}/admin/study-programs/${programId}`));
    expect(response.status).toBe(200);
    const list = await asAdmin(request(app).get(`${API}/admin/study-programs`));
    expect(list.body.data.some((item) => item.id === programId)).toBe(false);
  });

  it('ID bukan UUID atau tidak dikenal → 404', async () => {
    const bad = await asAdmin(request(app).put(`${API}/admin/study-programs/bukan-uuid`)).send({ code: 'AB', name: 'Ab', degreeLevel: 'D4' });
    expect(bad.status).toBe(404);
    const unknown = await asAdmin(request(app).delete(`${API}/admin/study-programs/${crypto.randomUUID()}`));
    expect(unknown.status).toBe(404);
    expect(unknown.body.error.code).toBe('NOT_FOUND');
  });
});
