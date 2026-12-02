/**
 * Cari id program studi untuk script CLI. Cocok persis dengan kode atau nama
 * di tabel study_programs (tanpa ubah huruf) agar salah ketik tidak lolos diam-diam.
 */
async function findStudyProgramId(client, codeOrName) {
  const result = await client.query(
    'SELECT id FROM study_programs WHERE code = $1 OR name = $1 LIMIT 1',
    [codeOrName],
  );
  return result.rows[0]?.id ?? null;
}

function studyProgramNotFound(value) {
  return `Program studi tidak ditemukan: "${value}". Gunakan kode atau nama di tabel study_programs.`;
}

module.exports = { findStudyProgramId, studyProgramNotFound };
