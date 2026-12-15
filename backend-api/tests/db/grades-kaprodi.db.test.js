/**
 * Fase 3: pengesahan nilai oleh Kaprodi — antrean, sahkan, kembalikan, putuskan revisi. Database uji, di-rollback.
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
  API, createUser, createPeriod, createClassGroup, createClass, createGradeBatch, createCourseGrade, tokenFor, auth,
} = require('../helpers/api-fixtures');

const suffix = Date.now().toString().slice(-6);
const id = (name) => `GK${suffix}${name}`;
const ids = {};
const tokens = {};
const sql = (text, params) => mockDb.client.query(text, params);
const as = (who, req) => req.set(auth(tokens[who]));
const A = `${API}/lecturer/grade-approvals`;

async function makeKaprodi(lecturerId, programCode) {
  await sql(
    `UPDATE lecturer_positions SET ends_on = current_date
     WHERE position = 'kaprodi' AND ends_on IS NULL AND study_program_id = (SELECT id FROM study_programs WHERE code = $1)`, [programCode],
  );
  await sql(
    `INSERT INTO lecturer_positions (lecturer_id, position, study_program_id, starts_on)
     VALUES ($1, 'kaprodi', (SELECT id FROM study_programs WHERE code = $2), current_date - 30)`, [lecturerId, programCode],
  );
}

async function classWithBatch(code, status, scores) {
  const courseId = (await sql(
    `INSERT INTO courses (code, name, credits, semester, study_program_id)
     VALUES ($1, $2, 3, 3, (SELECT id FROM study_programs WHERE code = 'TRPL')) RETURNING id`, [id(code), `MK ${code}`],
  )).rows[0].id;
  const classId = await createClass(mockDb, {
    courseId, classGroupId: ids.group, periodId: ids.period, lecturerIds: [ids.teacher], coordinatorId: ids.teacher, studentIds: [ids.s1, ids.s2],
  });
  const batchId = await createGradeBatch(mockDb, { kind: 'class', classId, studyProgramCode: 'TRPL', periodId: ids.period, status, createdBy: ids.teacher });
  const gradeIds = [];
  for (const [studentId, score] of scores) {
    gradeIds.push(await createCourseGrade(mockDb, { batchId, studentId, courseId, periodId: ids.period, score }));
  }
  return { classId, batchId, courseId, gradeIds };
}

beforeAll(async () => {
  mockDb = await openTestTransaction();
  ids.period = await createPeriod(mockDb, { startYear: 2095, term: 'ganjil', active: true });
  ids.group = await createClassGroup(mockDb, { studyProgramCode: 'TRPL', cohortYear: 2094, section: 'A' });
  ids.teacher = await createUser(mockDb, { identifier: id('LT'), role: 'lecturer', fullName: 'Dosen Pengampu' });
  ids.kTrpl = await createUser(mockDb, { identifier: id('KT'), role: 'lecturer', fullName: 'Kaprodi TRPL' });
  ids.kMi = await createUser(mockDb, { identifier: id('KM'), role: 'lecturer', fullName: 'Kaprodi MI' });
  ids.ex = await createUser(mockDb, { identifier: id('KX'), role: 'lecturer', fullName: 'Mantan Kaprodi' });
  await makeKaprodi(ids.ex, 'TRPL');
  await makeKaprodi(ids.kTrpl, 'TRPL'); // mengakhiri jabatan ids.ex
  await makeKaprodi(ids.kMi, 'MI');
  const student = (n, name) => createUser(mockDb, {
    identifier: id(`S${n}`), role: 'student', fullName: name, studyProgramCode: 'TRPL', cohortYear: 2094, classGroupId: ids.group,
  });
  ids.s1 = await student(1, 'Ani');
  ids.s2 = await student(2, 'Budi');
  ids.submitted = await classWithBatch('A', 'submitted', [[ids.s1, 85], [ids.s2, 72]]);
  ids.draft = await classWithBatch('B', 'draft', [[ids.s1, 60]]);
  ids.approved = await classWithBatch('C', 'approved', [[ids.s1, 75], [ids.s2, 50]]);
  for (const [who, code] of [['teacher', 'LT'], ['kTrpl', 'KT'], ['kMi', 'KM'], ['ex', 'KX'], ['s1', 'S1']]) tokens[who] = await tokenFor(app, id(code));
});
afterAll(async () => { if (mockDb) await mockDb.rollback(); });

describe('Antrean', () => {
  it('Kaprodi TRPL melihat batch submitted prodinya saja', async () => {
    const res = await as('kTrpl', request(app).get(A));
    expect(res.status).toBe(200);
    const batchIds = res.body.data.batches.map((b) => b.id);
    expect(batchIds).toContain(ids.submitted.batchId);
    expect(batchIds).not.toContain(ids.draft.batchId);
    expect(batchIds).not.toContain(ids.approved.batchId);
    const row = res.body.data.batches.find((b) => b.id === ids.submitted.batchId);
    expect(row).toMatchObject({ kind: 'class', studentCount: 2, class: { courseCode: id('A') }, submittedBy: 'Dosen Pengampu' });
  });

  it('Kaprodi MI tidak melihat batch TRPL dan detailnya → 404 + ACCESS_DENIED', async () => {
    const res = await as('kMi', request(app).get(A));
    expect(res.body.data.batches.map((b) => b.id)).not.toContain(ids.submitted.batchId);
    expect((await as('kMi', request(app).get(`${A}/batches/${ids.submitted.batchId}`))).status).toBe(404);
    const denied = await sql("SELECT 1 FROM audit_logs WHERE action = 'ACCESS_DENIED' AND user_id = $1", [ids.kMi]);
    expect(denied.rowCount).toBeGreaterThan(0);
  });

  it('jabatan sudah berakhir atau tanpa jabatan → 403 NOT_KAPRODI', async () => {
    for (const who of ['ex', 'teacher']) {
      const res = await as(who, request(app).get(A));
      expect(res.status).toBe(403);
      expect(res.body.error.code).toBe('NOT_KAPRODI');
    }
    expect((await as('s1', request(app).get(A))).status).toBe(403);
  });

  it('detail batch memuat nilai per mahasiswa', async () => {
    const res = await as('kTrpl', request(app).get(`${A}/batches/${ids.submitted.batchId}`));
    expect(res.status).toBe(200);
    expect(res.body.data.grades.map((g) => [g.name, g.score, g.letter])).toEqual([['Ani', 85, 'A'], ['Budi', 72, 'B']]);
  });
});

describe('Sahkan & kembalikan', () => {
  it('kembalikan tanpa catatan → 400 NOTE_REQUIRED; batch non-submitted → 409', async () => {
    const empty = await as('kTrpl', request(app).post(`${A}/batches/${ids.submitted.batchId}/return`)).send({ note: '  ' });
    expect(empty.status).toBe(400);
    expect(empty.body.error.code).toBe('NOTE_REQUIRED');
    const draft = await as('kTrpl', request(app).post(`${A}/batches/${ids.draft.batchId}/approve`));
    expect(draft.status).toBe(409);
    expect(draft.body.error.code).toBe('BATCH_NOT_SUBMITTED');
  });

  it('kembalikan dengan catatan → returned + audit', async () => {
    const res = await as('kTrpl', request(app).post(`${A}/batches/${ids.submitted.batchId}/return`)).send({ note: 'Nilai Budi terlalu rendah?' });
    expect(res.status).toBe(200);
    expect(res.body.data).toMatchObject({ status: 'returned', reviewNote: 'Nilai Budi terlalu rendah?' });
    const audit = await sql("SELECT metadata FROM audit_logs WHERE action = 'GRADE_BATCH_RETURNED' AND user_id = $1", [ids.kTrpl]);
    expect(audit.rows[0].metadata).toMatchObject({ note: 'Nilai Budi terlalu rendah?' });
  });

  it('sahkan → approved; nilai masuk transkrip mahasiswa', async () => {
    await sql("UPDATE grade_batches SET status = 'submitted' WHERE id = $1", [ids.submitted.batchId]);
    const res = await as('kTrpl', request(app).post(`${A}/batches/${ids.submitted.batchId}/approve`));
    expect(res.status).toBe(200);
    expect(res.body.data.status).toBe('approved');
    const transcript = await as('s1', request(app).get(`${API}/student/transcript`));
    expect(transcript.body.data.semesters[0].courses.map((c) => c.code)).toContain(id('A'));
    expect((await as('kTrpl', request(app).post(`${A}/batches/${ids.submitted.batchId}/approve`))).status).toBe(409);
  });

  it('detail kelas mahasiswa memuat nilai akhir hanya bila disahkan', async () => {
    const approved = await as('s1', request(app).get(`${API}/student/classes/${ids.submitted.classId}`));
    expect(approved.body.data.finalGrade).toEqual({ score: 85, letter: 'A' });
    const draft = await as('s1', request(app).get(`${API}/student/classes/${ids.draft.classId}`));
    expect(draft.body.data.finalGrade).toBeNull();
  });
});

describe('Revisi', () => {
  const revisionFor = async (gradeId, score) => (await sql(
    `INSERT INTO grade_revisions (course_grade_id, old_score, old_letter, new_score, new_letter, reason, requested_by)
     SELECT id, score, letter, $2::numeric, CASE WHEN $2::numeric >= 81 THEN 'A' WHEN $2::numeric >= 71 THEN 'B' WHEN $2::numeric >= 61 THEN 'C' WHEN $2::numeric >= 41 THEN 'D' ELSE 'E' END,
            'Nilai UAS terlewat', $3 FROM course_grades WHERE id = $1 RETURNING id`, [gradeId, score, ids.teacher],
  )).rows[0].id;

  it('antrean revisi; setujui mengubah nilai + audit dari-ke; IPK berubah', async () => {
    const budiGrade = ids.approved.gradeIds[1];
    const revisionId = await revisionFor(budiGrade, 82);
    const queue = await as('kTrpl', request(app).get(A));
    expect(queue.body.data.revisions.find((r) => r.id === revisionId))
      .toMatchObject({ student: { name: 'Budi' }, oldScore: 50, oldLetter: 'D', newScore: 82, newLetter: 'A', reason: 'Nilai UAS terlewat' });
    expect((await as('kMi', request(app).post(`${A}/revisions/${revisionId}/approve`))).status).toBe(404);

    const res = await as('kTrpl', request(app).post(`${A}/revisions/${revisionId}/approve`)).send({});
    expect(res.status).toBe(200);
    expect(res.body.data.status).toBe('approved');
    const grade = (await sql('SELECT score, letter, points FROM course_grades WHERE id = $1', [budiGrade])).rows[0];
    expect(grade).toEqual({ score: '82.0', letter: 'A', points: 4 });
    const audit = await sql("SELECT metadata FROM audit_logs WHERE action = 'GRADE_REVISED' AND user_id = $1", [ids.kTrpl]);
    expect(audit.rows[0].metadata).toMatchObject({ from: 50, to: 82 });
    expect((await as('kTrpl', request(app).post(`${A}/revisions/${revisionId}/approve`))).status).toBe(409);
  });

  it('tolak revisi tidak mengubah nilai', async () => {
    const aniGrade = ids.approved.gradeIds[0];
    const revisionId = await revisionFor(aniGrade, 95);
    const res = await as('kTrpl', request(app).post(`${A}/revisions/${revisionId}/reject`)).send({ note: 'Tidak ada bukti' });
    expect(res.status).toBe(200);
    expect(res.body.data.status).toBe('rejected');
    const grade = (await sql('SELECT score FROM course_grades WHERE id = $1', [aniGrade])).rows[0];
    expect(grade.score).toBe('75.0');
  });
});

describe('Profil dosen', () => {
  it('profil memuat jabatan aktif', async () => {
    const me = await as('kTrpl', request(app).get(`${API}/me`));
    expect(me.body.data.positions).toEqual([{ position: 'kaprodi', studyProgramCode: 'TRPL' }]);
    const plain = await as('teacher', request(app).get(`${API}/me`));
    expect(plain.body.data.positions).toEqual([]);
  });
});
