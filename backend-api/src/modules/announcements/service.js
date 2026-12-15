/**
 * Pengumuman bersasaran (Fase 4A). Penerima dihitung saat dibaca dari profil pengguna
 * (prodi, angkatan, rombel, keanggotaan kelas aktif, pengampu), bukan disimpan per orang.
 */
const { query } = require('../../config/db');
const { publicError } = require('../../middlewares/authenticate');
const { writeAudit } = require('../../utils/audit');
const { withTransaction, adminAudit, notFound } = require('../admin/helpers');
const { computeSemester, classGroupName, getActivePeriod } = require('../../utils/semester');

const PAGE_SIZE = 20;
const forbidden = () => publicError(403, 'FORBIDDEN', 'Anda tidak memiliki hak akses untuk tindakan ini.');
const NOT_EXPIRED = '(a.expires_at IS NULL OR a.expires_at > now())';

const SELECT = `
  SELECT a.id, a.author_id, a.scope, a.audience, a.cohort_year, a.title, a.body, a.pinned, a.expires_at, a.created_at, a.updated_at,
         a.study_program_id, a.class_id,
         COALESCE(l.full_name, ad.full_name, st.full_name) AS author_name,
         sp.code AS program_code,
         tg.cohort_year AS target_group_cohort, tg.section AS target_group_section, tgp.code AS target_group_program,
         co.code AS class_course_code, cg.cohort_year AS class_cohort, cg.section AS class_section, cgp.code AS class_program,
         cap.start_year AS class_start_year, cap.term AS class_term
  FROM announcements a
  LEFT JOIN lecturers l ON l.user_id = a.author_id
  LEFT JOIN admins ad ON ad.user_id = a.author_id
  LEFT JOIN students st ON st.user_id = a.author_id
  LEFT JOIN study_programs sp ON sp.id = a.study_program_id
  LEFT JOIN class_groups tg ON tg.id = a.class_group_id
  LEFT JOIN study_programs tgp ON tgp.id = tg.study_program_id
  LEFT JOIN classes c ON c.id = a.class_id
  LEFT JOIN courses co ON co.id = c.course_id
  LEFT JOIN class_groups cg ON cg.id = c.class_group_id
  LEFT JOIN study_programs cgp ON cgp.id = cg.study_program_id
  LEFT JOIN academic_periods cap ON cap.id = c.academic_period_id`;

const ORDER = 'ORDER BY a.pinned DESC, a.created_at DESC, a.id';

// Klausa sasaran per peran; $1 = id pengguna.
const STUDENT_FILTER = `(
  (a.scope = 'department' AND a.audience IN ('all', 'students') AND a.department_id = (
    SELECT p.department_id FROM students s JOIN study_programs p ON p.id = s.study_program_id WHERE s.user_id = $1))
  OR (a.scope = 'study_program' AND a.audience IN ('all', 'students') AND EXISTS (
    SELECT 1 FROM students s WHERE s.user_id = $1 AND s.study_program_id = a.study_program_id
      AND (a.cohort_year IS NULL OR a.cohort_year = s.cohort_year)
      AND (a.class_group_id IS NULL OR a.class_group_id = s.class_group_id)))
  OR (a.scope = 'class' AND EXISTS (
    SELECT 1 FROM class_members m WHERE m.class_id = a.class_id AND m.student_id = $1 AND m.removed_at IS NULL)))`;

const LECTURER_FILTER = `(
  (a.scope = 'department' AND a.audience IN ('all', 'lecturers') AND a.department_id = (SELECT department_id FROM lecturers WHERE user_id = $1))
  OR (a.scope = 'study_program' AND a.audience IN ('all', 'lecturers') AND EXISTS (
    SELECT 1 FROM class_lecturers cl JOIN classes k ON k.id = cl.class_id
      JOIN class_groups g ON g.id = k.class_group_id JOIN academic_periods p ON p.id = k.academic_period_id AND p.is_active
    WHERE cl.lecturer_id = $1 AND g.study_program_id = a.study_program_id))
  OR (a.scope = 'class' AND EXISTS (SELECT 1 FROM class_lecturers cl WHERE cl.class_id = a.class_id AND cl.lecturer_id = $1)))`;

