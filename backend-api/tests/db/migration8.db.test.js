/**
 * Migrasi 8: struktur akademik (jurusan, periode, rombel, cakupan admin, jabatan dosen). Database uji, di-rollback.
 */
const { openTestTransaction } = require('../helpers/test-db');

let db;
beforeAll(async () => { db = await openTestTransaction(); });
afterAll(async () => { if (db) await db.rollback(); });

const suffix = Date.now().toString().slice(-6);

/** Jalankan pernyataan di savepoint; kembalikan kode error PostgreSQL (atau null bila sukses). */
async function errorCode(sql, params = []) {
  await db.client.query('SAVEPOINT m8');
  try {
    await db.client.query(sql, params);
    await db.client.query('RELEASE SAVEPOINT m8');
    return null;
  } catch (error) {
    await db.client.query('ROLLBACK TO SAVEPOINT m8');
    return error.code;
  }
}

async function insertUser(identifier, role) {
  const result = await db.client.query(
    `INSERT INTO users (identifier, role, password_hash, must_change_password)
     VALUES ($1, $2, 'bukan-hash', false) RETURNING id`,
    [identifier, role],
  );
  return result.rows[0].id;
}

async function insertLecturer(identifier) {
  const id = await insertUser(identifier, 'lecturer');
  await db.client.query('INSERT INTO lecturers (user_id, full_name) VALUES ($1, $2)', [id, 'Dosen Uji']);
  return id;
}

const programId = async (code) => (await db.client.query('SELECT id FROM study_programs WHERE code = $1', [code])).rows[0].id;

it('departments berisi jurusan KI', async () => {
  const result = await db.client.query("SELECT name FROM departments WHERE code = 'KI'");
  expect(result.rows[0].name).toBe('Teknik Komputer dan Informatika');
});

it('4 prodi final dengan jenjang dan masa studi, tanpa TRMG', async () => {
  const result = await db.client.query(
    `SELECT sp.code, sp.name, sp.degree_level, sp.max_semester, d.code AS department
     FROM study_programs sp JOIN departments d ON d.id = sp.department_id
     WHERE sp.code IN ('MI','TK','TRPL','TMG','TRMG') ORDER BY sp.code`,
  );
  expect(result.rows.map((row) => [row.code, row.name, row.degree_level, row.max_semester, row.department])).toEqual([
    ['MI', 'Manajemen Informatika', 'D3', 6, 'KI'],
    ['TK', 'Teknik Komputer', 'D3', 6, 'KI'],
    ['TMG', 'Teknologi Multimedia Grafis', 'D4', 8, 'KI'],
    ['TRPL', 'Teknologi Rekayasa Perangkat Lunak', 'D4', 8, 'KI'],
  ]);
});

it('hanya satu periode akademik yang boleh aktif', async () => {
  await db.client.query("UPDATE academic_periods SET is_active = false");
  expect(await errorCode(
    `INSERT INTO academic_periods (start_year, term, starts_on, ends_on, is_active)
     VALUES (2090, 'ganjil', '2090-08-01', '2091-01-31', true), (2090, 'genap', '2091-02-01', '2091-07-31', true)`,
  )).toBe('23505');
});

it('admin cakupan prodi wajib punya prodi', async () => {
  const id = await insertUser(`M8A${suffix}`, 'admin');
  expect(await errorCode(
    "INSERT INTO admins (user_id, full_name, scope) VALUES ($1, 'Admin Uji', 'study_program')",
    [id],
  )).toBe('23514');
});

it('hanya satu kaprodi aktif per prodi; boleh setelah yang lama berakhir', async () => {
  const first = await insertLecturer(`M8L1${suffix}`);
  const second = await insertLecturer(`M8L2${suffix}`);
  const trpl = await programId('TRPL');
  await db.client.query("UPDATE lecturer_positions SET ends_on = current_date WHERE position = 'kaprodi' AND study_program_id = $1 AND ends_on IS NULL", [trpl]);
  const insert = "INSERT INTO lecturer_positions (lecturer_id, position, study_program_id) VALUES ($1, 'kaprodi', $2)";
  expect(await errorCode(insert, [first, trpl])).toBeNull();
  expect(await errorCode(insert, [second, trpl])).toBe('23505');
  await db.client.query("UPDATE lecturer_positions SET ends_on = current_date WHERE lecturer_id = $1", [first]);
  expect(await errorCode(insert, [second, trpl])).toBeNull();
});

it('section rombel hanya huruf besar', async () => {
  const trpl = await programId('TRPL');
  expect(await errorCode(
    "INSERT INTO class_groups (study_program_id, cohort_year, section) VALUES ($1, 2025, 'a1')",
    [trpl],
  )).toBe('23514');
});
