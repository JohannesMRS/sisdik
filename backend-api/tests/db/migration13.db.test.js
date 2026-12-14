/**
 * Migrasi 13: batch nilai, nilai MK, revisi; students.gpa dihapus. Database uji, di-rollback.
 */
const { openTestTransaction } = require('../helpers/test-db');
const {
  createUser, createPeriod, createClassGroup, createClass, createGradeBatch, createCourseGrade,
} = require('../helpers/api-fixtures');

let db;
const suffix = Date.now().toString().slice(-6);
const ids = {};

async function errorCode(sql, params = []) {
  await db.client.query('SAVEPOINT m13');
  try {
    await db.client.query(sql, params);
    await db.client.query('RELEASE SAVEPOINT m13');
    return null;
  } catch (error) {
    await db.client.query('ROLLBACK TO SAVEPOINT m13');
    return error.code;
  }
}

beforeAll(async () => {
  db = await openTestTransaction();
  ids.period = await createPeriod(db, { startYear: 2097, term: 'ganjil', active: true });
  ids.group = await createClassGroup(db, { studyProgramCode: 'TRPL', cohortYear: 2096, section: 'A' });
  ids.l1 = await createUser(db, { identifier: `M13L${suffix}`, role: 'lecturer', fullName: 'Dosen M13' });
  ids.s1 = await createUser(db, { identifier: `M13S${suffix}`, role: 'student', fullName: 'Mhs', studyProgramCode: 'TRPL', cohortYear: 2096, classGroupId: ids.group });
  ids.course = (await db.client.query(
    `INSERT INTO courses (code, name, credits, semester, study_program_id)
     VALUES ($1, 'MK Nilai', 3, 3, (SELECT id FROM study_programs WHERE code = 'TRPL')) RETURNING id`, [`M13C${suffix}`],
  )).rows[0].id;
  ids.class = await createClass(db, {
    courseId: ids.course, classGroupId: ids.group, periodId: ids.period,
    lecturerIds: [ids.l1], coordinatorId: ids.l1, studentIds: [ids.s1],
  });
  ids.batch = await createGradeBatch(db, { kind: 'class', classId: ids.class, studyProgramCode: 'TRPL', periodId: ids.period, status: 'approved', createdBy: ids.l1 });
  ids.grade = await createCourseGrade(db, { batchId: ids.batch, studentId: ids.s1, courseId: ids.course, periodId: ids.period, score: 85 });
});
afterAll(async () => { if (db) await db.rollback(); });

it('fixture menghitung huruf dan bobot dari angka', async () => {
  const row = (await db.client.query('SELECT score, letter, points, source FROM course_grades WHERE id = $1', [ids.grade])).rows[0];
  expect(row).toEqual({ score: '85.0', letter: 'A', points: 4, source: 'class' });
});

it('satu batch kelas per kelas', async () => {
  expect(await errorCode(
    `INSERT INTO grade_batches (kind, class_id, study_program_id, academic_period_id, created_by)
     VALUES ('class', $1, (SELECT id FROM study_programs WHERE code = 'TRPL'), $2, $3)`, [ids.class, ids.period, ids.l1],
  )).toBe('23505');
});

it('batch kelas wajib punya kelas; status di luar daftar ditolak', async () => {
  const program = "(SELECT id FROM study_programs WHERE code = 'TRPL')";
  expect(await errorCode(`INSERT INTO grade_batches (kind, study_program_id, created_by) VALUES ('class', ${program}, $1)`, [ids.l1])).toBe('23514');
  expect(await errorCode(`INSERT INTO grade_batches (kind, study_program_id, status, created_by) VALUES ('import', ${program}, 'locked', $1)`, [ids.l1])).toBe('23514');
});

it('nilai ganda (mahasiswa, MK, periode) ditolak', async () => {
  expect(await errorCode(
    `INSERT INTO course_grades (batch_id, student_id, course_id, academic_period_id, score, letter, points, source)
     VALUES ($1, $2, $3, $4, 70, 'C', 2, 'class')`, [ids.batch, ids.s1, ids.course, ids.period],
  )).toBe('23505');
});

it('angka > 100, huruf F, dan bobot tak cocok ditolak', async () => {
  const other = await createPeriod(db, { startYear: 2096, term: 'genap' });
  const insert = (score, letter, points) => errorCode(
    `INSERT INTO course_grades (batch_id, student_id, course_id, academic_period_id, score, letter, points, source)
     VALUES ($1, $2, $3, $4, $5, $6, $7, 'import')`, [ids.batch, ids.s1, ids.course, other, score, letter, points],
  );
  expect(await insert(100.5, 'A', 4)).toBe('23514');
  expect(await insert(null, 'F', 0)).toBe('23514');
  expect(await insert(null, 'A', 3)).toBe('23514');
});

it('hanya satu revisi pending per nilai', async () => {
  const revise = () => errorCode(
    `INSERT INTO grade_revisions (course_grade_id, old_score, old_letter, new_score, new_letter, reason, requested_by)
     VALUES ($1, 85, 'A', 75, 'B', 'Salah ketik', $2)`, [ids.grade, ids.l1],
  );
  expect(await revise()).toBeNull();
  expect(await revise()).toBe('23505');
});

it('kolom students.gpa sudah tidak ada', async () => {
  const column = await db.client.query(
    "SELECT 1 FROM information_schema.columns WHERE table_name = 'students' AND column_name = 'gpa'",
  );
  expect(column.rowCount).toBe(0);
});
