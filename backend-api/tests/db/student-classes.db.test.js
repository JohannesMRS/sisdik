/**
 * Modul mahasiswa berbasis kelas (Fase 1B): kelas aktif + riwayat, soal & lampiran, anggota dikeluarkan → 404.
 * Database uji, di-rollback.
 */
const fs = require('fs/promises');
const path = require('path');
const request = require('supertest');
const { openTestTransaction } = require('../helpers/test-db');

let mockDb;
jest.mock('../../src/config/db', () => ({
  query: (...args) => mockDb.dbModule.query(...args),
  pool: { connect: (...args) => mockDb.dbModule.pool.connect(...args) },
  testConnection: (...args) => mockDb.dbModule.testConnection(...args),
}));

const app = require('../../src/app');
const { API, createUser, createPeriod, createClassGroup, createClass, tokenFor, auth } = require('../helpers/api-fixtures');

const UPLOADS = path.resolve(__dirname, '../../uploads');
const PPTX_MIME = 'application/vnd.openxmlformats-officedocument.presentationml.presentation';
const suffix = Date.now().toString().slice(-6);
const id = (name) => `M${suffix}${name}`;
const ids = {};
const tokens = {};
const as = (who) => (req) => req.set(auth(tokens[who]));
const attachmentName = `lampiran-${suffix}.pdf`;
const attachmentBytes = Buffer.from(`%PDF-1.7 lampiran ${suffix}`);
const SOAL = 'Bagian A\n\n1. Jelaskan pola MVC.\n2. Bandingkan dengan MVVM.';

async function insertCourse(code, semester) {
  return (await mockDb.client.query(
    `INSERT INTO courses (code, name, credits, semester, study_program_id)
     VALUES ($1, $1, 2, $2, (SELECT id FROM study_programs WHERE code = 'TRPL')) RETURNING id`, [code, semester],
  )).rows[0].id;
}
async function insertAssignment(classId, courseId, title, withAttachment = false) {
  const sha = require('crypto').createHash('sha256').update(attachmentBytes).digest('hex');
  return (await mockDb.client.query(
    `INSERT INTO assignments (class_id, created_by, title, description, deadline,
       attachment_original_filename, attachment_stored_filename, attachment_mime_type, attachment_size_bytes, attachment_sha256)
     VALUES ($1, $2, $3, $4, now() + interval '7 days', $5, $6, $7, $8, $9) RETURNING id`,
    [classId, ids.lecturer, title, SOAL,
      ...(withAttachment ? ['soal.pdf', attachmentName, 'application/pdf', attachmentBytes.length, sha] : [null, null, null, null, null])],
  )).rows[0].id;
}

beforeAll(async () => {
  mockDb = await openTestTransaction();
  await fs.mkdir(path.join(UPLOADS, 'assignment-attachments'), { recursive: true });
  await fs.writeFile(path.join(UPLOADS, 'assignment-attachments', attachmentName), attachmentBytes);
  const oldPeriod = await createPeriod(mockDb, { startYear: 2092, term: 'genap' });
  const period = await createPeriod(mockDb, { startYear: 2093, term: 'ganjil', active: true });
  ids.lecturer = await createUser(mockDb, { identifier: id('L1'), role: 'lecturer', fullName: 'Dosen Koordinator' });
  const group = await createClassGroup(mockDb, { studyProgramCode: 'TRPL', cohortYear: 2092, section: 'A' });
  ids.student = await createUser(mockDb, {
    identifier: id('S1'), role: 'student', fullName: 'Mhs Satu', studyProgramCode: 'TRPL', cohortYear: 2092, classGroupId: group,
  });
  ids.other = await createUser(mockDb, {
    identifier: id('S2'), role: 'student', fullName: 'Mhs Dua', studyProgramCode: 'TRPL', cohortYear: 2092, classGroupId: group,
  });
  const make = async (code, semester, periodId, studentIds) => {
    const courseId = await insertCourse(id(code), semester);
    const classId = await createClass(mockDb, {
      courseId, classGroupId: group, periodId, lecturerIds: [ids.lecturer], coordinatorId: ids.lecturer, studentIds,
    });
    return { courseId, classId };
  };
  ids.active = await make('C1', 3, period, [ids.student, ids.other]);
  ids.old = await make('C0', 2, oldPeriod, [ids.student]);
  ids.removed = await make('C2', 3, period, [ids.student]);
  await mockDb.client.query('UPDATE class_members SET removed_at = now() WHERE class_id = $1', [ids.removed.classId]);
  ids.withFile = await insertAssignment(ids.active.classId, ids.active.courseId, 'Essay MVC', true);
  ids.noFile = await insertAssignment(ids.active.classId, ids.active.courseId, 'Tanpa lampiran');
  ids.removedTask = await insertAssignment(ids.removed.classId, ids.removed.courseId, 'Kelas dikeluarkan');
  tokens.s1 = await tokenFor(app, id('S1'));
});
afterAll(async () => {
  const stored = await mockDb.client.query('SELECT stored_filename FROM assignment_submissions WHERE student_id = $1', [ids.student]);
  await Promise.all(stored.rows.map((row) => fs.rm(path.join(UPLOADS, row.stored_filename), { force: true })));
  await fs.rm(path.join(UPLOADS, 'assignment-attachments', attachmentName), { force: true });
  if (mockDb) await mockDb.rollback();
});

