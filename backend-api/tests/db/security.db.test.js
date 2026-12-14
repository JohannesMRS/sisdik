/**
 * Matriks keamanan Phase 6 lewat HTTP (supertest) + PostgreSQL sungguhan (database *_test).
 * Seluruh data dibuat di satu transaksi lalu di-ROLLBACK; file upload uji dihapus di afterAll.
 */
const crypto = require('crypto');
const fs = require('fs/promises');
const path = require('path');
const jwt = require('jsonwebtoken');
const request = require('supertest');
const { openTestTransaction } = require('../helpers/test-db');

let mockDb;
jest.mock('../../src/config/db', () => ({
  query: (...args) => mockDb.dbModule.query(...args),
  pool: { connect: (...args) => mockDb.dbModule.pool.connect(...args) },
  testConnection: (...args) => mockDb.dbModule.testConnection(...args),
}));

const app = require('../../src/app');
const { hashPassword } = require('../../src/utils/password');
const { createPeriod, createClassGroup, createClass } = require('../helpers/api-fixtures');

const API = '/api/v1';
const PASSWORD = 'Rahasia123';
const suffix = Date.now().toString().slice(-7);
const ids = {};
const uploadedFiles = [];
const tokensSeen = [];
const futureDeadline = () => new Date(Date.now() + 7 * 24 * 60 * 60 * 1000).toISOString();
const pdfBuffer = Buffer.from('%PDF-1.4\n% Uji SISDIK\n1 0 obj << /Type /Catalog >> endobj\ntrailer << /Root 1 0 R >>\n%%EOF\n');

async function db(text, params) {
  return mockDb.client.query(text, params);
}

async function createUser(identifier, role, fullName, gpa = 3.25) {
  const hash = await hashPassword(PASSWORD);
  const id = (await db(
    `INSERT INTO users (identifier, role, password_hash, must_change_password)
     VALUES ($1, $2, $3, false) RETURNING id`,
    [identifier, role, hash],
  )).rows[0].id;
  if (role === 'student') {
    await db('INSERT INTO students (user_id, full_name, gpa) VALUES ($1, $2, $3)', [id, fullName, gpa]);
  } else {
    await db('INSERT INTO lecturers (user_id, full_name) VALUES ($1, $2)', [id, fullName]);
  }
  return id;
}

async function login(identifier, password = PASSWORD) {
  const response = await request(app).post(`${API}/auth/login`).send({ identifier, password });
  if (response.body.data?.token) tokensSeen.push(response.body.data.token);
  return response;
}

async function tokenFor(identifier) {
  const response = await login(identifier);
  expect(response.status).toBe(200);
  return response.body.data.token;
}

const auth = (token) => ({ Authorization: `Bearer ${token}` });
const base64url = (value) => Buffer.from(JSON.stringify(value)).toString('base64url');

beforeAll(async () => {
  mockDb = await openTestTransaction();
  const id = (name) => `T${suffix}${name}`;
  ids.studentA = await createUser(id('SA'), 'student', 'Mahasiswa A');
  ids.studentB = await createUser(id('SB'), 'student', 'Mahasiswa B');
  ids.lecturerA = await createUser(id('LA'), 'lecturer', 'Dosen A');
  ids.lecturerB = await createUser(id('LB'), 'lecturer', 'Dosen B');

  const course = async (code) => (await db(
    `INSERT INTO courses (code, name, credits, semester) VALUES ($1, $2, 3, 1) RETURNING id`, [code, `MK ${code}`],
  )).rows[0].id;
  ids.courseA = await course(`T${suffix}A`);
  ids.courseB = await course(`T${suffix}B`);
  // Kelas: MK A diajar dosen A untuk mahasiswa A; MK B diajar dosen B untuk mahasiswa B.
  const period = await createPeriod(mockDb, { startYear: 2094, term: 'ganjil', active: true });
  const group = await createClassGroup(mockDb, { studyProgramCode: 'TRPL', cohortYear: 2094, section: 'A' });
  ids.classA = await createClass(mockDb, {
    courseId: ids.courseA, classGroupId: group, periodId: period, lecturerIds: [ids.lecturerA], coordinatorId: ids.lecturerA, studentIds: [ids.studentA],
  });
  ids.classB = await createClass(mockDb, {
    courseId: ids.courseB, classGroupId: group, periodId: period, lecturerIds: [ids.lecturerB], coordinatorId: ids.lecturerB, studentIds: [ids.studentB],
  });
  const assignment = async (classId, lecturerId, title) => (await db(
    `INSERT INTO assignments (class_id, created_by, title, deadline) VALUES ($1, $2, $3, $4) RETURNING id`,
    [classId, lecturerId, title, futureDeadline()],
  )).rows[0].id;
  ids.assignmentA = await assignment(ids.classA, ids.lecturerA, 'Tugas A');
  ids.assignmentB = await assignment(ids.classB, ids.lecturerB, 'Tugas B');
  // Pengumpulan hanya sekali (Fase 2A): tiap skenario upload memakai tugasnya sendiri.
  ids.assignmentSha = await assignment(ids.classA, ids.lecturerA, 'Tugas SHA');
  ids.assignmentUtf8 = await assignment(ids.classA, ids.lecturerA, 'Tugas UTF-8');
});

