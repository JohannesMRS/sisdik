/**
 * Fase 4B: profil diperluas — edit profil sendiri dan profil pengguna lain.
 */
const { query } = require('../../config/db');
const { publicError } = require('../../middlewares/authenticate');
const { writeAudit } = require('../../utils/audit');
const { COLUMNS } = require('./schema');
const { canSeeContact } = require('./contact');

const ROLE_TABLE = { student: 'students', lecturer: 'lecturers', admin: 'admins' };
const notFound = () => publicError(404, 'NOT_FOUND', 'Data tidak ditemukan.');

/**
 * Tulis field profil yang ada di `body` (undefined = biarkan, null = hapus) ke tabel peran.
 * `client` boleh pool query atau klien transaksi.
 */
async function applyProfileFields(client, table, userId, body, keys) {
  const present = keys.filter((key) => body[key] !== undefined);
  if (!present.length) return;
  const sets = present.map((key, index) => `${COLUMNS[key]} = $${index + 2}`);
  await client.query(`UPDATE ${table} SET ${sets.join(', ')} WHERE user_id = $1`, [userId, ...present.map((key) => body[key])]);
}

async function updateMyProfile(user, body, ipAddress) {
  const table = ROLE_TABLE[user.role];
  const keys = ['bio', 'email', 'phone'];
  await applyProfileFields({ query }, table, user.id, body, keys);
  await writeAudit({
    userId: user.id, action: 'PROFILE_UPDATED', entityType: 'user', entityId: user.id, ipAddress,
    metadata: { fields: keys.filter((key) => body[key] !== undefined) },
  });
  const result = await query(`SELECT bio, email, phone FROM ${table} WHERE user_id = $1`, [user.id]);
  return result.rows[0];
}

async function getUserProfile(viewer, targetId) {
  const result = await query(
    `SELECT u.id, u.role, u.identifier, u.photo_filename,
            COALESCE(s.full_name, l.full_name, a.full_name) AS full_name,
            COALESCE(s.gender, l.gender, a.gender) AS gender,
            COALESCE(s.bio, l.bio, a.bio) AS bio,
            COALESCE(s.email, l.email, a.email) AS email,
            COALESCE(s.phone, l.phone, a.phone) AS phone,
            l.academic_title_prefix, l.academic_title_suffix,
            s.study_program_id, sp.code AS program_code, sp.name AS program_name
     FROM users u
     LEFT JOIN students s ON s.user_id = u.id
     LEFT JOIN study_programs sp ON sp.id = s.study_program_id
     LEFT JOIN lecturers l ON l.user_id = u.id
     LEFT JOIN admins a ON a.user_id = u.id
     WHERE u.id = $1 AND u.is_active`,
    [targetId],
  );
  const row = result.rows[0];
  if (!row) throw notFound();
  const profile = {
    id: row.id,
    role: row.role,
    fullName: row.full_name,
    gender: row.gender,
    bio: row.bio,
    hasPhoto: Boolean(row.photo_filename),
  };
  if (row.role === 'lecturer') {
    Object.assign(profile, {
      academicTitlePrefix: row.academic_title_prefix, academicTitleSuffix: row.academic_title_suffix, identifier: row.identifier,
    });
  }
  if (row.role === 'student') {
    profile.identifier = row.identifier;
    profile.studyProgram = row.study_program_id ? { id: row.study_program_id, code: row.program_code, name: row.program_name } : null;
  }
  if (await canSeeContact(viewer, { id: row.id, role: row.role, studyProgramId: row.study_program_id })) {
    Object.assign(profile, { email: row.email, phone: row.phone });
  }
  return profile;
}

module.exports = { applyProfileFields, updateMyProfile, getUserProfile };
