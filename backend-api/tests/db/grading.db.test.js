/**
 * Fase 2A: daftar pengumpulan per mahasiswa, detail jawaban, dan nilai 0–100 oleh dosen pengampu.
 * Database uji, di-rollback.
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
  API, createUser, createPeriod, createClassGroup, createClass, createSubmission, tokenFor, auth,
} = require('../helpers/api-fixtures');

const suffix = Date.now().toString().slice(-6);
const id = (name) => `GR${suffix}${name}`;
const ids = {};
const tokens = {};
const ESSAY = 'Jawaban essay lengkap.\n\nParagraf kedua.';

const grade = (who, assignmentId, studentId, body) => request(app)
  .put(`${API}/lecturer/assignments/${assignmentId}/students/${studentId}/grade`).set(auth(tokens[who])).send(body);
const list = (who, assignmentId) => request(app).get(`${API}/lecturer/assignments/${assignmentId}/submissions`).set(auth(tokens[who]));
async function newAssignment(title, deadline) {
  return (await mockDb.client.query(
    `INSERT INTO assignments (class_id, created_by, title, deadline) VALUES ($1, $2, $3, ${deadline}) RETURNING id`,
    [ids.class, ids.l1, title],
  )).rows[0].id;
}

beforeAll(async () => {
  mockDb = await openTestTransaction();
  const period = await createPeriod(mockDb, { startYear: 2096, term: 'ganjil', active: true });
  const group = await createClassGroup(mockDb, { studyProgramCode: 'TRPL', cohortYear: 2095, section: 'A' });
  ids.l1 = await createUser(mockDb, { identifier: id('L1'), role: 'lecturer', fullName: 'Dosen Koordinator' });
  ids.l2 = await createUser(mockDb, { identifier: id('L2'), role: 'lecturer', fullName: 'Dosen Tim' });
  ids.l3 = await createUser(mockDb, { identifier: id('L3'), role: 'lecturer', fullName: 'Dosen Luar' });
  const student = (n, name) => createUser(mockDb, {
    identifier: id(`S${n}`), role: 'student', fullName: name, studyProgramCode: 'TRPL', cohortYear: 2095, classGroupId: group,
  });
  ids.s1 = await student(1, 'Ani Mengumpulkan');
  ids.s2 = await student(2, 'Budi Belum');
  ids.s3 = await student(3, 'Cici Dikeluarkan');
  ids.outsider = await student(4, 'Dedi Bukan Anggota');
  const course = (await mockDb.client.query(
    `INSERT INTO courses (code, name, credits, semester, study_program_id)
     VALUES ($1, 'MK Nilai', 2, 3, (SELECT id FROM study_programs WHERE code = 'TRPL')) RETURNING id`, [id('C')],
  )).rows[0].id;
  ids.class = await createClass(mockDb, {
    courseId: course, classGroupId: group, periodId: period, lecturerIds: [ids.l1, ids.l2], coordinatorId: ids.l1,
    studentIds: [ids.s1, ids.s2, ids.s3],
  });
  ids.open = await newAssignment('Masih buka', "now() + interval '1 day'");
  ids.closed = await newAssignment('Sudah tutup', "now() - interval '1 day'");
  ids.sub1 = (await createSubmission(mockDb, { assignmentId: ids.open, studentId: ids.s1, answerText: ESSAY, withFile: true })).id;
  await createSubmission(mockDb, { assignmentId: ids.open, studentId: ids.s3, answerText: 'Jawaban Cici' });
  await mockDb.client.query('UPDATE class_members SET removed_at = now() WHERE class_id = $1 AND student_id = $2', [ids.class, ids.s3]);
  for (const who of ['L1', 'L2', 'L3', 'S1']) tokens[who.toLowerCase()] = await tokenFor(app, id(who));
});
afterAll(async () => { if (mockDb) await mockDb.rollback(); });

describe('Daftar pengumpulan per mahasiswa', () => {
  test('memuat anggota yang belum mengumpulkan, anggota dikeluarkan yang punya kiriman, dan ringkasan', async () => {
    const res = await list('l1', ids.open);
    expect(res.status).toBe(200);
    const byName = Object.fromEntries(res.body.data.students.map((row) => [row.name, row]));
    expect(Object.keys(byName).sort()).toEqual(['Ani Mengumpulkan', 'Budi Belum', 'Cici Dikeluarkan']);
    expect(byName['Ani Mengumpulkan'].submission).toMatchObject({ id: ids.sub1, hasAnswer: true, file: { filename: 'jawaban.pdf' } });
    expect(byName['Budi Belum'].submission).toBeNull();
    expect(byName['Budi Belum'].grade).toBeNull();
    expect(byName['Cici Dikeluarkan'].removed).toBe(true);
    expect(res.body.data.summary).toEqual({ memberCount: 2, submittedCount: 2, gradedCount: 0 });
    expect(JSON.stringify(res.body)).not.toContain('Jawaban essay lengkap');
  });

  test('detail satu mahasiswa memuat jawaban teks lengkap', async () => {
    const res = await request(app).get(`${API}/lecturer/assignments/${ids.open}/students/${ids.s1}`).set(auth(tokens.l2));
    expect(res.status).toBe(200);
    expect(res.body.data).toMatchObject({
      student: { id: ids.s1, name: 'Ani Mengumpulkan' },
      submission: { id: ids.sub1, answerText: ESSAY, file: { filename: 'jawaban.pdf' } },
      grade: null,
    });
  });

  test('detail mahasiswa bukan anggota → 404', async () => {
    const res = await request(app).get(`${API}/lecturer/assignments/${ids.open}/students/${ids.outsider}`).set(auth(tokens.l1));
    expect(res.status).toBe(404);
  });
});

describe('Menyimpan nilai', () => {
  test('dosen tim menilai 87.5 + komentar; mahasiswa melihatnya; audit tercatat', async () => {
    const res = await grade('l2', ids.open, ids.s1, { score: 87.5, comment: 'Bagus, perjelas contoh.' });
    expect(res.status).toBe(200);
    expect(res.body.data).toMatchObject({ score: 87.5, comment: 'Bagus, perjelas contoh.' });
    const row = (await mockDb.client.query(
      'SELECT submission_id, graded_by FROM assignment_grades WHERE assignment_id = $1 AND student_id = $2', [ids.open, ids.s1],
    )).rows[0];
    expect(row).toEqual({ submission_id: ids.sub1, graded_by: ids.l2 });
    const studentView = await request(app).get(`${API}/student/assignments/${ids.open}`).set(auth(tokens.s1));
    expect(studentView.body.data.grade).toMatchObject({ score: 87.5, comment: 'Bagus, perjelas contoh.' });
    expect((await list('l1', ids.open)).body.data.summary.gradedCount).toBe(1);
  });

  test('mengubah nilai = upsert; audit GRADE_SAVED {from, to} tanpa komentar', async () => {
    expect((await grade('l1', ids.open, ids.s1, { score: 90 })).status).toBe(200);
    const audits = (await mockDb.client.query(
      `SELECT metadata FROM audit_logs WHERE action = 'GRADE_SAVED' AND entity_id = $1 ORDER BY created_at, id`, [ids.open],
    )).rows.map((row) => row.metadata);
    expect(audits).toEqual([
      { studentId: ids.s1, from: null, to: 87.5 },
      { studentId: ids.s1, from: 87.5, to: 90 },
    ]);
    const studentView = await request(app).get(`${API}/student/assignments/${ids.open}`).set(auth(tokens.s1));
    expect(studentView.body.data.grade).toMatchObject({ score: 90, comment: null });
  });

  test.each([[101], [-1], [87.55], ['90'], [null]])('skor tidak valid %p → 400', async (score) => {
    const res = await grade('l1', ids.open, ids.s1, { score });
    expect(res.status).toBe(400);
    expect(res.body.error.code).toBe('VALIDATION_ERROR');
  });

  test('komentar > 2.000 karakter → 400', async () => {
    expect((await grade('l1', ids.open, ids.s1, { score: 80, comment: 'k'.repeat(2001) })).status).toBe(400);
  });

  test('tanpa kiriman sebelum deadline → NOT_SUBMITTED_YET; setelah deadline boleh 0', async () => {
    const early = await grade('l1', ids.open, ids.s2, { score: 0 });
    expect(early.status).toBe(400);
    expect(early.body.error.code).toBe('NOT_SUBMITTED_YET');
    const late = await grade('l1', ids.closed, ids.s2, { score: 0, comment: 'Tidak mengumpulkan.' });
    expect(late.status).toBe(200);
    const row = (await mockDb.client.query(
      'SELECT submission_id FROM assignment_grades WHERE assignment_id = $1 AND student_id = $2', [ids.closed, ids.s2],
    )).rows[0];
    expect(row.submission_id).toBeNull();
  });

  test('anggota dikeluarkan yang punya kiriman tetap bisa dinilai; tanpa kiriman → 404', async () => {
    expect((await grade('l1', ids.open, ids.s3, { score: 70 })).status).toBe(200);
    expect((await grade('l1', ids.closed, ids.s3, { score: 0 })).status).toBe(404);
  });

  test('bukan anggota → 404; dosen luar → 404 + ACCESS_DENIED; mahasiswa → 403', async () => {
    expect((await grade('l1', ids.open, ids.outsider, { score: 50 })).status).toBe(404);
    expect((await grade('l3', ids.open, ids.s1, { score: 50 })).status).toBe(404);
    const audit = await mockDb.client.query(
      `SELECT 1 FROM audit_logs WHERE action = 'ACCESS_DENIED' AND user_id = $1 AND entity_id = $2`, [ids.l3, ids.open],
    );
    expect(audit.rowCount).toBe(1);
    expect((await list('l3', ids.open)).status).toBe(404);
    expect((await grade('s1', ids.open, ids.s1, { score: 100 })).status).toBe(403);
  });
});
