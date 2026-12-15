/**
 * Fase 4B: log aktivitas pribadi dari audit_logs — 90 hari, allowlist aksi, tanpa metadata mentah.
 */
const { z } = require('zod');
const { query } = require('../../config/db');

const EXACT_ACTIONS = ['LOGIN_SUCCESS', 'LOGIN_FAILED', 'LOGOUT', 'PASSWORD_CHANGED', 'PROFILE_UPDATED'];
const PREFIXES = ['FACE_', 'BIOMETRIC_', 'PROFILE_PHOTO_', 'SUBMISSION_', 'ATTENDANCE_', 'GRADE_'];

const LABELS = {
  LOGIN_SUCCESS: 'Login berhasil',
  LOGIN_FAILED: 'Login gagal',
  LOGOUT: 'Keluar',
  PASSWORD_CHANGED: 'Password diubah',
  PROFILE_UPDATED: 'Profil diperbarui',
};
const PREFIX_LABELS = {
  FACE_: 'Aktivitas wajah',
  BIOMETRIC_: 'Aktivitas biometrik',
  PROFILE_PHOTO_: 'Foto profil',
  SUBMISSION_: 'Tugas',
  ATTENDANCE_: 'Presensi',
  GRADE_: 'Nilai',
};
const ENTITY_SUMMARIES = {
  attendance_session: 'Sesi presensi',
  assignment: 'Tugas',
  submission: 'Pengumpulan tugas',
  grade_batch: 'Daftar nilai',
  course_grade: 'Nilai mata kuliah',
};

function labelFor(action) {
  if (LABELS[action]) return LABELS[action];
  const prefix = PREFIXES.find((p) => action.startsWith(p));
  return prefix ? PREFIX_LABELS[prefix] : action;
}

const activityQuerySchema = z.object({
  cursor: z.string().regex(/^\d{1,19}$/, 'Cursor tidak valid.').optional(),
  limit: z.coerce.number().int().min(1, 'Limit 1–50.').max(50, 'Limit 1–50.').default(20),
});

async function myActivity(userId, { cursor, limit }) {
  const result = await query(
    `SELECT id::text AS id, action, entity_type, ip_address, created_at
     FROM audit_logs
     WHERE user_id = $1
       AND created_at > now() - interval '90 days'
       AND (action = ANY($2) OR action LIKE ANY($3))
       AND ($4::bigint IS NULL OR id < $4::bigint)
     ORDER BY id DESC
     LIMIT $5`,
    [userId, EXACT_ACTIONS, PREFIXES.map((p) => `${p}%`), cursor ?? null, limit + 1],
  );
  const rows = result.rows.slice(0, limit);
  return {
    items: rows.map((row) => ({
      id: row.id,
      action: row.action,
      label: labelFor(row.action),
      createdAt: row.created_at,
      ipAddress: row.ip_address,
      summary: ENTITY_SUMMARIES[row.entity_type] ?? null,
    })),
    nextCursor: result.rows.length > limit ? rows[rows.length - 1].id : null,
  };
}

module.exports = { activityQuerySchema, myActivity, labelFor, EXACT_ACTIONS, PREFIXES };
