/**
 * Seed demo Fase 1A/1B: akun (password awal = identifier, wajib ganti) lalu struktur akademik di db/seeds/demo.sql.
 * Idempoten: akun yang sudah ada tidak diubah. Jalankan setelah `npm run migrate:up` pada database demo.
 */
require('dotenv').config({ path: require('path').resolve(__dirname, '../.env') });
const fs = require('fs');
const path = require('path');
const { Pool } = require('pg');
const { hashPassword } = require('../src/utils/password');

// [identifier, role, nama, prodi (mahasiswa/admin prodi), angkatan, rombel]
const ACCOUNTS = [
  ['ADMKI', 'admin', 'Admin Jurusan KI', null],
  ['ADMTRPL', 'admin', 'Admin Prodi TRPL', 'TRPL'],
  ['ADMMI', 'admin', 'Admin Prodi MI', 'MI'],
  ['198001012005011001', 'lecturer', 'Dr. Andi Pratama, S.T., M.Kom.'],
  ['198502022010012002', 'lecturer', 'Rina Sihombing, S.Kom., M.T.'],
  ['199003032015041003', 'lecturer', 'Budi Nasution, S.T., M.Kom.'],
  ['199204042018032004', 'lecturer', 'Sari Lubis, S.Kom., M.Cs.'],
  ['2505101001', 'student', 'Ahmad Fauzi', 'TRPL', 2025, 'A'],
  ['2505101002', 'student', 'Bella Siregar', 'TRPL', 2025, 'A'],
  ['2505101003', 'student', 'Citra Ginting', 'TRPL', 2025, 'A'],
  ['2505101004', 'student', 'Dimas Harahap', 'TRPL', 2025, 'B'],
  ['2505101005', 'student', 'Eka Panjaitan', 'TRPL', 2025, 'B'],
  ['2405101001', 'student', 'Fajar Simanjuntak', 'TRPL', 2024, 'A'],
  ['2405101002', 'student', 'Gita Manurung', 'TRPL', 2024, 'A'],
  ['2502101001', 'student', 'Hendra Tarigan', 'MI', 2025, 'A'],
  ['2502101002', 'student', 'Intan Sembiring', 'MI', 2025, 'A'],
  ['2502101003', 'student', 'Joko Saragih', 'MI', 2025, 'A'],
];

async function seedAccounts(client) {
  const programId = async (code) => (await client.query('SELECT id FROM study_programs WHERE code = $1', [code])).rows[0].id;
  const departmentId = (await client.query("SELECT id FROM departments WHERE code = 'KI'")).rows[0].id;
  let created = 0;
  for (const [identifier, role, name, programCode, cohortYear, section] of ACCOUNTS) {
    const exists = await client.query('SELECT 1 FROM users WHERE identifier = $1', [identifier]);
    if (exists.rows[0]) continue;
    const userId = (await client.query(
      'INSERT INTO users (identifier, role, password_hash, must_change_password) VALUES ($1, $2, $3, true) RETURNING id',
      [identifier, role, await hashPassword(identifier)],
    )).rows[0].id;
    if (role === 'admin') {
      await client.query(
        'INSERT INTO admins (user_id, full_name, scope, department_id, study_program_id) VALUES ($1, $2, $3, $4, $5)',
        programCode ? [userId, name, 'study_program', null, await programId(programCode)] : [userId, name, 'department', departmentId, null],
      );
    } else if (role === 'lecturer') {
      await client.query('INSERT INTO lecturers (user_id, full_name, department_id) VALUES ($1, $2, $3)', [userId, name, departmentId]);
    } else {
      const studyProgramId = await programId(programCode);
      const group = await client.query(
        `INSERT INTO class_groups (study_program_id, cohort_year, section) VALUES ($1, $2, $3)
         ON CONFLICT (study_program_id, cohort_year, section) DO UPDATE SET updated_at = now() RETURNING id`,
        [studyProgramId, cohortYear, section],
      );
      await client.query(
        'INSERT INTO students (user_id, full_name, study_program_id, cohort_year, class_group_id) VALUES ($1, $2, $3, $4, $5)',
        [userId, name, studyProgramId, cohortYear, group.rows[0].id],
      );
    }
    created += 1;
  }
  return created;
}

async function main() {
  if (!process.env.DATABASE_URL) throw new Error('DATABASE_URL wajib diisi pada backend-api/.env');
  const seedSql = fs.readFileSync(path.resolve(__dirname, '../db/seeds/demo.sql'), 'utf8');
  const pool = new Pool({ connectionString: process.env.DATABASE_URL });
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    const created = await seedAccounts(client);
    await client.query(seedSql);
    await client.query('COMMIT');
    console.log(`Seed demo berhasil dijalankan (${created} akun baru).`);
  } catch (error) {
    await client.query('ROLLBACK');
    throw error;
  } finally {
    client.release();
    await pool.end();
  }
}

main().catch((error) => {
  console.error(error.message);
  process.exit(1);
});