// Admin: jurusan melihat semua; admin prodi melihat jurusan + prodinya + kelas di prodinya.
const ADMIN_FILTER = `(
  (SELECT scope FROM admins WHERE user_id = $1) = 'department'
  OR a.scope = 'department'
  OR a.study_program_id = (SELECT study_program_id FROM admins WHERE user_id = $1)
  OR (a.scope = 'class' AND EXISTS (SELECT 1 FROM classes k JOIN class_groups g ON g.id = k.class_group_id
    WHERE k.id = a.class_id AND g.study_program_id = (SELECT study_program_id FROM admins WHERE user_id = $1))))`;

const FILTERS = { student: STUDENT_FILTER, lecturer: LECTURER_FILTER, admin: ADMIN_FILTER };

const AUDIENCE_LABEL = { students: 'Mahasiswa', lecturers: 'Dosen' };

function targetLabel(row, activePeriod) {
  const groupName = (program, cohortYear, section, period) => classGroupName(
    program, computeSemester(period, { cohortYear }), section, cohortYear,
  );
  let label;
  if (row.scope === 'department') label = 'Seluruh jurusan';
  else if (row.scope === 'class') {
    label = `${row.class_course_code} ${groupName(row.class_program, row.class_cohort, row.class_section, { startYear: row.class_start_year, term: row.class_term })}`;
  } else if (row.target_group_section) {
    label = `${row.program_code} · ${groupName(row.target_group_program, row.target_group_cohort, row.target_group_section, activePeriod)}`;
  } else if (row.cohort_year) label = `${row.program_code} · Angkatan ${row.cohort_year}`;
  else label = row.program_code;
  return AUDIENCE_LABEL[row.audience] ? `${label} · ${AUDIENCE_LABEL[row.audience]}` : label;
}

async function toItems(rows) {
  const activePeriod = await getActivePeriod(query);
  return rows.map((row) => ({
    id: row.id,
    title: row.title,
    body: row.body,
    scope: row.scope,
    audience: row.audience,
    targetLabel: targetLabel(row, activePeriod),
    authorId: row.author_id,
    authorName: row.author_name,
    pinned: row.pinned,
    createdAt: row.created_at,
    updatedAt: row.updated_at,
    expiresAt: row.expires_at,
  }));
}

async function paged(where, params, page, limit = PAGE_SIZE) {
  const result = await query(
    `${SELECT} WHERE ${where} ${ORDER} LIMIT ${limit + 1} OFFSET ${(page - 1) * limit}`, params,
  );
  const items = await toItems(result.rows.slice(0, limit));
  return { items, page, hasMore: result.rows.length > limit };
}

/** Pengumuman untuk pengguna yang login (belum kedaluwarsa), disematkan dulu lalu terbaru. */
async function visibleAnnouncements(user, { page = 1, limit = PAGE_SIZE } = {}) {
  return paged(`${NOT_EXPIRED} AND ${FILTERS[user.role]}`, [user.id], page, limit);
}

/** Pengumuman buatan sendiri, termasuk yang kedaluwarsa. */
async function myAnnouncements(user, { page = 1, limit = PAGE_SIZE } = {}) {
  return paged('a.author_id = $1', [user.id], page, limit);
}

/** Pengumuman kelas: mahasiswa anggota aktif atau dosen pengampu; selain itu 404. */
async function announcementsForClass(user, classId) {
  const access = user.role === 'student'
    ? 'SELECT 1 FROM class_members WHERE class_id = $1 AND student_id = $2 AND removed_at IS NULL'
    : 'SELECT 1 FROM class_lecturers WHERE class_id = $1 AND lecturer_id = $2';
  if (!(await query(access, [classId, user.id])).rows[0]) throw notFound();
  const result = await query(`${SELECT} WHERE a.class_id = $1 AND ${NOT_EXPIRED} ${ORDER} LIMIT 50`, [classId]);
  return toItems(result.rows);
}

async function deniedNotFound(user, entityType, entityId, ipAddress) {
  await writeAudit({ userId: user.id, action: 'ACCESS_DENIED', entityType, entityId, ipAddress });
  return notFound();
}

