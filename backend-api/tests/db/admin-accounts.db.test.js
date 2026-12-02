/**
 * Modul admin: akun mahasiswa & dosen, nonaktif/aktif, reset password, permintaan reset (database uji, di-rollback).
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
const id = (name) => `T${suffix}${name}`;
const ids = {};
let adminToken;
const asAdmin = (req) => req.set(auth(adminToken));
const db = (text, params) => mockDb.client.query(text, params);
const login = (identifier, password) => request(app).post(`${API}/auth/login`).send({ identifier, password });

beforeAll(async () => {
  mockDb = await openTestTransaction();
  ids.admin = await createUser(mockDb, { identifier: id('AD'), role: 'admin', fullName: 'Admin Uji' });
  ids.otherLecturer = await createUser(mockDb, { identifier: id('LX'), role: 'lecturer', fullName: 'Dosen Lama' });
  ids.trpl = (await db("SELECT id FROM study_programs WHERE code = 'TRPL'")).rows[0].id;
  ids.tk = (await db("SELECT id FROM study_programs WHERE code = 'TK'")).rows[0].id;
  adminToken = await tokenFor(app, id('AD'));
});
afterAll(async () => { if (mockDb) await mockDb.rollback(); });

describe('Akun mahasiswa', () => {
  it('membuat mahasiswa; password awal = NIM dan wajib ganti', async () => {
    const response = await asAdmin(request(app).post(`${API}/admin/students`))
      .send({ fullName: 'Budi Santoso', nim: id('S1'), studyProgramId: ids.trpl });
    expect(response.status).toBe(201);
    ids.student = response.body.data.id;
    const loggedIn = await login(id('S1'), id('S1'));
    expect(loggedIn.status).toBe(200);
    expect(loggedIn.body.data.user).toMatchObject({ mustChangePassword: true, gpa: 0, studyProgram: 'Teknologi Rekayasa Perangkat Lunak' });
  });

  it('prodi wajib, NIM bentrok → 409, IPK > 4 → 400', async () => {
    const noProgram = await asAdmin(request(app).post(`${API}/admin/students`)).send({ fullName: 'X', nim: id('S9') });
    expect(noProgram.status).toBe(400);
    const takenByLecturer = await asAdmin(request(app).post(`${API}/admin/students`))
      .send({ fullName: 'X', nim: id('LX'), studyProgramId: ids.trpl });
    expect(takenByLecturer.status).toBe(409);
    expect(takenByLecturer.body.error.code).toBe('IDENTIFIER_TAKEN');
    const badGpa = await asAdmin(request(app).post(`${API}/admin/students`))
      .send({ fullName: 'X', nim: id('S9'), studyProgramId: ids.trpl, gpa: 4.01 });
    expect(badGpa.status).toBe(400);
  });

  it('body role/password/isActive diabaikan (integrity)', async () => {
    const response = await asAdmin(request(app).post(`${API}/admin/students`))
      .send({ fullName: 'Citra', nim: id('S2'), studyProgramId: ids.tk, role: 'admin', password: 'Bebas123', isActive: false });
    expect(response.status).toBe(201);
    const row = (await db('SELECT role, is_active FROM users WHERE id = $1', [response.body.data.id])).rows[0];
    expect(row).toEqual({ role: 'student', is_active: true });
    expect((await login(id('S2'), id('S2'))).status).toBe(200);
  });

  it('edit NIM ke NIM terpakai → 409; edit valid mengubah NIM dan IPK', async () => {
    const taken = await asAdmin(request(app).put(`${API}/admin/students/${ids.student}`)).send({ nim: id('S2') });
    expect(taken.status).toBe(409);
    expect(taken.body.error.code).toBe('IDENTIFIER_TAKEN');
    const edited = await asAdmin(request(app).put(`${API}/admin/students/${ids.student}`)).send({ nim: id('S3'), gpa: 3.5 });
    expect(edited.status).toBe(200);
    expect((await login(id('S3'), id('S1'))).status).toBe(200);
    const detail = await asAdmin(request(app).get(`${API}/admin/students/${ids.student}`));
    expect(detail.body.data).toMatchObject({ nim: id('S3'), gpa: 3.5, name: 'Budi Santoso', isActive: true, semesters: [] });
    const audit = await db("SELECT metadata FROM audit_logs WHERE action = 'ADMIN_USER_UPDATED' AND entity_id = $1", [ids.student]);
    expect(audit.rows[0].metadata.fields).toEqual(expect.arrayContaining(['nim', 'gpa']));
    expect(JSON.stringify(audit.rows[0].metadata)).not.toMatch(/password|hash/i);
  });

  it('audit hanya mencatat field yang benar-benar berubah; NIM dicatat dari → ke', async () => {
    const before = (await asAdmin(request(app).get(`${API}/admin/students/${ids.student}`))).body.data;
    await asAdmin(request(app).put(`${API}/admin/students/${ids.student}`))
      .send({ fullName: before.name, nim: before.nim, studyProgramId: before.studyProgram.id, gpa: 3.75 });
    const latest = async () => (await db(
      "SELECT metadata FROM audit_logs WHERE action = 'ADMIN_USER_UPDATED' AND entity_id = $1 ORDER BY id DESC LIMIT 1",
      [ids.student],
    )).rows[0].metadata;
    expect(await latest()).toEqual({ fields: ['gpa'] });
    await asAdmin(request(app).put(`${API}/admin/students/${ids.student}`)).send({ nim: id('S4') });
    expect(await latest()).toEqual({ fields: ['nim'], nim: { from: before.nim, to: id('S4') } });
    await asAdmin(request(app).put(`${API}/admin/students/${ids.student}`)).send({ nim: before.nim, gpa: before.gpa });
  });

  it('PUT tanpa field → 400', async () => {
    expect((await asAdmin(request(app).put(`${API}/admin/students/${ids.student}`)).send({})).status).toBe(400);
  });

  it('daftar + pencarian nama/NIM tanpa peduli huruf besar', async () => {
    const byName = await asAdmin(request(app).get(`${API}/admin/students?q=bUdI`));
    expect(byName.body.data.map((s) => s.id)).toContain(ids.student);
    expect(byName.body.data.find((s) => s.id === ids.student))
      .toMatchObject({ name: 'Budi Santoso', nim: id('S3'), gpa: 3.5, isActive: true, studyProgram: { code: 'TRPL' } });
    const byNim = await asAdmin(request(app).get(`${API}/admin/students?q=${suffix}S3`));
    expect(byNim.body.data.map((s) => s.id)).toEqual([ids.student]);
  });

  it('% dan _ di pencarian dicari apa adanya, bukan wildcard', async () => {
    const percent = await asAdmin(request(app).get(`${API}/admin/students?q=${encodeURIComponent('%')}`));
    expect(percent.status).toBe(200);
    expect(percent.body.data).toEqual([]);
    const underscore = await asAdmin(request(app).get(`${API}/admin/students?q=_`));
    expect(underscore.body.data).toEqual([]);
  });

  it('ID path bukan UUID → 404 di endpoint akun', async () => {
    expect((await asAdmin(request(app).get(`${API}/admin/students/bukan-uuid`))).status).toBe(404);
    expect((await asAdmin(request(app).put(`${API}/admin/lecturers/bukan-uuid`)).send({ fullName: 'X' })).status).toBe(404);
    expect((await asAdmin(request(app).post(`${API}/admin/users/bukan-uuid/deactivate`))).status).toBe(404);
    expect((await asAdmin(request(app).post(`${API}/admin/users/bukan-uuid/reset-password`))).status).toBe(404);
  });

  it('ID dosen di endpoint mahasiswa → 404', async () => {
    expect((await asAdmin(request(app).get(`${API}/admin/students/${ids.otherLecturer}`))).status).toBe(404);
  });
});

describe('Akun dosen', () => {
  it('membuat dosen; login dengan NIP', async () => {
    const response = await asAdmin(request(app).post(`${API}/admin/lecturers`)).send({ fullName: 'Dr. Rina', nip: id('L1') });
    expect(response.status).toBe(201);
    ids.lecturer = response.body.data.id;
    expect((await login(id('L1'), id('L1'))).status).toBe(200);
    const list = await asAdmin(request(app).get(`${API}/admin/lecturers?q=rina`));
    expect(list.body.data.find((l) => l.id === ids.lecturer)).toMatchObject({ name: 'Dr. Rina', nip: id('L1'), isActive: true, courseCount: 0 });
    const detail = await asAdmin(request(app).get(`${API}/admin/lecturers/${ids.lecturer}`));
    expect(detail.body.data).toMatchObject({ name: 'Dr. Rina', courses: [] });
  });

  it('edit NIP ke NIP terpakai → 409 IDENTIFIER_TAKEN', async () => {
    const response = await asAdmin(request(app).put(`${API}/admin/lecturers/${ids.lecturer}`)).send({ nip: id('LX') });
    expect(response.status).toBe(409);
    expect(response.body.error.code).toBe('IDENTIFIER_TAKEN');
  });

  it('edit nama dosen', async () => {
    const response = await asAdmin(request(app).put(`${API}/admin/lecturers/${ids.lecturer}`)).send({ fullName: 'Dr. Rina Wati' });
    expect(response.status).toBe(200);
    expect(response.body.data.name).toBe('Dr. Rina Wati');
  });
});

describe('Nonaktif, aktif, dan reset password', () => {
  it('nonaktif mencabut sesi, biometric, dan wajah; login ditolak', async () => {
    const studentToken = await tokenFor(app, id('S3'), id('S1'));
    await db(
      `INSERT INTO biometric_credentials (user_id, device_id, token_hash, expires_at)
       VALUES ($1, 'hp-uji', repeat('a', 64), now() + interval '30 days')`,
      [ids.student],
    );
    await db("INSERT INTO face_credentials (user_id, embedding, model_version) VALUES ($1, '\\x00', 'uji')", [ids.student]);
    const response = await asAdmin(request(app).post(`${API}/admin/users/${ids.student}/deactivate`));
    expect(response.status).toBe(200);
    expect(response.body.data).toEqual({ id: ids.student, isActive: false });
    expect((await request(app).get(`${API}/me`).set(auth(studentToken))).status).toBe(401);
    const loginAgain = await login(id('S3'), id('S1'));
    expect(loginAgain.status).toBe(401);
    expect(loginAgain.body.error.code).toBe('INVALID_CREDENTIALS');
    expect((await db('SELECT 1 FROM biometric_credentials WHERE user_id = $1 AND revoked_at IS NULL', [ids.student])).rowCount).toBe(0);
    expect((await db('SELECT 1 FROM face_credentials WHERE user_id = $1 AND revoked_at IS NULL', [ids.student])).rowCount).toBe(0);
    const list = await asAdmin(request(app).get(`${API}/admin/students?q=${suffix}S3`));
    expect(list.body.data[0].isActive).toBe(false);
  });

  it('aktifkan kembali: login berhasil, data wajah tetap tercabut', async () => {
    const response = await asAdmin(request(app).post(`${API}/admin/users/${ids.student}/activate`));
    expect(response.body.data).toEqual({ id: ids.student, isActive: true });
    expect((await login(id('S3'), id('S1'))).status).toBe(200);
    expect((await db('SELECT 1 FROM face_credentials WHERE user_id = $1 AND revoked_at IS NULL', [ids.student])).rowCount).toBe(0);
  });

  it('reset password: kembali ke NIM, wajib ganti, token lama dicabut, riwayat & permintaan reset tercatat', async () => {
    const token = await tokenFor(app, id('S3'), id('S1'));
    const changed = await request(app).post(`${API}/auth/change-password`).set(auth(token))
      .send({ currentPassword: id('S1'), newPassword: 'BaruSekali9', confirmPassword: 'BaruSekali9' });
    expect(changed.status).toBe(200);
    const freshToken = await tokenFor(app, id('S3'), 'BaruSekali9');
    await request(app).post(`${API}/auth/forgot-password`).send({ identifier: id('S3') });

    const before = (await asAdmin(request(app).get(`${API}/admin/summary`))).body.data.pendingResetRequests;
    const requests = await asAdmin(request(app).get(`${API}/admin/password-reset-requests`));
    expect(requests.body.data).toEqual(expect.arrayContaining([
      expect.objectContaining({ userId: ids.student, name: 'Budi Santoso', identifier: id('S3'), role: 'student' }),
    ]));

    const reset = await asAdmin(request(app).post(`${API}/admin/users/${ids.student}/reset-password`));
    expect(reset.status).toBe(200);
    expect((await request(app).get(`${API}/me`).set(auth(freshToken))).status).toBe(401);
    const loggedIn = await login(id('S3'), id('S3'));
    expect(loggedIn.status).toBe(200);
    expect(loggedIn.body.data.user.mustChangePassword).toBe(true);
    const history = await db("SELECT 1 FROM password_histories WHERE user_id = $1 AND change_type = 'admin_reset'", [ids.student]);
    expect(history.rowCount).toBe(1);
    const pending = await db("SELECT status, handled_at FROM password_reset_requests WHERE user_id = $1", [ids.student]);
    expect(pending.rows.every((row) => row.status === 'done' && row.handled_at)).toBe(true);
    const after = (await asAdmin(request(app).get(`${API}/admin/summary`))).body.data.pendingResetRequests;
    expect(after).toBe(before - 1);
  });

  it('permintaan reset berulang dari akun yang sama tampil satu baris', async () => {
    await request(app).post(`${API}/auth/forgot-password`).send({ identifier: id('L1') });
    const before = (await asAdmin(request(app).get(`${API}/admin/summary`))).body.data.pendingResetRequests;
    await request(app).post(`${API}/auth/forgot-password`).send({ identifier: id('L1') });
    await request(app).post(`${API}/auth/forgot-password`).send({ identifier: id('L1') });
    const list = (await asAdmin(request(app).get(`${API}/admin/password-reset-requests`))).body.data;
    expect(list.filter((item) => item.userId === ids.lecturer)).toHaveLength(1);
    expect((await asAdmin(request(app).get(`${API}/admin/summary`))).body.data.pendingResetRequests).toBe(before);
  });

  it('akun admin tidak bisa dikelola lewat /admin/users → 404', async () => {
    expect((await asAdmin(request(app).post(`${API}/admin/users/${ids.admin}/deactivate`))).status).toBe(404);
    expect((await asAdmin(request(app).post(`${API}/admin/users/${ids.admin}/reset-password`))).status).toBe(404);
  });

  it('audit aksi akun tercatat', async () => {
    const result = await db(
      `SELECT DISTINCT action FROM audit_logs WHERE user_id = $1 AND action LIKE 'ADMIN_%' AND entity_id = $2`,
      [ids.admin, ids.student],
    );
    expect(result.rows.map((row) => row.action)).toEqual(expect.arrayContaining([
      'ADMIN_USER_CREATED', 'ADMIN_USER_UPDATED', 'ADMIN_USER_DEACTIVATED', 'ADMIN_USER_ACTIVATED', 'ADMIN_PASSWORD_RESET',
    ]));
  });
});
