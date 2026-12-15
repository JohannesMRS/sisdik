/**
 * Fase 4B: siapa boleh melihat email & no. WA seseorang.
 * Pemilik; admin dalam cakupannya; dosen ↔ mahasiswa bila dosen mengampu kelas periode aktif
 * yang diikuti mahasiswa itu atau menjadi wali rombelnya. Selain itu tidak.
 */
const { query } = require('../../config/db');

async function teachesOrAdvises(lecturerId, studentId) {
  const result = await query(
    `SELECT EXISTS (
       SELECT 1 FROM class_lecturers cl
       JOIN classes c ON c.id = cl.class_id
       JOIN academic_periods ap ON ap.id = c.academic_period_id AND ap.is_active
       JOIN class_members m ON m.class_id = c.id AND m.removed_at IS NULL
       WHERE cl.lecturer_id = $1 AND m.student_id = $2
     ) OR EXISTS (
       SELECT 1 FROM students s JOIN class_groups g ON g.id = s.class_group_id
       WHERE s.user_id = $2 AND g.advisor_lecturer_id = $1
     ) AS ok`,
    [lecturerId, studentId],
  );
  return result.rows[0].ok;
}

async function adminCovers(adminId, target) {
  const result = await query('SELECT scope, study_program_id FROM admins WHERE user_id = $1', [adminId]);
  const admin = result.rows[0];
  if (!admin) return false;
  if (admin.scope === 'department') return true;
  return target.role === 'student' && target.studyProgramId === admin.study_program_id;
}

/**
 * @param {{id: string, role: string}} viewer
 * @param {{id: string, role: string, studyProgramId: string|null}} target
 */
async function canSeeContact(viewer, target) {
  if (viewer.id === target.id) return true;
  if (viewer.role === 'admin') return adminCovers(viewer.id, target);
  if (viewer.role === 'lecturer' && target.role === 'student') return teachesOrAdvises(viewer.id, target.id);
  if (viewer.role === 'student' && target.role === 'lecturer') return teachesOrAdvises(target.id, viewer.id);
  return false;
}

module.exports = { canSeeContact };