afterAll(async () => {
  if (!mockDb) return;
  const stored = await db(
    'SELECT stored_filename FROM assignment_submissions WHERE student_id = ANY($1)',
    [[ids.studentA, ids.studentB]],
  );
  uploadedFiles.push(...stored.rows.map((row) => row.stored_filename));
  await mockDb.rollback();
  // Hapus hanya file yang dibuat test ini.
  await Promise.all(uploadedFiles.map((name) =>
    fs.rm(path.resolve(__dirname, '../../uploads', name), { force: true })));
});

describe('Login', () => {
  it('kredensial benar menghasilkan token JWT HS256 berisi sub, role, jti', async () => {
    const response = await login(`T${suffix}SA`);
    expect(response.status).toBe(200);
    const decoded = jwt.decode(response.body.data.token, { complete: true });
    expect(decoded.header.alg).toBe('HS256');
    expect(decoded.payload).toMatchObject({ sub: ids.studentA, role: 'student' });
    expect(decoded.payload.jti).toBeTruthy();
  });

  it('password salah dan akun tidak ada memberi respons yang identik', async () => {
    const wrongPassword = await login(`T${suffix}SA`, 'SalahSekali1');
    const unknownUser = await login(`T${suffix}TIDAKADA`, 'SalahSekali1');
    expect(wrongPassword.status).toBe(401);
    expect(unknownUser.status).toBe(401);
    expect(wrongPassword.body).toEqual(unknownUser.body);
    expect(wrongPassword.body.error.code).toBe('INVALID_CREDENTIALS');
  });
});

describe('JWT', () => {
  let token;
  let payload;
  beforeAll(async () => {
    token = await tokenFor(`T${suffix}SA`);
    payload = jwt.decode(token);
  });

  it('token valid diterima', async () => {
    expect((await request(app).get(`${API}/me`).set(auth(token))).status).toBe(200);
  });

  it.each([
    ['tanpa token', null],
    ['token rusak', 'bukan.token.jwt'],
  ])('%s ditolak 401', async (_, value) => {
    const req = request(app).get(`${API}/me`);
    const response = value ? await req.set(auth(value)) : await req;
    expect(response.status).toBe(401);
  });

  it('token kedaluwarsa ditolak 401 TOKEN_EXPIRED', async () => {
    const expired = jwt.sign(
      { sub: payload.sub, role: payload.role, jti: payload.jti, exp: Math.floor(Date.now() / 1000) - 60 },
      process.env.JWT_SECRET,
      { algorithm: 'HS256' },
    );
    const response = await request(app).get(`${API}/me`).set(auth(expired));
    expect(response.status).toBe(401);
    expect(response.body.error.code).toBe('TOKEN_EXPIRED');
  });

  it('alg none ditolak 401', async () => {
    const unsigned = `${base64url({ alg: 'none', typ: 'JWT' })}.${base64url(payload)}.`;
    expect((await request(app).get(`${API}/me`).set(auth(unsigned))).status).toBe(401);
  });

  it('payload diubah (role → lecturer) dengan tanda tangan lama ditolak 401', async () => {
    const [header, , signature] = token.split('.');
    const tampered = `${header}.${base64url({ ...payload, role: 'lecturer' })}.${signature}`;
    expect((await request(app).get(`${API}/lecturer/classes`).set(auth(tampered))).status).toBe(401);
  });

  it('token ditandatangani rahasia lain ditolak 401', async () => {
    const forged = jwt.sign({ sub: payload.sub, role: 'lecturer', jti: payload.jti }, 'rahasia-penyerang-yang-berbeda-32-karakter', { algorithm: 'HS256' });
    expect((await request(app).get(`${API}/me`).set(auth(forged))).status).toBe(401);
  });
});

