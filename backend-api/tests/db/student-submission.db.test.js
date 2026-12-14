/**
 * Fase 2A: pengumpulan teks dan/atau file, hanya satu kali (409 ALREADY_SUBMITTED). Database uji, di-rollback.
 */
const fs = require('fs/promises');
const path = require('path');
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

const UPLOADS = path.resolve(__dirname, '../../uploads');
const suffix = Date.now().toString().slice(-6);
const id = (name) => `SB${suffix}${name}`;
const ids = {};
const tokens = {};
const PDF = Buffer.from(`%PDF-1.7 jawaban ${suffix}`);
const ESSAY = 'Paragraf satu.\n\nParagraf dua — dengan karakter UTF-8.';

const post = (who, assignmentId) => request(app).post(`${API}/student/assignments/${assignmentId}/submissions`).set(auth(tokens[who]));
async function newAssignment(title, deadline = "now() + interval '1 day'") {
  return (await mockDb.client.query(
    `INSERT INTO assignments (class_id, created_by, title, deadline) VALUES ($1, $2, $3, ${deadline}) RETURNING id`,
    [ids.class, ids.lecturer, title],
  )).rows[0].id;
}
async function storedFiles(assignmentId) {
  const rows = await mockDb.client.query(
    'SELECT stored_filename FROM assignment_submissions WHERE assignment_id = $1 AND stored_filename IS NOT NULL', [assignmentId],
  );
  return rows.rows.map((row) => row.stored_filename);
}

beforeAll(async () => {
  mockDb = await openTestTransaction();
  const period = await createPeriod(mockDb, { startYear: 2095, term: 'ganjil', active: true });
  const group = await createClassGroup(mockDb, { studyProgramCode: 'TRPL', cohortYear: 2094, section: 'A' });
  ids.lecturer = await createUser(mockDb, { identifier: id('L'), role: 'lecturer', fullName: 'Dosen' });
  for (const n of [1, 2, 3, 4, 5, 6]) {
    ids[`s${n}`] = await createUser(mockDb, {
      identifier: id(`S${n}`), role: 'student', fullName: `Mhs ${n}`, studyProgramCode: 'TRPL', cohortYear: 2094, classGroupId: group,
    });
  }
  const course = (await mockDb.client.query(
    `INSERT INTO courses (code, name, credits, semester, study_program_id)
     VALUES ($1, 'MK Kirim', 2, 3, (SELECT id FROM study_programs WHERE code = 'TRPL')) RETURNING id`, [id('C')],
  )).rows[0].id;
  ids.class = await createClass(mockDb, {
    courseId: course, classGroupId: group, periodId: period, lecturerIds: [ids.lecturer], coordinatorId: ids.lecturer,
    studentIds: [ids.s1, ids.s2, ids.s3, ids.s4, ids.s5, ids.s6],
  });
  ids.task = await newAssignment('Essay');
  ids.race = await newAssignment('Balapan');
  ids.late = await newAssignment('Lewat', "now() - interval '1 hour'");
  for (const n of [1, 2, 3, 4, 5, 6]) tokens[`s${n}`] = await tokenFor(app, id(`S${n}`));
});
afterAll(async () => {
  const stored = await mockDb.client.query(
    `SELECT s.stored_filename FROM assignment_submissions s JOIN assignments a ON a.id = s.assignment_id
     WHERE a.class_id = $1 AND s.stored_filename IS NOT NULL`, [ids.class],
  );
  await Promise.all(stored.rows.map((row) => fs.rm(path.join(UPLOADS, row.stored_filename), { force: true })));
  if (mockDb) await mockDb.rollback();
});

