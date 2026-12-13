/**
 * Rombel, dosen wali, dan semester otomatis mahasiswa (database uji, di-rollback).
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
const { API, createUser, createPeriod, tokenFor, auth } = require('../helpers/api-fixtures');

const suffix = Date.now().toString().slice(-6);
const id = (name) => `R${suffix}${name}`;
const ids = {};
const tokens = {};
const as = (who) => (req) => req.set(auth(tokens[who]));

// Angkatan unik agar tidak bentrok dengan data lain di database uji.
const COHORT = 2085;

beforeAll(async () => {
  mockDb = await openTestTransaction();
  await createPeriod(mockDb, { startYear: COHORT + 1, term: 'ganjil', active: true });
  await createUser(mockDb, { identifier: id('AD'), role: 'admin', fullName: 'Admin Jurusan' });
  await createUser(mockDb, { identifier: id('AT'), role: 'admin', fullName: 'Admin TRPL', adminStudyProgramCode: 'TRPL' });
  await createUser(mockDb, { identifier: id('AM'), role: 'admin', fullName: 'Admin MI', adminStudyProgramCode: 'MI' });
  ids.advisor = await createUser(mockDb, { identifier: id('L1'), role: 'lecturer', fullName: 'Dosen Wali' });
  ids.programTrpl = (await mockDb.client.query("SELECT id FROM study_programs WHERE code = 'TRPL'")).rows[0].id;
  tokens.dept = await tokenFor(app, id('AD'));
  tokens.trpl = await tokenFor(app, id('AT'));
  tokens.mi = await tokenFor(app, id('AM'));
});
afterAll(async () => { if (mockDb) await mockDb.rollback(); });

describe('rombel', () => {
  it('admin TRPL membuat rombel; section dibesarkan, nama & semester dihitung', async () => {
    const response = await as('trpl')(request(app).post(`${API}/admin/class-groups`)
      .send({ cohortYear: COHORT, section: 'a', advisorLecturerId: ids.advisor }));
    expect(response.status).toBe(201);
    expect(response.body.data).toMatchObject({
      section: 'A', cohortYear: COHORT, name: 'TRPL 3A', semester: 3, semesterStatus: 'normal',
      studyProgram: { code: 'TRPL' }, advisor: { id: ids.advisor, name: 'Dosen Wali' }, studentCount: 0,
    });
    ids.group = response.body.data.id;
  });

  it('rombel duplikat → 409 CLASS_GROUP_EXISTS', async () => {
    const response = await as('trpl')(request(app).post(`${API}/admin/class-groups`).send({ cohortYear: COHORT, section: 'A' }));
    expect(response.status).toBe(409);
    expect(response.body.error.code).toBe('CLASS_GROUP_EXISTS');
  });

  it('dosen wali bukan dosen → 400 di field advisorLecturerId', async () => {
    const response = await as('trpl')(request(app).post(`${API}/admin/class-groups`)
      .send({ cohortYear: COHORT, section: 'B', advisorLecturerId: ids.programTrpl }));
    expect(response.status).toBe(400);
    expect(response.body.error.details[0].field).toBe('advisorLecturerId');
  });

  it('admin MI tidak bisa membuka rombel TRPL → 404', async () => {
    expect((await as('mi')(request(app).get(`${API}/admin/class-groups/${ids.group}`))).status).toBe(404);
    const list = await as('mi')(request(app).get(`${API}/admin/class-groups`));
    expect(list.body.data.map((row) => row.id)).not.toContain(ids.group);
  });

  it('mengosongkan dosen wali dengan null', async () => {
    const response = await as('trpl')(request(app).put(`${API}/admin/class-groups/${ids.group}`).send({ advisorLecturerId: null }));
    expect(response.status).toBe(200);
    expect(response.body.data.advisor).toBeNull();
  });
});

describe('mahasiswa dan semester', () => {
  it('mahasiswa dibuat di rombel; detail memuat semester dan nama rombel', async () => {
    const response = await as('trpl')(request(app).post(`${API}/admin/students`)
      .send({ fullName: 'Ani', nim: id('S1'), cohortYear: COHORT, classGroupId: ids.group }));
    expect(response.status).toBe(201);
    expect(response.body.data).toMatchObject({
      cohortYear: COHORT, classGroup: { id: ids.group, name: 'TRPL 3A' }, status: 'aktif', semesterAdjustment: 0, semester: 3,
    });
    ids.student = response.body.data.id;
  });

  it('angkatan wajib saat membuat mahasiswa', async () => {
    const response = await as('trpl')(request(app).post(`${API}/admin/students`).send({ fullName: 'Tanpa Angkatan', nim: id('S0') }));
    expect(response.status).toBe(400);
    expect(response.body.error.details[0].field).toBe('cohortYear');
  });

  it('penyesuaian cuti −1 → semester 2', async () => {
    const response = await as('trpl')(request(app).put(`${API}/admin/students/${ids.student}`)
      .send({ status: 'cuti', semesterAdjustment: -1 }));
    expect(response.status).toBe(200);
    expect(response.body.data).toMatchObject({ status: 'cuti', semester: 2 });
  });

  it('rombel beda angkatan → 400 di field classGroupId', async () => {
    const created = await as('trpl')(request(app).post(`${API}/admin/students`)
      .send({ fullName: 'Budi', nim: id('S2'), cohortYear: COHORT - 1, classGroupId: ids.group }));
    expect(created.status).toBe(400);
    expect(created.body.error.details[0].field).toBe('classGroupId');
  });

  it('detail rombel memuat mahasiswa; hapus rombel berisi → 409', async () => {
    const detail = await as('trpl')(request(app).get(`${API}/admin/class-groups/${ids.group}`));
    expect(detail.body.data.students).toEqual([expect.objectContaining({ id: ids.student, nim: id('S1'), status: 'cuti', semester: 2 })]);
    const deleted = await as('trpl')(request(app).delete(`${API}/admin/class-groups/${ids.group}`));
    expect(deleted.status).toBe(409);
    expect(deleted.body.error.code).toBe('CLASS_GROUP_IN_USE');
  });

  it('status massal lulus mengubah semua mahasiswa rombel', async () => {
    await as('trpl')(request(app).post(`${API}/admin/students`).send({ fullName: 'Caca', nim: id('S3'), cohortYear: COHORT, classGroupId: ids.group }));
    const response = await as('trpl')(request(app).post(`${API}/admin/class-groups/${ids.group}/status`).send({ status: 'lulus' }));
    expect(response.status).toBe(200);
    expect(response.body.data).toEqual({ status: 'lulus', count: 2 });
    const rows = await mockDb.client.query('SELECT DISTINCT status FROM students WHERE class_group_id = $1', [ids.group]);
    expect(rows.rows).toEqual([{ status: 'lulus' }]);
  });

  it('tanpa periode aktif: semester null dan nama memakai angkatan', async () => {
    await mockDb.client.query('UPDATE academic_periods SET is_active = false');
    const response = await as('trpl')(request(app).get(`${API}/admin/class-groups/${ids.group}`));
    expect(response.status).toBe(200);
    expect(response.body.data).toMatchObject({ semester: null, semesterStatus: null, name: `TRPL ${COHORT}-A` });
    const student = await as('trpl')(request(app).get(`${API}/admin/students/${ids.student}`));
    expect(student.status).toBe(200);
    expect(student.body.data.semester).toBeNull();
  });
});
