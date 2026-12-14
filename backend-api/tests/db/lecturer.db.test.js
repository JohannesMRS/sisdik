/**
 * Modul dosen berbasis kelas (Fase 1B): Kelas Saya, tugas oleh semua pengampu, lampiran, perwalian.
 * Database uji, di-rollback. File lampiran yang dibuat test dihapus di afterAll.
 */
const fs = require('fs/promises');
const path = require('path');
const crypto = require('crypto');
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

const ATTACHMENT_DIR = path.resolve(__dirname, '../../uploads/assignment-attachments');
const PPTX_MIME = 'application/vnd.openxmlformats-officedocument.presentationml.presentation';
const suffix = Date.now().toString().slice(-6);
const id = (name) => `D${suffix}${name}`;
const ids = {};
const tokens = {};
const as = (who) => (req) => req.set(auth(tokens[who]));
const future = () => new Date(Date.now() + 7 * 24 * 60 * 60 * 1000).toISOString();
const storedFiles = new Set();

const pptx = Buffer.concat([Buffer.from([0x50, 0x4b, 0x03, 0x04]), crypto.randomBytes(64)]);
const pdf = Buffer.from(`%PDF-1.7 soal ${suffix}`);

async function storedAttachment(assignmentId) {
  const row = (await mockDb.client.query('SELECT attachment_stored_filename FROM assignments WHERE id = $1', [assignmentId])).rows[0];
  if (row.attachment_stored_filename) storedFiles.add(row.attachment_stored_filename);
  return row.attachment_stored_filename;
}
const exists = (name) => fs.access(path.join(ATTACHMENT_DIR, name)).then(() => true, () => false);
const createAssignment = (who, classId, body = {}) => as(who)(request(app).post(`${API}/lecturer/classes/${classId}/assignments`)
  .send({ title: 'Tugas', description: 'Jelaskan konsep MVC.', deadline: future(), ...body }));

beforeAll(async () => {
  mockDb = await openTestTransaction();
  const period = await createPeriod(mockDb, { startYear: 2092, term: 'ganjil', active: true });
  ids.l1 = await createUser(mockDb, { identifier: id('L1'), role: 'lecturer', fullName: 'Dosen Koordinator' });
  ids.l2 = await createUser(mockDb, { identifier: id('L2'), role: 'lecturer', fullName: 'Dosen Tim' });
  ids.l3 = await createUser(mockDb, { identifier: id('L3'), role: 'lecturer', fullName: 'Dosen Luar' });
  ids.group = await createClassGroup(mockDb, { studyProgramCode: 'TRPL', cohortYear: 2091, section: 'A', advisorId: ids.l1 });
  ids.student = await createUser(mockDb, {
    identifier: id('S1'), role: 'student', fullName: 'Mhs Satu', studyProgramCode: 'TRPL', cohortYear: 2091, classGroupId: ids.group,
  });
  const course = (await mockDb.client.query(
    `INSERT INTO courses (code, name, credits, semester, study_program_id)
     VALUES ($1, 'Pemrograman Mobile', 3, 3, (SELECT id FROM study_programs WHERE code = 'TRPL')) RETURNING id`, [id('C1')],
  )).rows[0].id;
  ids.class = await createClass(mockDb, {
    courseId: course, classGroupId: ids.group, periodId: period, lecturerIds: [ids.l1, ids.l2], coordinatorId: ids.l1, studentIds: [ids.student],
  });
  for (const who of ['L1', 'L2', 'L3']) tokens[who] = await tokenFor(app, id(who));
});
afterAll(async () => {
  for (const name of storedFiles) await fs.rm(path.join(ATTACHMENT_DIR, name), { force: true });
  if (mockDb) await mockDb.rollback();
});