it('daftar kelas: periode aktif dulu, riwayat periode lama, kelas yang dikeluarkan tidak tampil', async () => {
  const response = await as('s1')(request(app).get(`${API}/student/classes`));
  expect(response.status).toBe(200);
  const rows = response.body.data;
  expect(rows.map((row) => row.id)).toEqual([ids.active.classId, ids.old.classId]);
  expect(rows[0]).toMatchObject({ period: { isActive: true }, lecturers: [{ id: ids.lecturer, name: 'Dosen Koordinator', isCoordinator: true }] });
  expect(rows[1].period).toMatchObject({ isActive: false, label: '2092/2093 Genap' });
});

it('detail kelas memuat tugas dengan info lampiran', async () => {
  const response = await as('s1')(request(app).get(`${API}/student/classes/${ids.active.classId}`));
  expect(response.status).toBe(200);
  const byTitle = Object.fromEntries(response.body.data.assignments.map((row) => [row.title, row]));
  expect(byTitle['Essay MVC'].attachment).toEqual({ filename: 'soal.pdf', sizeBytes: attachmentBytes.length });
  expect(byTitle['Tanpa lampiran'].attachment).toBeNull();
});

it('detail tugas memuat soal utuh dan classId', async () => {
  const response = await as('s1')(request(app).get(`${API}/student/assignments/${ids.withFile}`));
  expect(response.body.data).toMatchObject({ description: SOAL, classId: ids.active.classId, attachment: { filename: 'soal.pdf' } });
});

it('unduh lampiran → isi identik + audit; tanpa lampiran → 404', async () => {
  const response = await as('s1')(request(app).get(`${API}/student/assignments/${ids.withFile}/attachment`).buffer(true)
    .parse((res, cb) => { const chunks = []; res.on('data', (c) => chunks.push(c)); res.on('end', () => cb(null, Buffer.concat(chunks))); }));
  expect(response.status).toBe(200);
  expect(Buffer.compare(response.body, attachmentBytes)).toBe(0);
  const audit = await mockDb.client.query("SELECT 1 FROM audit_logs WHERE user_id = $1 AND action = 'ASSIGNMENT_ATTACHMENT_DOWNLOADED'", [ids.student]);
  expect(audit.rowCount).toBe(1);
  expect((await as('s1')(request(app).get(`${API}/student/assignments/${ids.noFile}/attachment`))).status).toBe(404);
});

it('anggota yang dikeluarkan: kelas, tugas, lampiran, riwayat, upload → 404 + ACCESS_DENIED', async () => {
  for (const url of [
    `/student/classes/${ids.removed.classId}`,
    `/student/assignments/${ids.removedTask}`,
    `/student/assignments/${ids.removedTask}/attachment`,
    `/student/assignments/${ids.removedTask}/submissions`,
  ]) {
    expect((await as('s1')(request(app).get(`${API}${url}`))).status).toBe(404);
  }
  const upload = await as('s1')(request(app).post(`${API}/student/assignments/${ids.removedTask}/submissions`)
    .attach('file', Buffer.from('%PDF-1.7 x'), { filename: 'a.pdf', contentType: 'application/pdf' }));
  expect(upload.status).toBe(404);
  const audit = await mockDb.client.query("SELECT 1 FROM audit_logs WHERE user_id = $1 AND action = 'ACCESS_DENIED'", [ids.student]);
  expect(audit.rowCount).toBeGreaterThanOrEqual(5);
});

it('upload PPTX asli diterima; beranda memuat tugas kelas aktif', async () => {
  const upload = await as('s1')(request(app).post(`${API}/student/assignments/${ids.noFile}/submissions`)
    .attach('file', Buffer.from([0x50, 0x4b, 0x03, 0x04, 9, 9]), { filename: 'jawaban.pptx', contentType: PPTX_MIME }));
  expect(upload.status).toBe(201);
  const home = await as('s1')(request(app).get(`${API}/student/home/assignments`));
  expect(home.body.data.map((row) => row.id)).toEqual(expect.arrayContaining([ids.withFile, ids.noFile]));
  expect(home.body.data.map((row) => row.id)).not.toContain(ids.removedTask);
});
