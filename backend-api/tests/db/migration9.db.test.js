/**
 * Migrasi 9: kelas per rombel (classes, class_lecturers, class_members) dan lampiran tugas. Database uji, di-rollback.
 */
const { openTestTransaction } = require('../helpers/test-db');
const { createUser, createPeriod, createClassGroup, createClass } = require('../helpers/api-fixtures');

let db;
const suffix = Date.now().toString().slice(-6);
const ids = {};

async function errorCode(sql, params = []) {
  await db.client.query('SAVEPOINT m9');
  try {
    await db.client.query(sql, params);
    await db.client.query('RELEASE SAVEPOINT m9');
    return null;
  } catch (error) {
    await db.client.query('ROLLBACK TO SAVEPOINT m9');
    return error.code;
  }
}

beforeAll(async () => {
  db = await openTestTransaction();
  ids.period = await createPeriod(db, { startYear: 2091, term: 'ganjil', active: true });
  ids.group = await createClassGroup(db, { studyProgramCode: 'TRPL', cohortYear: 2090, section: 'A' });
  ids.l1 = await createUser(db, { identifier: `M9L1${suffix}`, role: 'lecturer', fullName: 'Dosen Satu' });
  ids.l2 = await createUser(db, { identifier: `M9L2${suffix}`, role: 'lecturer', fullName: 'Dosen Dua' });
  ids.s1 = await createUser(db, { identifier: `M9S1${suffix}`, role: 'student', fullName: 'Mhs Satu', studyProgramCode: 'TRPL', cohortYear: 2090, classGroupId: ids.group });
  ids.course = (await db.client.query(
    `INSERT INTO courses (code, name, credits, semester, study_program_id)
     VALUES ($1, 'MK Uji', 2, 3, (SELECT id FROM study_programs WHERE code = 'TRPL')) RETURNING id`, [`M9C${suffix}`],
  )).rows[0].id;
  ids.class = await createClass(db, {
    courseId: ids.course, classGroupId: ids.group, periodId: ids.period,
    lecturerIds: [ids.l1, ids.l2], coordinatorId: ids.l1, studentIds: [ids.s1],
  });
});
afterAll(async () => { if (db) await db.rollback(); });

test('createClass: satu koordinator dan anggota dari rombel', async () => {
  const lecturers = (await db.client.query('SELECT lecturer_id, is_coordinator FROM class_lecturers WHERE class_id = $1', [ids.class])).rows;
  expect(lecturers).toHaveLength(2);
  expect(lecturers.filter((row) => row.is_coordinator).map((row) => row.lecturer_id)).toEqual([ids.l1]);
  const members = (await db.client.query('SELECT student_id, source, removed_at FROM class_members WHERE class_id = $1', [ids.class])).rows;
  expect(members).toEqual([{ student_id: ids.s1, source: 'rombel', removed_at: null }]);
});

test('dua koordinator di satu kelas ditolak', async () => {
  expect(await errorCode('UPDATE class_lecturers SET is_coordinator = true WHERE class_id = $1', [ids.class])).toBe('23505');
});

test('kelas duplikat (MK + rombel + periode) ditolak', async () => {
  expect(await errorCode(
    'INSERT INTO classes (course_id, class_group_id, academic_period_id) VALUES ($1, $2, $3)',
    [ids.course, ids.group, ids.period],
  )).toBe('23505');
});

test('lampiran tugas harus lengkap atau kosong', async () => {
  expect(await errorCode(
    `INSERT INTO assignments (class_id, created_by, title, deadline, attachment_original_filename)
     VALUES ($1, $2, 'T', now() + interval '1 day', 'soal.pdf')`,
    [ids.class, ids.l1],
  )).toBe('23514');
  expect(await errorCode(
    `INSERT INTO assignments (class_id, created_by, title, deadline) VALUES ($1, $2, 'T', now() + interval '1 day')`,
    [ids.class, ids.l1],
  )).toBeNull();
});

test('source anggota hanya rombel/manual', async () => {
  expect(await errorCode(`UPDATE class_members SET source = 'lain' WHERE class_id = $1`, [ids.class])).toBe('23514');
});
