/**
 * Jadwal per kelas (Fase 4A). Admin mengelola slot kelas dalam cakupannya; mahasiswa/dosen membaca
 * jadwal kelasnya, jadwal hari ini (WIB), dan jadwal mingguan dosen.
 */
const { query } = require('../../config/db');
const { publicError } = require('../../middlewares/authenticate');
const { withTransaction, adminAudit, notFound } = require('../admin/helpers');
const { scopedClass } = require('../admin/classes.service');
const { computeSemester, classGroupName } = require('../../utils/semester');
const { assertNoConflicts, hhmm } = require('./conflicts');

const toSlot = (row) => ({ id: row.id, dayOfWeek: row.day_of_week, startTime: hhmm(row.start_time), endTime: hhmm(row.end_time), room: row.room });
const runner = (client) => (sql, params) => client.query(sql, params);

async function slotsOf(run, classId) {
  const result = await run(
    'SELECT id, day_of_week, start_time, end_time, room FROM class_schedules WHERE class_id = $1 ORDER BY day_of_week, start_time', [classId],
  );
  return result.rows.map(toSlot);
}

/** Kelas boleh dijadwalkan bila periodenya aktif atau belum berakhir. */
async function assertSchedulable(client, row) {
  const period = (await client.query('SELECT is_active, ends_on < current_date AS ended FROM academic_periods WHERE id = $1', [row.academic_period_id])).rows[0];
  if (!period.is_active && period.ended) throw publicError(400, 'PERIOD_CLOSED', 'Jadwal kelas periode yang sudah lewat tidak bisa diubah.');
}

/** Simpan slot; pelanggaran constraint ruang (balapan dua admin) dijawab 409, bukan 500. */
async function saveSlot(client, { classId, periodId, dayOfWeek, startTime, endTime, room, id = null }) {
  try {
    const result = id
      ? await client.query(
        `UPDATE class_schedules SET day_of_week = $2, start_time = $3, end_time = $4, room = $5 WHERE id = $1 RETURNING id`,
        [id, dayOfWeek, startTime, endTime, room],
      )
      : await client.query(
        `INSERT INTO class_schedules (class_id, academic_period_id, day_of_week, start_time, end_time, room)
         VALUES ($1, $2, $3, $4, $5, $6) RETURNING id`,
        [classId, periodId, dayOfWeek, startTime, endTime, room],
      );
    return result.rows[0].id;
  } catch (error) {
    if (error?.code === '23P01') throw publicError(409, 'ROOM_CONFLICT', `Ruang ${room} sudah dipakai kelas lain pada jam tersebut.`);
    throw error;
  }
}

async function listSchedules(scope, classId) {
  await scopedClass(query, scope, classId);
  return slotsOf(query, classId);
}

async function createSchedule(scope, classId, body, ipAddress) {
  return withTransaction(async (client) => {
    const row = await scopedClass(runner(client), scope, classId);
    await assertSchedulable(client, row);
    await assertNoConflicts(client, { classId, periodId: row.academic_period_id, ...body });
    const id = await saveSlot(client, { classId, periodId: row.academic_period_id, ...body });
    await adminAudit(client, { adminId: scope.adminId, action: 'CLASS_SCHEDULE_CREATED', entityType: 'class_schedule', entityId: id, ipAddress, metadata: { classId } });
    return slotsOf(runner(client), classId);
  });
}

async function scopedSlot(client, scope, classId, scheduleId) {
  const row = await scopedClass(runner(client), scope, classId);
  const slot = await client.query('SELECT id FROM class_schedules WHERE id = $1 AND class_id = $2 FOR UPDATE', [scheduleId, classId]);
  if (!slot.rows[0]) throw notFound();
  return row;
}

async function updateSchedule(scope, classId, scheduleId, body, ipAddress) {
  return withTransaction(async (client) => {
    const row = await scopedSlot(client, scope, classId, scheduleId);
    await assertSchedulable(client, row);
    await assertNoConflicts(client, { classId, periodId: row.academic_period_id, ...body, excludeId: scheduleId });
    await saveSlot(client, { classId, periodId: row.academic_period_id, ...body, id: scheduleId });
    await adminAudit(client, { adminId: scope.adminId, action: 'CLASS_SCHEDULE_UPDATED', entityType: 'class_schedule', entityId: scheduleId, ipAddress, metadata: { classId } });
    return slotsOf(runner(client), classId);
  });
}