describe('Revokasi sesi', () => {
  it('token setelah logout ditolak 401 TOKEN_REVOKED', async () => {
    const token = await tokenFor(`T${suffix}SB`);
    expect((await request(app).post(`${API}/auth/logout`).set(auth(token))).status).toBeLessThan(300);
    const response = await request(app).get(`${API}/me`).set(auth(token));
    expect(response.status).toBe(401);
    expect(response.body.error.code).toBe('TOKEN_REVOKED');
  });

  it('token lama setelah ganti password ditolak, password baru bisa login', async () => {
    const identifier = `T${suffix}LB`;
    const oldToken = await tokenFor(identifier);
    const changed = await request(app).post(`${API}/auth/change-password`).set(auth(oldToken))
      .send({ currentPassword: PASSWORD, newPassword: 'PasswordBaru9', confirmPassword: 'PasswordBaru9' });
    expect(changed.status).toBeLessThan(300);
    const response = await request(app).get(`${API}/me`).set(auth(oldToken));
    expect(response.status).toBe(401);
    expect(response.body.error.code).toBe('TOKEN_REVOKED');
    expect((await login(identifier, 'PasswordBaru9')).status).toBe(200);
  });
});

describe('Password', () => {
  it('hash Argon2id dan dua user dengan password sama punya hash berbeda (salt)', async () => {
    const result = await db('SELECT password_hash FROM users WHERE id = ANY($1)', [[ids.studentA, ids.lecturerA]]);
    const [first, second] = result.rows.map((row) => row.password_hash);
    expect(first.startsWith('$argon2id$')).toBe(true);
    expect(second.startsWith('$argon2id$')).toBe(true);
    expect(first).not.toBe(second);
  });

  it('ganti password dengan password lama salah ditolak 400', async () => {
    const token = await tokenFor(`T${suffix}LA`);
    const response = await request(app).post(`${API}/auth/change-password`).set(auth(token))
      .send({ currentPassword: 'BukanPassword1', newPassword: 'PasswordBaru9', confirmPassword: 'PasswordBaru9' });
    expect(response.status).toBe(400);
    expect(response.body.error.code).toBe('VALIDATION_ERROR');
  });
});

describe('Confidentiality', () => {
  let tokenA;
  beforeAll(async () => { tokenA = await tokenFor(`T${suffix}SA`); });

  it.each([
    ['detail kelas mahasiswa lain', () => `/student/classes/${ids.classB}`],
    ['detail tugas MK lain', () => `/student/assignments/${ids.assignmentB}`],
    ['riwayat pengumpulan tugas MK lain', () => `/student/assignments/${ids.assignmentB}/submissions`],
  ])('mahasiswa A membuka %s → 404', async (_, url) => {
    expect((await request(app).get(`${API}${url()}`).set(auth(tokenA))).status).toBe(404);
  });

  it('mahasiswa A upload ke tugas MK lain → 404', async () => {
    const response = await request(app).post(`${API}/student/assignments/${ids.assignmentB}/submissions`)
      .set(auth(tokenA)).attach('file', pdfBuffer, { filename: 'a.pdf', contentType: 'application/pdf' });
    expect(response.status).toBe(404);
  });

  it('dosen A membuka MK, tugas, dan pengumpulan dosen B → 404', async () => {
    const tokenLA = await tokenFor(`T${suffix}LA`);
    for (const url of [
      `/lecturer/classes/${ids.classB}`,
      `/lecturer/assignments/${ids.assignmentB}/submissions`,
    ]) {
      expect((await request(app).get(`${API}${url}`).set(auth(tokenLA))).status).toBe(404);
    }
  });
});

