/**
 * Migrasi 11: link pertemuan kelas, jawaban teks pengumpulan, dan nilai tugas. Database uji, di-rollback.
 */
const { openTestTransaction } = require('../helpers/test-db');
const { createUser, createPeriod, createClassGroup, createClass, createSubmission } = require('../helpers/api-fixtures');

let db;
const suffix = Date.now().toString().slice(-6);
const ids = {};

async function errorCode(sql, params = []) {
  await db.client.query('SAVEPOINT m11');
  try {
    await db.client.query(sql, params);
    await db.client.query('RELEASE SAVEPOINT m11');
    return null;
  } catch (error) {
    await db.client.query('ROLLBACK TO SAVEPOINT m11');
    return error.code;
  }
}

const FILE_COLS = 'original_filename, stored_filename, mime_type, size_bytes, sha256';

beforeAll(async () => {
  db = await openTestTransaction();
  ids.period = await createPeriod(db, { startYear: 2093, term: 'ganjil', active: true });
  ids.group = await createClassGroup(db, { studyProgramCode: 'TRPL', cohortYear: 2092, section: 'A' });
  ids.l1 = await createUser(db, { identifier: `M11L${suffix}`, role: 'lecturer', fullName: 'Dosen M11' });
  ids.s1 = await createUser(db, { identifier: `M11S1${suffix}`, role: 'student', fullName: 'Mhs Satu', studyProgramCode: 'TRPL', cohortYear: 2092, classGroupId: ids.group });
  ids.s2 = await createUser(db, { identifier: `M11S2${suffix}`, role: 'student', fullName: 'Mhs Dua', studyProgramCode: 'TRPL', cohortYear: 2092, classGroupId: ids.group });
  ids.course = (await db.client.query(
    `INSERT INTO courses (code, name, credits, semester, study_program_id)
     VALUES ($1, 'MK Uji', 2, 3, (SELECT id FROM study_programs WHERE code = 'TRPL')) RETURNING id`, [`M11C${suffix}`],
  )).rows[0].id;
  ids.class = await createClass(db, {
    courseId: ids.course, classGroupId: ids.group, periodId: ids.period,
    lecturerIds: [ids.l1], coordinatorId: ids.l1, studentIds: [ids.s1, ids.s2],
  });
  ids.assignment = (await db.client.query(
    `INSERT INTO assignments (class_id, created_by, title, deadline) VALUES ($1, $2, 'Essay', now() + interval '1 day') RETURNING id`,
    [ids.class, ids.l1],
  )).rows[0].id;
});
afterAll(async () => { if (db) await db.rollback(); });

describe('Migrasi 11', () => {
  test('meeting_url hanya https', async () => {
    expect(await errorCode('UPDATE classes SET meeting_url = $2 WHERE id = $1', [ids.class, 'http://meet.example.com/x'])).toBe('23514');
    expect(await errorCode('UPDATE classes SET meeting_url = $2 WHERE id = $1', [ids.class, 'https://meet.google.com/abc-defg-hij'])).toBeNull();
    expect(await errorCode('UPDATE classes SET meeting_url = NULL WHERE id = $1', [ids.class])).toBeNull();
  });

  test('pengumpulan wajib berisi teks atau file lengkap', async () => {
    expect(await errorCode('INSERT INTO assignment_submissions (assignment_id, student_id) VALUES ($1, $2)', [ids.assignment, ids.s1])).toBe('23514');
    expect(await errorCode(`INSERT INTO assignment_submissions (assignment_id, student_id, answer_text) VALUES ($1, $2, '   ')`, [ids.assignment, ids.s1])).toBe('23514');
    expect(await errorCode(
      `INSERT INTO assignment_submissions (assignment_id, student_id, answer_text, original_filename) VALUES ($1, $2, 'isi', 'a.pdf')`,
      [ids.assignment, ids.s1],
    )).toBe('23514');
    expect(await errorCode(
      `INSERT INTO assignment_submissions (assignment_id, student_id, answer_text) VALUES ($1, $2, $3)`,
      [ids.assignment, ids.s1, 'x'.repeat(20001)],
    )).toBe('23514');
    const textOnly = await createSubmission(db, { assignmentId: ids.assignment, studentId: ids.s1, answerText: 'Jawaban essay.' });
    expect(textOnly.id).toBeTruthy();
    const fileOnly = await createSubmission(db, { assignmentId: ids.assignment, studentId: ids.s2, withFile: true });
    const row = (await db.client.query(`SELECT answer_text, ${FILE_COLS} FROM assignment_submissions WHERE id = $1`, [fileOnly.id])).rows[0];
    expect(row.answer_text).toBeNull();
    expect(row.original_filename).toBe('jawaban.pdf');
  });

  test('nilai 0–100 satu desimal, satu per tugas × mahasiswa', async () => {
    const insert = (score) => errorCode(
      `INSERT INTO assignment_grades (assignment_id, student_id, score, graded_by) VALUES ($1, $2, $3, $4)`,
      [ids.assignment, ids.s1, score, ids.l1],
    );
    expect(await insert(100.5)).toBe('23514');
    expect(await insert(-1)).toBe('23514');
    expect(await insert(87.5)).toBeNull();
    expect(await insert(90)).toBe('23505');
    expect(await errorCode(
      `INSERT INTO assignment_grades (assignment_id, student_id, score, comment, graded_by) VALUES ($1, $2, 80, $3, $4)`,
      [ids.assignment, ids.s2, 'k'.repeat(2001), ids.l1],
    )).toBe('22001');
  });
});
