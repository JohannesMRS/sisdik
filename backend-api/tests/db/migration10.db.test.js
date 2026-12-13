/**
 * Migrasi 10: tabel pengambilan lama dihapus, tugas wajib berada di kelas. Database uji, di-rollback.
 */
const { openTestTransaction } = require('../helpers/test-db');
const { createUser } = require('../helpers/api-fixtures');

let db;
beforeAll(async () => { db = await openTestTransaction(); });
afterAll(async () => { if (db) await db.rollback(); });

const tableExists = async (name) => (await db.client.query('SELECT to_regclass($1) AS t', [`public.${name}`])).rows[0].t !== null;

test('student_courses dan lecturer_courses tidak ada lagi', async () => {
  expect(await tableExists('student_courses')).toBe(false);
  expect(await tableExists('lecturer_courses')).toBe(false);
});

test('assignments tidak lagi punya course_id dan class_id wajib', async () => {
  const columns = (await db.client.query(
    "SELECT column_name, is_nullable FROM information_schema.columns WHERE table_name = 'assignments'",
  )).rows;
  expect(columns.map((row) => row.column_name)).not.toContain('course_id');
  expect(columns.find((row) => row.column_name === 'class_id').is_nullable).toBe('NO');
  const lecturer = await createUser(db, { identifier: `M10L${Date.now().toString().slice(-6)}`, role: 'lecturer', fullName: 'Dosen' });
  await db.client.query('SAVEPOINT m10');
  await expect(db.client.query(
    "INSERT INTO assignments (created_by, title, deadline) VALUES ($1, 'T', now() + interval '1 day')", [lecturer],
  )).rejects.toMatchObject({ code: '23502' });
  await db.client.query('ROLLBACK TO SAVEPOINT m10');
});
