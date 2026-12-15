/**
 * Migrasi 14: jadwal per kelas (constraint ruang), pengumuman, kalender. Database uji, di-rollback.
 */
const { openTestTransaction } = require('../helpers/test-db');
const { createUser, createPeriod, createClassGroup, createClass } = require('../helpers/api-fixtures');

let db;
const suffix = Date.now().toString().slice(-6);
const ids = {};

async function errorCode(sql, params = []) {
  await db.client.query('SAVEPOINT m14');
  try {
    await db.client.query(sql, params);
    await db.client.query('RELEASE SAVEPOINT m14');
    return null;
  } catch (error) {
    await db.client.query('ROLLBACK TO SAVEPOINT m14');
    return error.code;
  }
}

const SLOT = `INSERT INTO class_schedules (class_id, academic_period_id, day_of_week, start_time, end_time, room)
  VALUES ($1, $2, $3, $4, $5, $6)`;

async function course(code) {
  return (await db.client.query(
    `INSERT INTO courses (code, name, credits, semester, study_program_id)
     VALUES ($1, 'MK Jadwal', 2, 3, (SELECT id FROM study_programs WHERE code = 'TRPL')) RETURNING id`, [`M14${code}${suffix}`],
  )).rows[0].id;
}

beforeAll(async () => {
  db = await openTestTransaction();
  ids.period = await createPeriod(db, { startYear: 2098, term: 'ganjil', active: true });
  ids.other = await createPeriod(db, { startYear: 2098, term: 'genap' });
  ids.group = await createClassGroup(db, { studyProgramCode: 'TRPL', cohortYear: 2097, section: 'A' });
  ids.l1 = await createUser(db, { identifier: `M14L${suffix}`, role: 'lecturer', fullName: 'Dosen M14' });
  ids.c1 = await createClass(db, { courseId: await course('A'), classGroupId: ids.group, periodId: ids.period, lecturerIds: [ids.l1], coordinatorId: ids.l1 });
  ids.c2 = await createClass(db, { courseId: await course('B'), classGroupId: ids.group, periodId: ids.period, lecturerIds: [ids.l1], coordinatorId: ids.l1 });
  ids.c3 = await createClass(db, { courseId: await course('C'), classGroupId: ids.group, periodId: ids.other, lecturerIds: [ids.l1], coordinatorId: ids.l1 });
  await db.client.query(SLOT, [ids.c1, ids.period, 1, '08:00', '09:40', 'A101']);
});

afterAll(async () => {
  await db.rollback();
});

describe('migrasi 14', () => {
  test('ruang sama, jam beririsan, periode sama → ditolak constraint', async () => {
    expect(await errorCode(SLOT, [ids.c2, ids.period, 1, '09:00', '10:00', 'A101'])).toBe('23P01');
  });

  test('selesai = mulai tidak bentrok; hari lain dan periode lain boleh', async () => {
    expect(await errorCode(SLOT, [ids.c2, ids.period, 1, '09:40', '11:20', 'A101'])).toBeNull();
    expect(await errorCode(SLOT, [ids.c2, ids.period, 2, '08:00', '09:40', 'A101'])).toBeNull();
    expect(await errorCode(SLOT, [ids.c3, ids.other, 1, '08:00', '09:40', 'A101'])).toBeNull();
  });

  test('hari Minggu, jam di luar 06:00–22:00, selesai ≤ mulai, ruang tidak normal → ditolak', async () => {
    expect(await errorCode(SLOT, [ids.c2, ids.period, 7, '13:00', '14:00', 'B1'])).toBe('23514');
    expect(await errorCode(SLOT, [ids.c2, ids.period, 3, '05:30', '07:00', 'B1'])).toBe('23514');
    expect(await errorCode(SLOT, [ids.c2, ids.period, 3, '21:00', '22:30', 'B1'])).toBe('23514');
    expect(await errorCode(SLOT, [ids.c2, ids.period, 3, '10:00', '10:00', 'B1'])).toBe('23514');
    expect(await errorCode(SLOT, [ids.c2, ids.period, 3, '10:00', '11:00', 'b1 '])).toBe('23514');
  });

  test('course_schedules dihapus; announcements dan academic_events ada', async () => {
    const tables = (await db.client.query(
      `SELECT table_name FROM information_schema.tables
       WHERE table_schema = 'public' AND table_name IN ('course_schedules', 'announcements', 'academic_events', 'class_schedules')`,
    )).rows.map((row) => row.table_name).sort();
    expect(tables).toEqual(['academic_events', 'announcements', 'class_schedules']);
  });

  test('sasaran pengumuman harus konsisten dengan scope', async () => {
    const insert = `INSERT INTO announcements (author_id, scope, department_id, study_program_id, class_id, audience, cohort_year, title, body)
      VALUES ($1, $2, $3, $4, $5, $6, $7, 'Judul', 'Isi')`;
    const dept = (await db.client.query("SELECT id FROM departments WHERE code = 'KI'")).rows[0].id;
    const trpl = (await db.client.query("SELECT id FROM study_programs WHERE code = 'TRPL'")).rows[0].id;
    expect(await errorCode(insert, [ids.l1, 'department', dept, null, null, 'all', null])).toBeNull();
    expect(await errorCode(insert, [ids.l1, 'department', dept, null, null, 'all', 2025])).toBe('23514');
    expect(await errorCode(insert, [ids.l1, 'study_program', null, trpl, null, 'students', 2025])).toBeNull();
    expect(await errorCode(insert, [ids.l1, 'class', null, null, null, 'all', null])).toBe('23514');
    expect(await errorCode(insert, [ids.l1, 'class', null, null, ids.c1, 'students', null])).toBe('23514');
  });

  test('agenda: selesai sebelum mulai dan jenis tak dikenal ditolak', async () => {
    const insert = `INSERT INTO academic_events (academic_period_id, title, kind, starts_on, ends_on, created_by)
      VALUES ($1, 'UTS', $2, $3, $4, $5)`;
    expect(await errorCode(insert, [ids.period, 'uts', '2098-10-12', '2098-10-16', ids.l1])).toBeNull();
    expect(await errorCode(insert, [ids.period, 'uts', '2098-10-16', '2098-10-12', ids.l1])).toBe('23514');
    expect(await errorCode(insert, [ids.period, 'ujian', '2098-10-12', '2098-10-16', ids.l1])).toBe('23514');
  });
});