describe('Pengumpulan sekali: teks dan/atau file', () => {
  test('teks saja → 201; detail tugas memuat jawaban', async () => {
    const res = await post('s1', ids.task).field('answerText', ESSAY);
    expect(res.status).toBe(201);
    expect(res.body.data).toMatchObject({ answerText: ESSAY, file: null });
    const detail = await request(app).get(`${API}/student/assignments/${ids.task}`).set(auth(tokens.s1));
    expect(detail.body.data.submission).toMatchObject({ answerText: ESSAY, file: null });
    expect(detail.body.data.submission.submittedAt).toBeTruthy();
    expect(detail.body.data.grade).toBeNull();
    const audit = await mockDb.client.query(
      `SELECT metadata FROM audit_logs WHERE action = 'SUBMISSION_UPLOADED' AND user_id = $1 AND entity_id = $2`, [ids.s1, ids.task],
    );
    expect(audit.rows[0].metadata).toEqual({ hasAnswer: true, hasFile: false });
  });

  test('file saja → 201', async () => {
    const res = await post('s2', ids.task).attach('file', PDF, { filename: 'jawaban.pdf', contentType: 'application/pdf' });
    expect(res.status).toBe(201);
    expect(res.body.data.file).toMatchObject({ filename: 'jawaban.pdf', sizeBytes: PDF.length });
    expect(res.body.data.answerText).toBeNull();
  });

  test('teks + file → 201', async () => {
    const res = await post('s3', ids.task).field('answerText', 'Ringkasan.')
      .attach('file', PDF, { filename: 'lampiran.pdf', contentType: 'application/pdf' });
    expect(res.status).toBe(201);
    expect(res.body.data).toMatchObject({ answerText: 'Ringkasan.', file: { filename: 'lampiran.pdf' } });
  });

  test('kosong atau hanya spasi → 400 SUBMISSION_EMPTY', async () => {
    expect((await post('s4', ids.task)).body.error.code).toBe('SUBMISSION_EMPTY');
    const spaces = await post('s4', ids.task).field('answerText', '   \n ');
    expect(spaces.status).toBe(400);
    expect(spaces.body.error.code).toBe('SUBMISSION_EMPTY');
  });

  test('jawaban > 20.000 karakter → 400', async () => {
    const res = await post('s4', ids.task).field('answerText', 'x'.repeat(20001));
    expect(res.status).toBe(400);
    expect(res.body.error.code).toBe('VALIDATION_ERROR');
  });

  test('kirim kedua → 409 ALREADY_SUBMITTED dan tidak ada file baru', async () => {
    const before = await storedFiles(ids.task);
    const res = await post('s1', ids.task).attach('file', PDF, { filename: 'kedua.pdf', contentType: 'application/pdf' });
    expect(res.status).toBe(409);
    expect(res.body.error.code).toBe('ALREADY_SUBMITTED');
    expect(await storedFiles(ids.task)).toEqual(before);
  });

  test('kiriman lama berversi (sebelum 2A) dihitung sudah mengumpulkan', async () => {
    await createSubmission(mockDb, { assignmentId: ids.task, studentId: ids.s5, withFile: true, isLatest: false });
    await createSubmission(mockDb, { assignmentId: ids.task, studentId: ids.s5, withFile: true, isLatest: true });
    const res = await post('s5', ids.task).field('answerText', 'Coba lagi');
    expect(res.status).toBe(409);
    expect(res.body.error.code).toBe('ALREADY_SUBMITTED');
  });

  test('deadline lewat → 400 DEADLINE_PASSED', async () => {
    const res = await post('s6', ids.late).field('answerText', 'Terlambat');
    expect(res.status).toBe(400);
    expect(res.body.error.code).toBe('DEADLINE_PASSED');
  });

  // Harness uji memakai satu koneksi bersama, jadi kedua request tidak benar-benar paralel di database
  // (rollback savepoint request yang kalah ikut membatalkan insert pemenang). Yang diuji: tepat satu 201 dan satu 409.
  // Di produksi tiap request memakai koneksi sendiri dan indeks unik `uq_submission_latest` menjamin satu baris.
  test('dua kiriman bersamaan → satu 201, satu 409', async () => {
    const before = new Set(await fs.readdir(UPLOADS));
    const send = () => post('s6', ids.race).attach('file', PDF, { filename: 'paralel.pdf', contentType: 'application/pdf' });
    const statuses = (await Promise.all([send(), send()])).map((res) => res.status).sort();
    expect(statuses).toEqual([201, 409]);
    const created = (await fs.readdir(UPLOADS)).filter((name) => !before.has(name));
    await Promise.all(created.map((name) => fs.rm(path.join(UPLOADS, name), { force: true })));
  });
});
