const { query } = require('../../config/db');

const { programFilter } = require('./scope');

/**
 * Akun yang masuk cakupan admin: admin jurusan → mahasiswa & dosen; admin prodi → mahasiswa prodinya.
 * $1 = id prodi admin prodi (null untuk admin jurusan).
 */
const IN_SCOPE_USER = `(
  ($1::uuid IS NULL AND u.role IN ('student', 'lecturer'))
  OR (u.role = 'student' AND EXISTS (SELECT 1 FROM students sx WHERE sx.user_id = u.id AND sx.study_program_id = $1))
)`;

async function getSummary(scope) {
  const result = await query(`
    SELECT
      (SELECT COUNT(*) FROM users u JOIN students s ON s.user_id = u.id
        WHERE u.is_active AND ($1::uuid IS NULL OR s.study_program_id = $1)) AS students,
      (SELECT COUNT(*) FROM users WHERE role = 'lecturer' AND is_active) AS lecturers,
      (SELECT COUNT(*) FROM study_programs WHERE $1::uuid IS NULL OR id = $1) AS study_programs,
      (SELECT COUNT(*) FROM courses WHERE $1::uuid IS NULL OR study_program_id = $1 OR study_program_id IS NULL) AS courses,
      (SELECT COUNT(DISTINCT r.user_id) FROM password_reset_requests r JOIN users u ON u.id = r.user_id
        WHERE r.status = 'pending' AND ${IN_SCOPE_USER}) AS pending_reset_requests
  `, [programFilter(scope)]);
  const row = result.rows[0];
  return {
    students: Number(row.students),
    lecturers: Number(row.lecturers),
    studyPrograms: Number(row.study_programs),
    courses: Number(row.courses),
    pendingResetRequests: Number(row.pending_reset_requests),
  };
}

/**
 * Permintaan Lupa Password yang belum ditangani, satu baris per akun (permintaan paling awal),
 * agar permintaan berulang tidak membanjiri daftar admin. Akun admin tidak ditampilkan.
 */
async function listResetRequests(scope) {
  const result = await query(`
    SELECT * FROM (
      SELECT DISTINCT ON (r.user_id) r.id, r.user_id, u.identifier, u.role, r.requested_at,
             COALESCE(s.full_name, l.full_name) AS full_name
      FROM password_reset_requests r
      JOIN users u ON u.id = r.user_id
      LEFT JOIN students s ON s.user_id = u.id
      LEFT JOIN lecturers l ON l.user_id = u.id
      WHERE r.status = 'pending' AND ${IN_SCOPE_USER}
      ORDER BY r.user_id, r.requested_at
    ) first_requests
    ORDER BY requested_at
  `, [programFilter(scope)]);
  return result.rows.map((row) => ({
    id: row.id,
    userId: row.user_id,
    name: row.full_name,
    identifier: row.identifier,
    role: row.role,
    requestedAt: row.requested_at,
  }));
}

module.exports = { getSummary, listResetRequests };
