const { query } = require('../../config/db');

async function getSummary() {
  const result = await query(`
    SELECT
      (SELECT COUNT(*) FROM users WHERE role = 'student' AND is_active) AS students,
      (SELECT COUNT(*) FROM users WHERE role = 'lecturer' AND is_active) AS lecturers,
      (SELECT COUNT(*) FROM study_programs) AS study_programs,
      (SELECT COUNT(*) FROM courses) AS courses,
      (SELECT COUNT(DISTINCT r.user_id) FROM password_reset_requests r JOIN users u ON u.id = r.user_id
        WHERE r.status = 'pending' AND u.role <> 'admin') AS pending_reset_requests
  `);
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
async function listResetRequests() {
  const result = await query(`
    SELECT * FROM (
      SELECT DISTINCT ON (r.user_id) r.id, r.user_id, u.identifier, u.role, r.requested_at,
             COALESCE(s.full_name, l.full_name) AS full_name
      FROM password_reset_requests r
      JOIN users u ON u.id = r.user_id
      LEFT JOIN students s ON s.user_id = u.id
      LEFT JOIN lecturers l ON l.user_id = u.id
      WHERE r.status = 'pending' AND u.role <> 'admin'
      ORDER BY r.user_id, r.requested_at
    ) first_requests
    ORDER BY requested_at
  `);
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
