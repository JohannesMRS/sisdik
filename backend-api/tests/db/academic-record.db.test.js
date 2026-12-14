/**
 * Fase 3: transkrip & IPK dihitung dari nilai yang disahkan; dipakai profil, admin, dan dosen wali. Database uji, di-rollback.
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
const {
  API, DEFAULT_PASSWORD, createUser, createPeriod, createClassGroup, createGradeBatch, createCourseGrade, tokenFor, auth,
} = require('../helpers/api-fixtures');

const suffix = Date.now().toString().slice(-6);
const id = (name) => `AR${suffix}${name}`;
const ids = {};
const tokens = {};
const sql = (text, params) => mockDb.client.query(text, params);
const course = async (code, credits) => (await sql(
  `INSERT INTO courses (code, name, credits, semester, study_program_id)
   VALUES ($1, $2, $3, 1, (SELECT id FROM study_programs WHERE code = 'TRPL')) RETURNING id`, [id(code), `MK ${code}`, credits],
)).rows[0].id;

beforeAll(async () => {
  mockDb = await openTestTransaction();
  ids.p1 = await createPeriod(mockDb, { startYear: 2090, term: 'ganjil' });
  ids.p2 = await createPeriod(mockDb, { startYear: 2090, term: 'genap' });
  const group = await createClassGroup(mockDb, { studyProgramCode: 'TRPL', cohortYear: 2090, section: 'A' });
  ids.lecturer = await createUser(mockDb, { identifier: id('L'), role: 'lecturer', fullName: 'Dosen Wali' });
  await sql('UPDATE class_groups SET advisor_lecturer_id = $1 WHERE id = $2', [ids.lecturer, group]);
  ids.s1 = await createUser(mockDb, { identifier: id('S1'), role: 'student', fullName: 'Ani', studyProgramCode: 'TRPL', cohortYear: 2090, classGroupId: group });
  ids.s2 = await createUser(mockDb, { identifier: id('S2'), role: 'student', fullName: 'Budi', studyProgramCode: 'TRPL', cohortYear: 2090, classGroupId: group });
  ids.admin = await createUser(mockDb, { identifier: id('ADM'), role: 'admin', fullName: 'Admin Jurusan' });
  const [x, y, z, w] = [await course('X', 3), await course('Y', 2), await course('Z', 4), await course('W', 2)];
  const approved1 = await createGradeBatch(mockDb, { kind: 'import', studyProgramCode: 'TRPL', status: 'approved', createdBy: ids.admin });
  const approved2 = await createGradeBatch(mockDb, { kind: 'import', studyProgramCode: 'TRPL', status: 'approved', createdBy: ids.admin });
  const pending = await createGradeBatch(mockDb, { kind: 'import', studyProgramCode: 'TRPL', status: 'submitted', createdBy: ids.admin });
  // Semester 1: X=A (3 SKS), Y=E (2 SKS). Semester 2: X diulang C, Z=B (4 SKS, huruf saja). W belum disahkan.
  await createCourseGrade(mockDb, { batchId: approved1, studentId: ids.s1, courseId: x, periodId: ids.p1, score: 90, source: 'import' });
  await createCourseGrade(mockDb, { batchId: approved1, studentId: ids.s1, courseId: y, periodId: ids.p1, score: 30, source: 'import' });
  await createCourseGrade(mockDb, { batchId: approved2, studentId: ids.s1, courseId: x, periodId: ids.p2, score: 65, source: 'import' });
  await createCourseGrade(mockDb, { batchId: approved2, studentId: ids.s1, courseId: z, periodId: ids.p2, letter: 'B', source: 'import' });
  await createCourseGrade(mockDb, { batchId: pending, studentId: ids.s1, courseId: w, periodId: ids.p2, score: 95, source: 'import' });
  tokens.s1 = await tokenFor(app, id('S1'));
  tokens.s2 = await tokenFor(app, id('S2'));
  tokens.lecturer = await tokenFor(app, id('L'));
  tokens.admin = await tokenFor(app, id('ADM'));
});
afterAll(async () => { if (mockDb) await mockDb.rollback(); });

describe('Transkrip mahasiswa', () => {
  it('IPS per semester, IPK, MK diulang memakai periode terbaru, nilai belum disahkan tidak tampil', async () => {
    const res = await request(app).get(`${API}/student/transcript`).set(auth(tokens.s1));
    expect(res.status).toBe(200);
    const { data } = res.body;
    // IPS1 = (4×3 + 0×2) ÷ 5 = 2,40; IPS2 = (2×3 + 3×4) ÷ 7 = 2,57; IPK = (C×3 + E×2 + B×4) ÷ 9 = 18 ÷ 9 = 2,00.
    expect(data.gpa).toBe(2);
    expect(data.totalCredits).toBe(9);
    expect(data.semesters.map((s) => [s.period.label, s.ips, s.credits])).toEqual([
      ['2090/2091 Ganjil', 2.4, 5],
      ['2090/2091 Genap', 2.57, 7],
    ]);
    const first = data.semesters[0].courses.find((c) => c.code === id('X'));
    expect(first).toMatchObject({ credits: 3, score: 90, letter: 'A', points: 4, source: 'import', repeated: true });
    const zCourse = data.semesters[1].courses.find((c) => c.code === id('Z'));
    expect(zCourse).toMatchObject({ score: null, letter: 'B', repeated: false });
    expect(JSON.stringify(data)).not.toContain(id('W'));
  });

  it('mahasiswa tanpa nilai: IPK null, SKS 0, tanpa semester', async () => {
    const res = await request(app).get(`${API}/student/transcript`).set(auth(tokens.s2));
    expect(res.body.data).toEqual({ gpa: null, totalCredits: 0, semesters: [] });
  });

  it('dosen tidak bisa memakai rute transkrip mahasiswa', async () => {
    expect((await request(app).get(`${API}/student/transcript`).set(auth(tokens.lecturer))).status).toBe(403);
  });
});

describe('IPK hitung dipakai di tempat lain', () => {
  it('profil /me dan login memuat IPK & SKS hitung', async () => {
    const me = await request(app).get(`${API}/me`).set(auth(tokens.s1));
    expect(me.body.data).toMatchObject({ gpa: 2, totalCredits: 9 });
    const login = await request(app).post(`${API}/auth/login`).send({ identifier: id('S1'), password: DEFAULT_PASSWORD });
    expect(login.body.data.user).toMatchObject({ gpa: 2, totalCredits: 9 });
  });

  it('admin melihat IPK hitung di detail dan daftar mahasiswa', async () => {
    const detail = await request(app).get(`${API}/admin/students/${ids.s1}`).set(auth(tokens.admin));
    expect(detail.body.data).toMatchObject({ gpa: 2, totalCredits: 9 });
    const list = await request(app).get(`${API}/admin/students?q=${id('S')}`).set(auth(tokens.admin));
    expect(list.body.data.find((s) => s.id === ids.s1)).toMatchObject({ gpa: 2 });
  });

  it('dosen wali melihat IPK & SKS mahasiswa perwalian', async () => {
    const res = await request(app).get(`${API}/lecturer/advisees`).set(auth(tokens.lecturer));
    const students = res.body.data[0].students;
    expect(students.find((s) => s.nim === id('S1'))).toMatchObject({ gpa: 2, totalCredits: 9 });
    expect(students.find((s) => s.nim === id('S2'))).toMatchObject({ gpa: null, totalCredits: 0 });
  });
});
