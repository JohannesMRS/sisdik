/**
 * Test SQL dosen terhadap PostgreSQL sungguhan (database `*_test`).
 *
 * Dijalankan hanya lewat `npm run test:db` (RUN_DB_TESTS=1). Semua data dibuat di dalam satu
 * transaksi lalu di-ROLLBACK, sehingga database uji tidak berubah.
 * URL: TEST_DATABASE_URL, atau DATABASE_URL dengan nama database diganti `sisdik_test`.
 */
require('dotenv').config({ path: require('path').resolve(__dirname, '../../.env') });
const { Client } = require('pg');

const runDbTests = process.env.RUN_DB_TESTS === '1';

function testDatabaseUrl() {
  if (process.env.TEST_DATABASE_URL) return process.env.TEST_DATABASE_URL;
  if (!process.env.DATABASE_URL) return null;
  const url = new URL(process.env.DATABASE_URL);
  url.pathname = '/sisdik_test';
  return url.toString();
}

// Semua query service diarahkan ke satu client transaksi milik test.
let mockClient;
jest.mock('../../src/config/db', () => ({
  query: (text, params) => mockClient.query(text, params),
  pool: { connect: async () => ({ query: (t, p) => mockClient.query(t, p), release: () => {} }) },
  testConnection: async () => {},
}));

const service = require('../../src/modules/lecturers/service');

const describeDb = runDbTests ? describe : describe.skip;

describeDb('SQL modul dosen (database uji)', () => {
  const suffix = Date.now().toString().slice(-8);
  const ids = {};
  const futureDeadline = () => new Date(Date.now() + 7 * 24 * 60 * 60 * 1000).toISOString();

  async function insertUser(identifier, role) {
    const result = await mockClient.query(
      `INSERT INTO users (identifier, role, password_hash, must_change_password)
       VALUES ($1, $2, 'bukan-hash-asli', false) RETURNING id`,
      [identifier, role],
    );
    return result.rows[0].id;
  }

  beforeAll(async () => {
    const url = testDatabaseUrl();
    if (!url) throw new Error('DATABASE_URL atau TEST_DATABASE_URL wajib diisi untuk test:db.');
    const databaseName = new URL(url).pathname.slice(1);
    // Pengaman: jangan pernah menjalankan test ini pada database selain database uji.
    if (!databaseName.endsWith('_test')) {
      throw new Error(`Test DB hanya boleh pada database *_test, bukan "${databaseName}".`);
    }
    mockClient = new Client({ connectionString: url });
    await mockClient.connect();
    await mockClient.query('BEGIN');

    ids.lecturer = await insertUser(`T${suffix}L1`, 'lecturer');
    ids.otherLecturer = await insertUser(`T${suffix}L2`, 'lecturer');
    ids.student = await insertUser(`T${suffix}S1`, 'student');
    await mockClient.query('INSERT INTO lecturers (user_id, full_name) VALUES ($1, $2), ($3, $4)', [
      ids.lecturer, 'Dosen Uji', ids.otherLecturer, 'Dosen Lain',
    ]);
    await mockClient.query('INSERT INTO students (user_id, full_name) VALUES ($1, $2)', [ids.student, 'Mahasiswa Uji']);
    ids.course = (await mockClient.query(
      `INSERT INTO courses (code, name, credits, semester) VALUES ($1, 'MK Uji', 3, 1) RETURNING id`,
      [`T${suffix}`],
    )).rows[0].id;
    await mockClient.query('INSERT INTO lecturer_courses (lecturer_id, course_id) VALUES ($1, $2), ($3, $2)', [
      ids.lecturer, ids.course, ids.otherLecturer,
    ]);
    await mockClient.query(
      `INSERT INTO student_courses (student_id, course_id, academic_term) VALUES ($1, $2, '2026/2027 Ganjil')`,
      [ids.student, ids.course],
    );

    const withSubmission = await service.createAssignment(ids.lecturer, ids.course, {
      title: 'Tugas Ada Pengumpulan', description: 'Uji', deadline: futureDeadline(),
    }, '127.0.0.1');
    ids.assignmentWithSubmission = withSubmission.id;
    const withoutSubmission = await service.createAssignment(ids.lecturer, ids.course, {
      title: 'Tugas Kosong', description: 'Uji', deadline: futureDeadline(),
    }, '127.0.0.1');
    ids.assignmentEmpty = withoutSubmission.id;

    ids.submission = (await mockClient.query(
      `INSERT INTO assignment_submissions
         (assignment_id, student_id, original_filename, stored_filename, mime_type, size_bytes, sha256)
       VALUES ($1, $2, 'laporan.pdf', $3, 'application/pdf', 1234, $4) RETURNING id`,
      [ids.assignmentWithSubmission, ids.student, `t-${suffix}.pdf`, 'a'.repeat(64)],
    )).rows[0].id;
  });

  afterAll(async () => {
    if (mockClient) {
      await mockClient.query('ROLLBACK');
      await mockClient.end();
    }
  });

  it('home dan daftar MK dosen dapat dieksekusi', async () => {
    const home = await service.getHomeAssignments(ids.lecturer);
    expect(home.map((item) => item.id)).toEqual(
      expect.arrayContaining([ids.assignmentWithSubmission, ids.assignmentEmpty]),
    );
    const courses = await service.getCourses(ids.lecturer);
    expect(courses.map((course) => course.id)).toContain(ids.course);
    const detail = await service.getCourseAssignments(ids.lecturer, ids.course, '127.0.0.1');
    expect(detail.assignments).toHaveLength(2);
  });

  it('daftar pengumpulan memuat info MK dan pengumpulan mahasiswa (regresi JOIN courses)', async () => {
    const result = await service.getSubmissions(ids.lecturer, ids.assignmentWithSubmission, '127.0.0.1');
    expect(result.assignment.courseCode).toBe(`T${suffix}`);
    expect(result.assignment.courseName).toBe('MK Uji');
    expect(result.submissions).toHaveLength(1);
    expect(result.submissions[0]).toMatchObject({ nim: `T${suffix}S1`, originalFilename: 'laporan.pdf' });
  });

  it('ubah tugas berhasil untuk pemilik', async () => {
    const updated = await service.updateAssignment(ids.lecturer, ids.assignmentEmpty, {
      title: 'Tugas Kosong (Revisi)', description: 'Uji', deadline: futureDeadline(),
    }, '127.0.0.1');
    expect(updated.title).toBe('Tugas Kosong (Revisi)');
  });

  it('hapus tugas yang punya pengumpulan ditolak 409, tanpa pengumpulan berhasil', async () => {
    await expect(service.deleteAssignment(ids.lecturer, ids.assignmentWithSubmission, '127.0.0.1'))
      .rejects.toMatchObject({ status: 409 });
    await expect(service.deleteAssignment(ids.lecturer, ids.assignmentEmpty, '127.0.0.1')).resolves.toBeNull();
  });

  it('dosen lain yang mengampu MK sama tetap tidak bisa mengakses tugas buatan dosen lain (404)', async () => {
    await expect(service.getSubmissions(ids.otherLecturer, ids.assignmentWithSubmission, '127.0.0.1'))
      .rejects.toMatchObject({ status: 404 });
  });

  it('unduh file yang tidak ada di disk memberi 404, bukan 500', async () => {
    await expect(service.downloadSubmission(ids.lecturer, ids.submission, '127.0.0.1'))
      .rejects.toMatchObject({ status: 404, code: 'FILE_NOT_FOUND' });
  });
});