describe('Integrity', () => {
  it('field gpa/role/userId/identifier di body upload diabaikan', async () => {
    const tokenA = await tokenFor(`T${suffix}SA`);
    const response = await request(app).post(`${API}/student/assignments/${ids.assignmentA}/submissions`)
      .set(auth(tokenA))
      .field('gpa', '4.00').field('role', 'lecturer').field('userId', ids.studentB).field('identifier', `T${suffix}SB`)
      .attach('file', pdfBuffer, { filename: 'laporan.pdf', contentType: 'application/pdf' });
    expect(response.status).toBeLessThan(300);
    const user = (await db(
      'SELECT u.role, s.gpa FROM users u JOIN students s ON s.user_id = u.id WHERE u.id = $1', [ids.studentA],
    )).rows[0];
    expect(user).toEqual({ role: 'student', gpa: '3.25' });
    const submission = (await db(
      'SELECT student_id FROM assignment_submissions WHERE assignment_id = $1 AND is_latest', [ids.assignmentA],
    )).rows;
    expect(submission).toEqual([{ student_id: ids.studentA }]);
  });

  it('dosen tidak bisa memalsukan pembuat/MK tugas lewat body', async () => {
    const tokenLA = await tokenFor(`T${suffix}LA`);
    const response = await request(app).post(`${API}/lecturer/classes/${ids.classA}/assignments`).set(auth(tokenLA))
      .send({ title: 'Tugas Body Palsu', description: '', deadline: futureDeadline(), created_by: ids.lecturerB, classId: ids.classB, class_id: ids.classB, course_id: ids.courseB });
    expect(response.status).toBe(201);
    const row = (await db('SELECT created_by, class_id FROM assignments WHERE id = $1', [response.body.data.id])).rows[0];
    expect(row).toEqual({ created_by: ids.lecturerA, class_id: ids.classA });
  });

  it('SQL injection pada login, parameter ID, dan judul tugas tidak berpengaruh', async () => {
    const injectedLogin = await login("' OR '1'='1' --", "' OR '1'='1' --");
    expect(injectedLogin.status).toBe(401);

    const tokenA = await tokenFor(`T${suffix}SA`);
    const injectedId = await request(app).get(`${API}/student/classes/${encodeURIComponent("1' OR '1'='1")}`).set(auth(tokenA));
    expect(injectedId.status).toBe(400);

    const usersBefore = (await db('SELECT count(*)::int AS n FROM users')).rows[0].n;
    const tokenLA = await tokenFor(`T${suffix}LA`);
    const title = "Judul'); DROP TABLE users; --";
    const created = await request(app).post(`${API}/lecturer/classes/${ids.classA}/assignments`).set(auth(tokenLA))
      .send({ title, description: '', deadline: futureDeadline() });
    expect(created.status).toBe(201);
    expect((await db('SELECT title FROM assignments WHERE id = $1', [created.body.data.id])).rows[0].title).toBe(title);
    expect((await db('SELECT count(*)::int AS n FROM users')).rows[0].n).toBe(usersBefore);
  });

  it('SHA-256 file yang diunduh dosen sama dengan file yang diupload mahasiswa', async () => {
    const tokenA = await tokenFor(`T${suffix}SA`);
    const uploaded = await request(app).post(`${API}/student/assignments/${ids.assignmentSha}/submissions`)
      .set(auth(tokenA)).attach('file', pdfBuffer, { filename: 'integritas.pdf', contentType: 'application/pdf' });
    expect(uploaded.status).toBeLessThan(300);
    const submission = (await db(
      'SELECT id, sha256 FROM assignment_submissions WHERE assignment_id = $1 AND student_id = $2 AND is_latest',
      [ids.assignmentSha, ids.studentA],
    )).rows[0];

    const tokenLA = await tokenFor(`T${suffix}LA`);
    const downloaded = await request(app).get(`${API}/lecturer/submissions/${submission.id}/file`).set(auth(tokenLA))
      .buffer(true).parse((res, done) => {
        const chunks = [];
        res.on('data', (chunk) => chunks.push(chunk));
        res.on('end', () => done(null, Buffer.concat(chunks)));
      });
    expect(downloaded.status).toBe(200);
    const uploadHash = crypto.createHash('sha256').update(pdfBuffer).digest('hex');
    expect(crypto.createHash('sha256').update(downloaded.body).digest('hex')).toBe(uploadHash);
    expect(submission.sha256).toBe(uploadHash);
  });
});