/** Tentukan kolom sasaran sesuai peran pembuat; sasaran di luar wewenang → 403/404. */
async function resolveTarget(user, adminScope, body, ipAddress) {
  if (body.scope === 'department') {
    if (user.role !== 'admin' || adminScope.scope !== 'department') throw forbidden();
    return { departmentId: adminScope.departmentId, targetId: adminScope.departmentId };
  }
  if (body.scope === 'study_program') {
    if (user.role !== 'admin' || adminScope.scope !== 'study_program') throw forbidden();
    const programId = adminScope.studyProgramId;
    if (body.studyProgramId && body.studyProgramId !== programId) throw await deniedNotFound(user, 'study_program', body.studyProgramId, ipAddress);
    if (body.classGroupId) {
      const group = await query('SELECT 1 FROM class_groups WHERE id = $1 AND study_program_id = $2', [body.classGroupId, programId]);
      if (!group.rows[0]) throw await deniedNotFound(user, 'class_group', body.classGroupId, ipAddress);
    }
    return { studyProgramId: programId, targetId: programId };
  }
  if (user.role !== 'lecturer') throw forbidden();
  const teaches = await query('SELECT 1 FROM class_lecturers WHERE class_id = $1 AND lecturer_id = $2', [body.classId, user.id]);
  if (!teaches.rows[0]) throw await deniedNotFound(user, 'class', body.classId, ipAddress);
  return { classId: body.classId, targetId: body.classId };
}

async function getOne(id) {
  const result = await query(`${SELECT} WHERE a.id = $1`, [id]);
  return (await toItems(result.rows))[0];
}

async function createAnnouncement(user, adminScope, body, ipAddress) {
  const target = await resolveTarget(user, adminScope, body, ipAddress);
  const audience = body.scope === 'class' ? 'all' : body.audience;
  const id = await withTransaction(async (client) => {
    const created = await client.query(
      `INSERT INTO announcements (author_id, scope, department_id, study_program_id, class_id, audience, cohort_year, class_group_id,
         title, body, pinned, expires_at)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12) RETURNING id`,
      [user.id, body.scope, target.departmentId ?? null, target.studyProgramId ?? null, target.classId ?? null, audience,
        body.cohortYear ?? null, body.classGroupId ?? null, body.title, body.body, body.pinned, body.expiresAt],
    );
    const newId = created.rows[0].id;
    await adminAudit(client, {
      adminId: user.id, action: 'ANNOUNCEMENT_CREATED', entityType: 'announcement', entityId: newId, ipAddress,
      metadata: { scope: body.scope, targetId: target.targetId },
    });
    return newId;
  });
  return getOne(id);
}

async function updateAnnouncement(user, id, body, ipAddress) {
  await withTransaction(async (client) => {
    const row = (await client.query('SELECT scope, author_id, COALESCE(department_id, study_program_id, class_id) AS target_id FROM announcements WHERE id = $1 FOR UPDATE', [id])).rows[0];
    if (!row || row.author_id !== user.id) throw notFound();
    const audience = row.scope === 'class' ? 'all' : (body.audience ?? null);
    await client.query(
      `UPDATE announcements SET title = $2, body = $3, pinned = $4, expires_at = $5, audience = COALESCE($6, audience), updated_at = now()
       WHERE id = $1`,
      [id, body.title, body.body, body.pinned, body.expiresAt, audience],
    );
    await adminAudit(client, {
      adminId: user.id, action: 'ANNOUNCEMENT_UPDATED', entityType: 'announcement', entityId: id, ipAddress,
      metadata: { scope: row.scope, targetId: row.target_id },
    });
  });
  return getOne(id);
}

/** Hapus: pembuat, admin jurusan (semua), admin prodi (pengumuman prodinya atau kelas di prodinya). */
async function deleteAnnouncement(user, adminScope, id, ipAddress) {
  await withTransaction(async (client) => {
    const row = (await client.query(
      `SELECT a.scope, a.author_id, COALESCE(a.department_id, a.study_program_id, a.class_id) AS target_id,
              COALESCE(a.study_program_id, g.study_program_id) AS program_id
       FROM announcements a LEFT JOIN classes k ON k.id = a.class_id LEFT JOIN class_groups g ON g.id = k.class_group_id
       WHERE a.id = $1 FOR UPDATE OF a`, [id],
    )).rows[0];
    const allowed = row && (row.author_id === user.id
      || (user.role === 'admin' && adminScope.scope === 'department')
      || (user.role === 'admin' && adminScope.scope === 'study_program' && row.program_id === adminScope.studyProgramId));
    if (!allowed) throw notFound();
    await client.query('DELETE FROM announcements WHERE id = $1', [id]);
    await adminAudit(client, {
      adminId: user.id, action: 'ANNOUNCEMENT_DELETED', entityType: 'announcement', entityId: id, ipAddress,
      metadata: { scope: row.scope, targetId: row.target_id },
    });
  });
  return { id };
}

module.exports = {
  visibleAnnouncements, myAnnouncements, announcementsForClass, createAnnouncement, updateAnnouncement, deleteAnnouncement,
};
