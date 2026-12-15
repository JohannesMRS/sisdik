/**
 * Cek bentrok jadwal (Fase 4A): ruang, dosen pengampu, dan rombel pada hari & jam yang beririsan di periode sama.
 * Rentang setengah terbuka [mulai, selesai): selesai = mulai kelas lain bukan bentrok.
 * Tidak bergantung pada modul admin agar bisa dipakai juga saat mengganti dosen pengampu.
 */
const { publicError } = require('../../middlewares/authenticate');
const { computeSemester, classGroupName } = require('../../utils/semester');

const DAYS = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];
const hhmm = (time) => String(time).slice(0, 5);
const slotText = (row) => `${DAYS[row.day_of_week - 1]} ${hhmm(row.start_time)}–${hhmm(row.end_time)}`;

// Slot kelas lain yang beririsan, beserta label kelasnya ("TRPL302 TRPL 3A").
const OVERLAP_SELECT = `
  SELECT s.day_of_week, s.start_time, s.end_time, s.room, co.code AS course_code,
         cg.cohort_year, cg.section, sp.code AS program_code, ap.start_year, ap.term
  FROM class_schedules s
  JOIN classes c ON c.id = s.class_id
  JOIN courses co ON co.id = c.course_id
  JOIN class_groups cg ON cg.id = c.class_group_id
  JOIN study_programs sp ON sp.id = cg.study_program_id
  JOIN academic_periods ap ON ap.id = s.academic_period_id
  WHERE s.academic_period_id = $1 AND s.day_of_week = $2 AND s.start_time < $4::time AND s.end_time > $3::time
    AND ($5::uuid IS NULL OR s.id <> $5)`;

function classLabel(row) {
  const semester = computeSemester({ startYear: row.start_year, term: row.term }, { cohortYear: row.cohort_year });
  return `${row.course_code} ${classGroupName(row.program_code, semester, row.section, row.cohort_year)}`;
}

function conflict(code, message, row) {
  // details tetap berbentuk array seperti error lain; satu entri berisi kelas penyebab bentrok.
  return publicError(409, code, message, [{
    field: 'schedule', message, classLabel: classLabel(row), dayOfWeek: row.day_of_week, startTime: hhmm(row.start_time), endTime: hhmm(row.end_time),
  }]);
}

/**
 * Lempar 409 bila slot bentrok. `lecturerIds` default = pengampu kelas saat ini.
 * @param {import('pg').PoolClient} client
 */
async function assertNoConflicts(client, { classId, periodId, dayOfWeek, startTime, endTime, room = null, excludeId = null, lecturerIds = null }) {
  const base = [periodId, dayOfWeek, startTime, endTime, excludeId];
  if (room) {
    const hit = (await client.query(`${OVERLAP_SELECT} AND s.room = $6 LIMIT 1`, [...base, room])).rows[0];
    if (hit) throw conflict('ROOM_CONFLICT', `Ruang ${room} sudah dipakai ${classLabel(hit)} (${slotText(hit)}).`, hit);
  }
  const lecturers = lecturerIds
    ?? (await client.query('SELECT lecturer_id FROM class_lecturers WHERE class_id = $1', [classId])).rows.map((row) => row.lecturer_id);
  if (lecturers.length) {
    const lecturerHit = (await client.query(
      `SELECT o.*, l.full_name AS lecturer_name
       FROM (${OVERLAP_SELECT.replace('SELECT s.day_of_week', 'SELECT s.class_id, s.day_of_week')} AND s.class_id <> $6) o
       JOIN class_lecturers cl ON cl.class_id = o.class_id AND cl.lecturer_id = ANY($7::uuid[])
       JOIN lecturers l ON l.user_id = cl.lecturer_id
       LIMIT 1`, [...base, classId, lecturers],
    )).rows[0];
    if (lecturerHit) {
      throw conflict('LECTURER_CONFLICT', `${lecturerHit.lecturer_name} sudah mengajar ${classLabel(lecturerHit)} (${slotText(lecturerHit)}).`, lecturerHit);
    }
  }
  const groupHit = (await client.query(
    `${OVERLAP_SELECT}
       AND c.class_group_id = (SELECT class_group_id FROM classes WHERE id = $6) LIMIT 1`, [...base, classId],
  )).rows[0];
  if (groupHit) {
    const group = classLabel(groupHit).split(' ').slice(1).join(' ');
    throw conflict('CLASS_GROUP_CONFLICT', `Rombel ${group} sudah ada kuliah ${classLabel(groupHit)} (${slotText(groupHit)}).`, groupHit);
  }
}

/** Saat pengampu diganti: setiap slot kelas dicek terhadap jadwal dosen baru. */
async function assertLecturersFree(client, classId, lecturerIds) {
  const slots = (await client.query(
    'SELECT id, academic_period_id, day_of_week, start_time, end_time FROM class_schedules WHERE class_id = $1', [classId],
  )).rows;
  for (const slot of slots) {
    await assertNoConflicts(client, {
      classId, periodId: slot.academic_period_id, dayOfWeek: slot.day_of_week,
      startTime: slot.start_time, endTime: slot.end_time, excludeId: slot.id, lecturerIds,
    });
  }
}

module.exports = { assertNoConflicts, assertLecturersFree, hhmm, DAYS };
