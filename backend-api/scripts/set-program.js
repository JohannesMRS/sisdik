// Mengisi/mengubah program studi mahasiswa yang sudah ada (khusus admin, bukan lewat API).
// Pemakaian: npm run set-program -- --identifier <NIM> --program "<prodi>"
require('dotenv').config({ path: require('path').resolve(__dirname, '../.env'), quiet: true });
const { Pool } = require('pg');
const { isValidStudyProgram, studyProgramError } = require('../src/utils/studyProgram');

function parseArgs(argv) {
  const args = {};
  for (let i = 2; i < argv.length; i += 2) {
    const key = argv[i];
    if (!key?.startsWith('--')) throw new Error('Format argumen tidak valid.');
    args[key.slice(2)] = argv[i + 1];
  }
  return args;
}

async function main() {
  const { identifier, program } = parseArgs(process.argv);
  if (!identifier || !program) {
    throw new Error('Gunakan --identifier NIM --program "Nama Prodi"');
  }
  // Validasi sebelum menyentuh database.
  if (!isValidStudyProgram(program)) throw new Error(studyProgramError(program));

  const pool = new Pool({ connectionString: process.env.DATABASE_URL });
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    const result = await client.query(
      `UPDATE students s SET study_program = $1
       FROM users u WHERE u.id = s.user_id AND u.identifier = $2 AND u.role = 'student'
       RETURNING s.user_id`,
      [program, identifier],
    );
    if (!result.rows[0]) throw new Error('Mahasiswa dengan NIM tersebut tidak ditemukan.');
    await client.query(
      "INSERT INTO audit_logs (user_id, action, metadata) VALUES ($1, 'STUDY_PROGRAM_SET', $2)",
      [result.rows[0].user_id, JSON.stringify({ studyProgram: program })],
    );
    await client.query('COMMIT');
    console.log(`Program studi ${identifier}: ${program}`);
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
