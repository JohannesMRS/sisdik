/**
 * Migrasi 6: kolom foto profil dan pembatasan program studi (database uji, di-rollback).
 */
const { openTestTransaction } = require('../helpers/test-db');

let db;
beforeAll(async () => { db = await openTestTransaction(); });
afterAll(async () => { if (db) await db.rollback(); });

async function insertStudent(identifier, studyProgram) {
  const user = await db.client.query(
    `INSERT INTO users (identifier, role, password_hash, must_change_password)
     VALUES ($1, 'student', 'bukan-hash', false) RETURNING id`,
    [identifier],
  );
  await db.client.query('SAVEPOINT sebelum_student');
  try {
    await db.client.query(
      'INSERT INTO students (user_id, full_name, study_program) VALUES ($1, $2, $3)',
      [user.rows[0].id, 'Mahasiswa Uji', studyProgram],
    );
  } catch (error) {
    await db.client.query('ROLLBACK TO SAVEPOINT sebelum_student');
    throw error;
  }
}

it('kolom foto ada dan boleh NULL', async () => {
  const result = await db.client.query('SELECT photo_filename, photo_updated_at FROM users LIMIT 0');
  expect(result.fields.map((field) => field.name)).toEqual(['photo_filename', 'photo_updated_at']);
});

it('prodi sah dan NULL diterima', async () => {
  const suffix = Date.now().toString().slice(-6);
  await expect(insertStudent(`M6A${suffix}`, 'Teknik Komputer')).resolves.toBeUndefined();
  await expect(insertStudent(`M6B${suffix}`, null)).resolves.toBeUndefined();
});

it('prodi di luar daftar ditolak oleh CHECK', async () => {
  const suffix = Date.now().toString().slice(-6);
  await expect(insertStudent(`M6C${suffix}`, 'Manajemen Informatik')).rejects.toMatchObject({ code: '23514' });
});