describe('Program studi', () => {
  it('login dan GET /me mengirim studyProgram mahasiswa', async () => {
    await db("UPDATE students SET study_program_id = (SELECT id FROM study_programs WHERE code = 'TK') WHERE user_id = $1", [ids.studentA]);
    const loggedIn = await login(`T${suffix}SA`);
    expect(loggedIn.body.data.user.studyProgram).toBe('Teknik Komputer');
    const me = await request(app).get(`${API}/me`).set(auth(loggedIn.body.data.token));
    expect(me.body.data.studyProgram).toBe('Teknik Komputer');
  });

  it('studyProgram dikirim null bila belum diisi, dan dosen tidak punya field itu', async () => {
    const student = await login(`T${suffix}SB`);
    expect(student.body.data.user.studyProgram).toBeNull();
    const lecturer = await login(`T${suffix}LA`);
    expect(lecturer.body.data.user).not.toHaveProperty('studyProgram');
  });

  it('studyProgram di body request diabaikan (prodi hanya diatur admin)', async () => {
    const tokenB = await tokenFor(`T${suffix}SB`);
    await request(app).post(`${API}/student/assignments/${ids.assignmentB}/submissions`)
      .set(auth(tokenB)).field('studyProgram', 'Teknik Komputer')
      .attach('file', pdfBuffer, { filename: 'prodi.pdf', contentType: 'application/pdf' });
    await request(app).post(`${API}/auth/change-password`).set(auth(tokenB))
      .send({ currentPassword: 'salah', newPassword: 'x', confirmPassword: 'x', studyProgram: 'Teknik Komputer' });
    const row = (await db('SELECT study_program_id FROM students WHERE user_id = $1', [ids.studentB])).rows[0];
    expect(row.study_program_id).toBeNull();
  });
});

describe('Nama file non-ASCII', () => {
  it('upload "Laporan—final.pdf" tersimpan utuh dan bisa diunduh dosen (bukan 500)', async () => {
    const name = 'Laporan—final.pdf';
    const tokenA = await tokenFor(`T${suffix}SA`);
    const uploaded = await request(app).post(`${API}/student/assignments/${ids.assignmentUtf8}/submissions`)
      .set(auth(tokenA)).attach('file', pdfBuffer, { filename: name, contentType: 'application/pdf' });
    expect(uploaded.status).toBeLessThan(300);
    expect(uploaded.body.data.file.filename).toBe(name);

    const submission = (await db(
      'SELECT id, original_filename FROM assignment_submissions WHERE assignment_id = $1 AND student_id = $2 AND is_latest',
      [ids.assignmentUtf8, ids.studentA],
    )).rows[0];
    expect(submission.original_filename).toBe(name);

    const tokenLA = await tokenFor(`T${suffix}LA`);
    const downloaded = await request(app).get(`${API}/lecturer/submissions/${submission.id}/file`).set(auth(tokenLA));
    expect(downloaded.status).toBe(200);
    expect(downloaded.headers['content-disposition']).toContain("filename*=UTF-8''Laporan%E2%80%94final.pdf");
  });
});

describe('Audit log', () => {
  it('event utama tercatat dan metadata tidak memuat password atau token', async () => {
    const userIds = [ids.studentA, ids.studentB, ids.lecturerA, ids.lecturerB];
    const rows = (await db(
      `SELECT action, metadata::text AS metadata FROM audit_logs
       WHERE user_id = ANY($1) OR (action = 'LOGIN_FAILED' AND metadata->>'identifier' LIKE $2)`,
      [userIds, `T${suffix}%`],
    )).rows;
    const actions = new Set(rows.map((row) => row.action));
    for (const action of [
      'LOGIN_SUCCESS', 'LOGIN_FAILED', 'LOGOUT', 'PASSWORD_CHANGED',
      'ASSIGNMENT_CREATED', 'SUBMISSION_UPLOADED', 'SUBMISSION_DOWNLOADED', 'ACCESS_DENIED',
    ]) {
      expect(actions).toContain(action);
    }
    const allMetadata = rows.map((row) => row.metadata || '').join('\n');
    for (const secret of [PASSWORD, 'PasswordBaru9', 'SalahSekali1', ...tokensSeen]) {
      expect(allMetadata).not.toContain(secret);
    }
    expect(allMetadata).not.toMatch(/\$argon2id\$/);
  });
});
