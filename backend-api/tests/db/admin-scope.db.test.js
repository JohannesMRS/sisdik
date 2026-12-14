/**
 * Cakupan admin: admin jurusan melihat semua, admin prodi hanya prodinya (database uji, di-rollback).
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
const id = (name) => `S${suffix}${name}`;
const ids = {};
const tokens = {};
const programIds = {};

const as = (who) => (req) => req.set(auth(tokens[who]));

async function insertCourse(code, programCode) {
  return (await mockDb.client.query(
    `INSERT INTO courses (code, name, credits, semester, study_program_id)
     VALUES ($1, $1, 2, 1, (SELECT id FROM study_programs WHERE code = $2)) RETURNING id`,
    [code, programCode],
  )).rows[0].id;
}

beforeAll(async () => {
  mockDb = await openTestTransaction();
  for (const code of ['TRPL', 'MI']) {
    programIds[code] = (await mockDb.client.query('SELECT id FROM study_programs WHERE code = $1', [code])).rows[0].id;
  }
  ids.dept = await createUser(mockDb, { identifier: id('AD'), role: 'admin', fullName: 'Admin Jurusan' });
  ids.trpl = await createUser(mockDb, { identifier: id('AT'), role: 'admin', fullName: 'Admin TRPL', adminStudyProgramCode: 'TRPL' });
  ids.mi = await createUser(mockDb, { identifier: id('AM'), role: 'admin', fullName: 'Admin MI', adminStudyProgramCode: 'MI' });
  ids.studentTrpl = await createUser(mockDb, { identifier: id('ST'), role: 'student', fullName: 'Mhs TRPL', studyProgramCode: 'TRPL' });
  ids.studentMi = await createUser(mockDb, { identifier: id('SM'), role: 'student', fullName: 'Mhs MI', studyProgramCode: 'MI' });
  ids.lecturer = await createUser(mockDb, { identifier: id('L1'), role: 'lecturer', fullName: 'Dosen Uji' });
  ids.courseTrpl = await insertCourse(id('CT'), 'TRPL');
  ids.courseMi = await insertCourse(id('CM'), 'MI');
  ids.courseGeneral = await insertCourse(id('CG'), null);
  tokens.dept = await tokenFor(app, id('AD'));
  tokens.trpl = await tokenFor(app, id('AT'));
  tokens.mi = await tokenFor(app, id('AM'));
});
afterAll(async () => { if (mockDb) await mockDb.rollback(); });

describe('mahasiswa', () => {
  it('admin TRPL hanya melihat mahasiswa TRPL', async () => {
    const response = await as('trpl')(request(app).get(`${API}/admin/students`));
    expect(response.status).toBe(200);
    const nims = response.body.data.map((row) => row.nim);
    expect(nims).toContain(id('ST'));
    expect(nims).not.toContain(id('SM'));
  });

  it('admin TRPL membuka mahasiswa MI → 404 dan ACCESS_DENIED', async () => {
    const response = await as('trpl')(request(app).get(`${API}/admin/students/${ids.studentMi}`));
    expect(response.status).toBe(404);
    const audit = await mockDb.client.query(
      "SELECT 1 FROM audit_logs WHERE user_id = $1 AND action = 'ACCESS_DENIED' AND entity_id = $2",
      [ids.trpl, ids.studentMi],
    );
    expect(audit.rowCount).toBe(1);
  });

  it('admin TRPL tidak bisa mengubah/mereset/menonaktifkan mahasiswa MI', async () => {
    expect((await as('trpl')(request(app).put(`${API}/admin/students/${ids.studentMi}`).send({ fullName: 'X' }))).status).toBe(404);
    expect((await as('trpl')(request(app).post(`${API}/admin/users/${ids.studentMi}/reset-password`))).status).toBe(404);
    expect((await as('trpl')(request(app).post(`${API}/admin/users/${ids.studentMi}/deactivate`))).status).toBe(404);
  });

  it('admin TRPL tidak bisa menonaktifkan dosen → 403', async () => {
    const response = await as('trpl')(request(app).post(`${API}/admin/users/${ids.lecturer}/deactivate`));
    expect(response.status).toBe(403);
  });

  it('admin TRPL membuat mahasiswa: prodi lain → 404, tanpa prodi → TRPL', async () => {
    const other = await as('trpl')(request(app).post(`${API}/admin/students`)
      .send({ fullName: 'Baru', nim: id('N1'), studyProgramId: programIds.MI, cohortYear: 2025 }));
    expect(other.status).toBe(404);
    const created = await as('trpl')(request(app).post(`${API}/admin/students`)
      .send({ fullName: 'Baru', nim: id('N2'), cohortYear: 2025 }));
    expect(created.status).toBe(201);
    expect(created.body.data.studyProgram.code).toBe('TRPL');
  });

  it('admin jurusan wajib memilih prodi saat membuat mahasiswa', async () => {
    const response = await as('dept')(request(app).post(`${API}/admin/students`).send({ fullName: 'Baru', nim: id('N3'), cohortYear: 2025 }));
    expect(response.status).toBe(400);
    expect(response.body.error.details[0].field).toBe('studyProgramId');
  });

  it('gpa di body diabaikan saat membuat dan mengubah mahasiswa', async () => {
    const created = await as('dept')(request(app).post(`${API}/admin/students`)
      .send({ fullName: 'Ber IPK', nim: id('N4'), studyProgramId: programIds.TRPL, cohortYear: 2025, gpa: 3.9 }));
    expect(created.status).toBe(201);
    expect(created.body.data.gpa).toBeNull();
    const updated = await as('dept')(request(app).put(`${API}/admin/students/${created.body.data.id}`).send({ fullName: 'Ber IPK 2', gpa: 3.9 }));
    expect(updated.status).toBe(200);
    expect(updated.body.data.gpa).toBeNull();
  });

  it('admin jurusan melihat mahasiswa semua prodi', async () => {
    const response = await as('dept')(request(app).get(`${API}/admin/students`));
    const nims = response.body.data.map((row) => row.nim);
    expect(nims).toEqual(expect.arrayContaining([id('ST'), id('SM')]));
  });
});

describe('dosen dan prodi', () => {
  it('admin prodi hanya bisa membaca dosen dan prodi', async () => {
    expect((await as('trpl')(request(app).get(`${API}/admin/lecturers`))).status).toBe(200);
    expect((await as('trpl')(request(app).post(`${API}/admin/lecturers`).send({ fullName: 'D', nip: id('NP') }))).status).toBe(403);
    expect((await as('trpl')(request(app).put(`${API}/admin/lecturers/${ids.lecturer}`).send({ fullName: 'D' }))).status).toBe(403);
    expect((await as('trpl')(request(app).post(`${API}/admin/study-programs`).send({ code: 'ZZ', name: 'Z', degreeLevel: 'D3' }))).status).toBe(403);
    expect((await as('trpl')(request(app).put(`${API}/admin/study-programs/${programIds.TRPL}`).send({ code: 'TRPL', name: 'X', degreeLevel: 'D4' }))).status).toBe(403);
    expect((await as('trpl')(request(app).delete(`${API}/admin/study-programs/${programIds.MI}`))).status).toBe(403);
  });

  it('admin prodi hanya melihat prodinya di daftar prodi', async () => {
    const response = await as('trpl')(request(app).get(`${API}/admin/study-programs`));
    expect(response.body.data.map((row) => row.code)).toEqual(['TRPL']);
  });

  it('prodi baru D3 tersimpan dengan masa studi 6', async () => {
    const response = await as('dept')(request(app).post(`${API}/admin/study-programs`).send({ code: `Z${suffix}`.slice(0, 10), name: `Prodi ${suffix}`, degreeLevel: 'D3' }));
    expect(response.status).toBe(201);
    expect(response.body.data).toMatchObject({ degreeLevel: 'D3', maxSemester: 6 });
  });
});

describe('mata kuliah', () => {
  it('admin TRPL melihat MK TRPL + MK Umum, tanpa MK MI', async () => {
    const response = await as('trpl')(request(app).get(`${API}/admin/courses`));
    const courseIds = response.body.data.map((row) => row.id);
    expect(courseIds).toEqual(expect.arrayContaining([ids.courseTrpl, ids.courseGeneral]));
    expect(courseIds).not.toContain(ids.courseMi);
    expect((await as('trpl')(request(app).get(`${API}/admin/courses/${ids.courseMi}`))).status).toBe(404);
  });

  it('admin TRPL tidak bisa mengubah MK Umum (403) atau membuat MK prodi lain (404)', async () => {
    const body = { code: id('CX'), name: 'X', credits: 2, semester: 1, studyProgramId: null };
    expect((await as('trpl')(request(app).put(`${API}/admin/courses/${ids.courseGeneral}`).send(body))).status).toBe(403);
    expect((await as('trpl')(request(app).post(`${API}/admin/courses`).send({ ...body, studyProgramId: programIds.MI }))).status).toBe(404);
    expect((await as('trpl')(request(app).post(`${API}/admin/courses`).send(body))).status).toBe(403);
    const created = await as('trpl')(request(app).post(`${API}/admin/courses`).send({ ...body, studyProgramId: programIds.TRPL }));
    expect(created.status).toBe(201);
  });
});

describe('/me admin', () => {
  it('menyertakan cakupan admin', async () => {
    const trpl = await as('trpl')(request(app).get(`${API}/me`));
    expect(trpl.body.data.adminScope).toMatchObject({ scope: 'study_program', studyProgram: { code: 'TRPL' } });
    const dept = await as('dept')(request(app).get(`${API}/me`));
    expect(dept.body.data.adminScope).toMatchObject({ scope: 'department', studyProgram: null });
  });
});

describe('ringkasan dan permintaan reset', () => {
  it('admin TRPL hanya melihat permintaan reset mahasiswa TRPL', async () => {
    await mockDb.client.query("INSERT INTO password_reset_requests (user_id) VALUES ($1), ($2), ($3)", [ids.studentTrpl, ids.studentMi, ids.lecturer]);
    const response = await as('trpl')(request(app).get(`${API}/admin/password-reset-requests`));
    expect(response.body.data.map((row) => row.userId)).toEqual([ids.studentTrpl]);
    const summary = await as('trpl')(request(app).get(`${API}/admin/summary`));
    expect(summary.body.data.pendingResetRequests).toBe(1);
  });
});

describe('filter mahasiswa per prodi', () => {
  const nims = (res) => res.body.data.map((s) => s.nim);

  test('admin jurusan menyaring dengan studyProgramId', async () => {
    const res = await as('dept')(request(app).get(`${API}/admin/students?studyProgramId=${programIds.MI}`));
    expect(res.status).toBe(200);
    expect(nims(res)).toContain(id('SM'));
    expect(nims(res)).not.toContain(id('ST'));
  });

  test('admin prodi tidak bisa menembus prodi lain lewat studyProgramId', async () => {
    const res = await as('trpl')(request(app).get(`${API}/admin/students?studyProgramId=${programIds.MI}`));
    expect(res.status).toBe(200);
    expect(nims(res)).not.toContain(id('SM'));
  });

  test('studyProgramId bukan UUID → 400', async () => {
    const res = await as('dept')(request(app).get(`${API}/admin/students?studyProgramId=abc`));
    expect(res.status).toBe(400);
  });
});