describe('Kelas Saya', () => {
  it('menampilkan kelas periode aktif dengan tanda koordinator', async () => {
    const coordinator = await as('L1')(request(app).get(`${API}/lecturer/classes`));
    expect(coordinator.status).toBe(200);
    expect(coordinator.body.data).toEqual([expect.objectContaining({
      id: ids.class, isCoordinator: true, classGroupName: 'TRPL 3A', memberCount: 1,
      course: expect.objectContaining({ name: 'Pemrograman Mobile' }),
    })]);
    expect((await as('L2')(request(app).get(`${API}/lecturer/classes`))).body.data[0].isCoordinator).toBe(false);
    expect((await as('L3')(request(app).get(`${API}/lecturer/classes`))).body.data).toEqual([]);
  });

  it('dosen bukan pengampu → 404 + ACCESS_DENIED', async () => {
    expect((await as('L3')(request(app).get(`${API}/lecturer/classes/${ids.class}`))).status).toBe(404);
    expect((await createAssignment('L3', ids.class)).status).toBe(404);
    const audit = await mockDb.client.query("SELECT 1 FROM audit_logs WHERE user_id = $1 AND action = 'ACCESS_DENIED'", [ids.l3]);
    expect(audit.rowCount).toBeGreaterThan(0);
  });
});

describe('tugas oleh semua pengampu', () => {
  it('dosen tim mengubah tugas buatan koordinator dan melihat pengumpulan', async () => {
    const created = await createAssignment('L1', ids.class, { title: 'Essay MVC' });
    expect(created.status).toBe(201);
    ids.assignment = created.body.data.id;
    const updated = await as('L2')(request(app).put(`${API}/lecturer/assignments/${ids.assignment}`)
      .send({ title: 'Essay MVC (revisi)', description: 'Soal baru', deadline: future() }));
    expect(updated.status).toBe(200);
    expect((await as('L2')(request(app).get(`${API}/lecturer/assignments/${ids.assignment}/submissions`))).status).toBe(200);
    const detail = await as('L2')(request(app).get(`${API}/lecturer/classes/${ids.class}`));
    expect(detail.body.data.assignments).toEqual([expect.objectContaining({
      id: ids.assignment, title: 'Essay MVC (revisi)', attachment: null, createdBy: { name: 'Dosen Koordinator' },
    })]);
    expect((await as('L3')(request(app).put(`${API}/lecturer/assignments/${ids.assignment}`)
      .send({ title: 'x', description: '', deadline: future() }))).status).toBe(404);
  });

  it('soal maksimal 20.000 karakter', async () => {
    expect((await createAssignment('L1', ids.class, { description: 'a'.repeat(20000) })).status).toBe(201);
    const tooLong = await createAssignment('L1', ids.class, { description: 'a'.repeat(20001) });
    expect(tooLong.status).toBe(400);
  });

  it('pengumpulan mahasiswa yang sudah dikeluarkan tetap terlihat dosen', async () => {
    await mockDb.client.query(
      `INSERT INTO assignment_submissions (assignment_id, student_id, original_filename, stored_filename, mime_type, size_bytes, sha256)
       VALUES ($1, $2, 'jawaban.pdf', $3, 'application/pdf', 10, $4)`,
      [ids.assignment, ids.student, `x-${suffix}.pdf`, 'a'.repeat(64)],
    );
    await mockDb.client.query('UPDATE class_members SET removed_at = now() WHERE class_id = $1', [ids.class]);
    const response = await as('L1')(request(app).get(`${API}/lecturer/assignments/${ids.assignment}/submissions`));
    // Semua anggota dikeluarkan: hanya yang punya kiriman yang tetap tampil.
    expect(response.body.data.students.filter((row) => row.submission)).toHaveLength(1);
    expect(response.body.data.students.every((row) => row.removed)).toBe(true);
    await mockDb.client.query('UPDATE class_members SET removed_at = NULL WHERE class_id = $1', [ids.class]);
  });
});

