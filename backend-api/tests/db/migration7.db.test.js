/**
 * Migrasi 7: role admin, tabel program studi, dan FK prodi mahasiswa & MK (database uji, di-rollback).
 */
const { openTestTransaction } = require('../helpers/test-db');

let db;
beforeAll(async () => { db = await openTestTransaction(); });
afterAll(async () => { if (db) await db.rollback(); });

const suffix = Date.now().toString().slice(-6);

async function insertUser(identifier, role) {
  const result = await db.client.query(
    `INSERT INTO users (identifier, role, password_hash, must_change_password)
     VALUES ($1, $2, 'bukan-hash', false) RETURNING id`,
    [identifier, role],
  );
  return result.rows[0].id;
}

it('study_programs berisi 4 prodi awal', async () => {
  const result = await db.client.query(
    "SELECT code, name FROM study_programs WHERE code IN ('MI','TK','TRPL','TMG') ORDER BY code",
  );
  expect(result.rows.map((row) => [row.code, row.name])).toEqual([
    ['MI', 'Manajemen Informatika'],
    ['TK', 'Teknik Komputer'],
    ['TMG', 'Teknologi Multimedia Grafis'],
    ['TRPL', 'Teknologi Rekayasa Perangkat Lunak'],
  ]);
});

it('users menerima role admin dan tabel admins', async () => {
  const id = await insertUser(`M7A${suffix}`, 'admin');
  await db.client.query(
    "INSERT INTO admins (user_id, full_name, department_id) VALUES ($1, $2, (SELECT id FROM departments WHERE code = 'KI'))",
    [id, 'Admin Uji'],
  );
  const row = (await db.client.query('SELECT full_name FROM admins WHERE user_id = $1', [id])).rows[0];
  expect(row.full_name).toBe('Admin Uji');
});

it('kolom teks students.study_program sudah dihapus', async () => {
  const result = await db.client.query(
    "SELECT column_name FROM information_schema.columns WHERE table_name = 'students'",
  );
  const columns = result.rows.map((row) => row.column_name);
  expect(columns).not.toContain('study_program');
  expect(columns).toContain('study_program_id');
});

it('courses.study_program_id boleh NULL (MK Umum)', async () => {
  const result = await db.client.query(
    `INSERT INTO courses (code, name, credits, semester) VALUES ($1, 'MK Umum Uji', 2, 1)
     RETURNING study_program_id`,
    [`M7U${suffix}`],
  );
  expect(result.rows[0].study_program_id).toBeNull();
});

it('prodi yang dipakai tidak bisa dihapus', async () => {
  const programId = (await db.client.query(
    "INSERT INTO study_programs (code, name, department_id, degree_level, max_semester) VALUES ($1, $2, (SELECT id FROM departments WHERE code = 'KI'), 'D4', 8) RETURNING id",
    [`P${suffix}`, `Prodi Uji ${suffix}`],
  )).rows[0].id;
  const studentId = await insertUser(`M7S${suffix}`, 'student');
  await db.client.query(
    'INSERT INTO students (user_id, full_name, study_program_id) VALUES ($1, $2, $3)',
    [studentId, 'Mahasiswa Uji', programId],
  );
  await db.client.query('SAVEPOINT sebelum_hapus');
  await expect(db.client.query('DELETE FROM study_programs WHERE id = $1', [programId]))
    .rejects.toMatchObject({ code: '23001' }); // restrict_violation (ON DELETE RESTRICT)
  await db.client.query('ROLLBACK TO SAVEPOINT sebelum_hapus');
});
