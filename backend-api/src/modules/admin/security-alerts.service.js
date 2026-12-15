/**
 * Fase 4B: peringatan keamanan dihitung saat dibaca dari audit_logs.
 * Login gagal berulang: ≥ 5 kejadian dalam jendela 15 menit (per akun / per IP).
 */
const { z } = require('zod');
const { query } = require('../../config/db');
const { isProgramAdmin } = require('./scope');

const BURST_COUNT = 5;
const LABELS = {
  LOGIN_BURST_ACCOUNT: 'Login gagal berulang pada akun',
  LOGIN_BURST_IP: 'Login gagal berulang dari satu IP',
  INACTIVE_LOGIN: 'Percobaan login akun nonaktif',
  ATTENDANCE_LOCKOUT: 'Kode presensi salah sampai terkunci',
};

const alertsQuerySchema = z.object({
  days: z.coerce.number().int().min(1, 'Rentang 1–30 hari.').max(30, 'Rentang 1–30 hari.').default(7),
});

/** `keySql` = ekspresi kunci kelompok atas tabel `audit_logs a` (+ join `users u` untuk per akun). */
async function bursts(days, keySql, joinSql = '') {
  const result = await query(
    `WITH ev AS (
       SELECT ${keySql} AS k, a.created_at FROM audit_logs a ${joinSql}
       WHERE a.action = 'LOGIN_FAILED' AND a.created_at > now() - make_interval(days => $1) AND ${keySql} IS NOT NULL
     ), w AS (
       SELECT k, COUNT(*) OVER (PARTITION BY k ORDER BY created_at RANGE BETWEEN CURRENT ROW AND INTERVAL '15 minutes' FOLLOWING) AS n
       FROM ev
     )
     SELECT ev.k, COUNT(*)::int AS count, MIN(ev.created_at) AS first_at, MAX(ev.created_at) AS last_at
     FROM ev WHERE ev.k IN (SELECT k FROM w GROUP BY k HAVING MAX(n) >= $2)
     GROUP BY ev.k`,
    [days, BURST_COUNT],
  );
  return result.rows;
}

async function perUser(days, action, condition) {
  const result = await query(
    `SELECT a.user_id AS k, COUNT(*)::int AS count, MIN(a.created_at) AS first_at, MAX(a.created_at) AS last_at
     FROM audit_logs a
     WHERE a.action = $2 AND a.created_at > now() - make_interval(days => $1) AND a.user_id IS NOT NULL AND ${condition}
     GROUP BY a.user_id`,
    [days, action],
  );
  return result.rows;
}

async function inactiveLogins(days) {
  const result = await query(
    `SELECT u.id AS k, COUNT(*)::int AS count, MIN(a.created_at) AS first_at, MAX(a.created_at) AS last_at
     FROM audit_logs a JOIN users u ON u.identifier = a.metadata->>'identifier'
     WHERE a.action = 'LOGIN_FAILED' AND a.metadata->>'reason' = 'inactive'
       AND a.created_at > now() - make_interval(days => $1)
     GROUP BY u.id`,
    [days],
  );
  return result.rows;
}

async function usersById(userIds) {
  if (!userIds.length) return new Map();
  const result = await query(
    `SELECT u.id, u.identifier, u.role, COALESCE(s.full_name, l.full_name, a.full_name) AS full_name,
            sp.id AS program_id, sp.code AS program_code, sp.name AS program_name
     FROM users u
     LEFT JOIN students s ON s.user_id = u.id
     LEFT JOIN study_programs sp ON sp.id = s.study_program_id
     LEFT JOIN lecturers l ON l.user_id = u.id
     LEFT JOIN admins a ON a.user_id = u.id
     WHERE u.id = ANY($1)`,
    [userIds],
  );
  return new Map(result.rows.map((row) => [row.id, row]));
}

const toAlert = (type, row, user, ipAddress = null) => ({
  type,
  label: LABELS[type],
  user: user ? {
    id: user.id,
    identifier: user.identifier,
    fullName: user.full_name,
    role: user.role,
    studyProgram: user.program_id ? { id: user.program_id, code: user.program_code, name: user.program_name } : null,
  } : null,
  ipAddress,
  count: row.count,
  firstAt: row.first_at,
  lastAt: row.last_at,
});

async function listSecurityAlerts(scope, { days }) {
  const [account, ip, inactive, lockout] = await Promise.all([
    bursts(days, 'u.id', "JOIN users u ON u.identifier = a.metadata->>'identifier'"),
    isProgramAdmin(scope) ? [] : bursts(days, 'a.ip_address'),
    inactiveLogins(days),
    perUser(days, 'ATTENDANCE_CODE_FAILED', "(a.metadata->>'attempts')::int >= 5"),
  ]);
  const users = await usersById([...new Set([...account, ...inactive, ...lockout].map((row) => row.k))]);
  // Admin prodi: hanya mahasiswa prodinya. Admin jurusan: semua akun.
  const inScope = (user) => user && (!isProgramAdmin(scope) || (user.role === 'student' && user.program_id === scope.studyProgramId));
  const userAlerts = (type, rows) => rows.map((row) => [type, row, users.get(row.k)]).filter(([, , user]) => inScope(user))
    .map(([t, row, user]) => toAlert(t, row, user));

  const items = [
    ...userAlerts('LOGIN_BURST_ACCOUNT', account),
    ...ip.map((row) => toAlert('LOGIN_BURST_IP', row, null, row.k)),
    ...userAlerts('INACTIVE_LOGIN', inactive),
    ...userAlerts('ATTENDANCE_LOCKOUT', lockout),
  ];
  items.sort((x, y) => new Date(y.lastAt) - new Date(x.lastAt));
  return { items };
}

module.exports = { alertsQuerySchema, listSecurityAlerts };