describe('lampiran', () => {
  const url = () => `${API}/lecturer/assignments/${ids.attachmentTask}/attachment`;

  it('unggah PPTX lalu unduh → isi identik', async () => {
    ids.attachmentTask = (await createAssignment('L1', ids.class, { title: 'Dengan lampiran' })).body.data.id;
    const uploaded = await as('L2')(request(app).put(url()).attach('file', pptx, { filename: 'slide.pptx', contentType: PPTX_MIME }));
    expect(uploaded.status).toBe(200);
    expect(uploaded.body.data).toEqual({ filename: 'slide.pptx', sizeBytes: pptx.length });
    expect(await exists(await storedAttachment(ids.attachmentTask))).toBe(true);
    const downloaded = await as('L1')(request(app).get(url()).buffer(true).parse((res, cb) => {
      const chunks = []; res.on('data', (chunk) => chunks.push(chunk)); res.on('end', () => cb(null, Buffer.concat(chunks)));
    }));
    expect(downloaded.status).toBe(200);
    expect(Buffer.compare(downloaded.body, pptx)).toBe(0);
  });

  it('ganti lampiran menghapus file lama; ZIP ditolak', async () => {
    const oldName = await storedAttachment(ids.attachmentTask);
    const replaced = await as('L1')(request(app).put(url()).attach('file', pdf, { filename: 'soal.pdf', contentType: 'application/pdf' }));
    expect(replaced.status).toBe(200);
    expect(await exists(oldName)).toBe(false);
    expect(await exists(await storedAttachment(ids.attachmentTask))).toBe(true);
    const zip = await as('L1')(request(app).put(url()).attach('file', pptx, { filename: 'kode.zip', contentType: 'application/zip' }));
    expect(zip.status).toBe(400);
    expect(zip.body.error.code).toBe('FILE_TYPE_NOT_ALLOWED');
  });

  it('hapus lampiran → 204, unduh → 404', async () => {
    const name = await storedAttachment(ids.attachmentTask);
    expect((await as('L1')(request(app).delete(url()))).status).toBe(204);
    expect(await exists(name)).toBe(false);
    expect((await as('L1')(request(app).get(url()))).status).toBe(404);
  });

  it('hapus tugas berlampiran menghapus file', async () => {
    await as('L1')(request(app).put(url()).attach('file', pdf, { filename: 'soal.pdf', contentType: 'application/pdf' }));
    const name = await storedAttachment(ids.attachmentTask);
    expect((await as('L1')(request(app).delete(`${API}/lecturer/assignments/${ids.attachmentTask}`))).status).toBe(200);
    expect(await exists(name)).toBe(false);
  });

  it('dosen luar tidak bisa unggah/unduh lampiran', async () => {
    expect((await as('L3')(request(app).put(`${API}/lecturer/assignments/${ids.assignment}/attachment`)
      .attach('file', pdf, { filename: 'soal.pdf', contentType: 'application/pdf' }))).status).toBe(404);
    expect((await as('L3')(request(app).get(`${API}/lecturer/assignments/${ids.assignment}/attachment`))).status).toBe(404);
  });
});

describe('beranda dan perwalian', () => {
  it('beranda dosen tim memuat tugas kelasnya', async () => {
    const response = await as('L2')(request(app).get(`${API}/lecturer/home/assignments`));
    expect(response.status).toBe(200);
    expect(response.body.data.map((row) => row.id)).toContain(ids.assignment);
  });

  it('perwalian hanya rombel yang diwalikan', async () => {
    const advisor = await as('L1')(request(app).get(`${API}/lecturer/advisees`));
    expect(advisor.body.data).toEqual([{
      classGroup: { id: ids.group, name: 'TRPL 3A' },
      students: [expect.objectContaining({ id: ids.student, nim: id('S1'), status: 'aktif', semester: 3 })],
    }]);
    expect((await as('L2')(request(app).get(`${API}/lecturer/advisees`))).body.data).toEqual([]);
  });
});