async function deleteSchedule(scope, classId, scheduleId, ipAddress) {
  return withTransaction(async (client) => {
    const row = await scopedSlot(client, scope, classId, scheduleId);
    await assertSchedulable(client, row);
    await client.query('DELETE FROM class_schedules WHERE id = $1', [scheduleId]);
    await adminAudit(client, { adminId: scope.adminId, action: 'CLASS_SCHEDULE_DELETED', entityType: 'class_schedule', entityId: scheduleId, ipAddress, metadata: { classId } });
    return slotsOf(runner(client), classId);
  });
}

/** Map classId → slot[] untuk daftar/detail kelas mahasiswa & dosen. */
async function schedulesForClasses(classIds) {
  const byClass = new Map();
  if (!classIds.length) return byClass;
  const result = await query(
    `SELECT id, class_id, day_of_week, start_time, end_time, room FROM class_schedules
     WHERE class_id = ANY($1::uuid[]) ORDER BY day_of_week, start_time`, [classIds],
  );
  for (const row of result.rows) {
    if (!byClass.has(row.class_id)) byClass.set(row.class_id, []);
    byClass.get(row.class_id).push(toSlot(row));
  }
  return byClass;
}

const ITEM_SELECT = `
  SELECT s.class_id, s.day_of_week, s.start_time, s.end_time, s.room, co.code AS course_code, co.name AS course_name,
         cg.cohort_year, cg.section, sp.code AS program_code, ap.start_year, ap.term
  FROM class_schedules s
  JOIN classes c ON c.id = s.class_id
  JOIN courses co ON co.id = c.course_id
  JOIN class_groups cg ON cg.id = c.class_group_id
  JOIN study_programs sp ON sp.id = cg.study_program_id
  JOIN academic_periods ap ON ap.id = s.academic_period_id AND ap.is_active`;

const MEMBER_FILTER = 'EXISTS (SELECT 1 FROM class_members m WHERE m.class_id = s.class_id AND m.student_id = $1 AND m.removed_at IS NULL)';
const LECTURER_FILTER = 'EXISTS (SELECT 1 FROM class_lecturers cl WHERE cl.class_id = s.class_id AND cl.lecturer_id = $1)';
const TODAY_DOW = "EXTRACT(ISODOW FROM now() AT TIME ZONE 'Asia/Jakarta')";

function toItem(row) {
  const semester = computeSemester({ startYear: row.start_year, term: row.term }, { cohortYear: row.cohort_year });
  return {
    classId: row.class_id,
    dayOfWeek: row.day_of_week,
    courseCode: row.course_code,
    courseName: row.course_name,
    classLabel: classGroupName(row.program_code, semester, row.section, row.cohort_year),
    startTime: hhmm(row.start_time),
    endTime: hhmm(row.end_time),
    room: row.room,
  };
}

/** Jadwal hari ini (WIB) milik mahasiswa (anggota aktif) atau dosen (pengampu), urut jam. */
async function todaySchedule({ studentId = null, lecturerId = null }) {
  const filter = studentId ? MEMBER_FILTER : LECTURER_FILTER;
  const result = await query(
    `${ITEM_SELECT} WHERE ${filter} AND s.day_of_week = ${TODAY_DOW} ORDER BY s.start_time, co.code`, [studentId ?? lecturerId],
  );
  return result.rows.map(toItem);
}

/** Jadwal mingguan dosen: Senin–Sabtu, hari tanpa kuliah tetap dikirim dengan items kosong. */
async function weeklySchedule(lecturerId) {
  const result = await query(`${ITEM_SELECT} WHERE ${LECTURER_FILTER} ORDER BY s.day_of_week, s.start_time, co.code`, [lecturerId]);
  const items = result.rows.map(toItem);
  return [1, 2, 3, 4, 5, 6].map((dayOfWeek) => ({ dayOfWeek, items: items.filter((item) => item.dayOfWeek === dayOfWeek) }));
}

module.exports = {
  listSchedules, createSchedule, updateSchedule, deleteSchedule, saveSlot,
  schedulesForClasses, todaySchedule, weeklySchedule,
};
