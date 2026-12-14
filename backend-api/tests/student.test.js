const request = require('supertest');
jest.mock('fs/promises', () => ({
  mkdir: jest.fn(async () => undefined),
  writeFile: jest.fn(async () => undefined),
}));

jest.mock('../src/middlewares/authenticate', () => {
  const publicError = (status, code, message, details = []) => {
    const error = new Error(message);
    error.status = status;
    error.code = code;
    error.publicMessage = message;
    error.details = details;
    return error;
  };
  return {
    publicError,
    authenticate: (req, res, next) => { req.user = { id: '11111111-1111-4111-8111-111111111111', role: 'student', identifier: '2301001' }; next(); },
    requireRole: () => (req, res, next) => next(),
    requirePasswordChanged: (req, res, next) => next(),
  };
});

jest.mock('../src/config/db', () => {
  const query = jest.fn();
  const client = {
    query: jest.fn(),
    release: jest.fn(),
  };
  const pool = { connect: jest.fn(async () => client) };
  return { pool, query, testConnection: jest.fn(), __client: client };
});

const app = require('../src/app');
const { query, __client } = require('../src/config/db');

describe('Student API', () => {
  beforeEach(() => {
    jest.resetAllMocks();
    const db = require('../src/config/db');
    db.__client.query.mockResolvedValue({ rows: [] });
    db.pool.connect.mockResolvedValue(db.__client);
  });

  it('mengembalikan home assignments milik mahasiswa', async () => {
    query.mockResolvedValueOnce({ rows: [{
      id: '22222222-2222-4222-8222-222222222222', course_code: 'IF301', course_name: 'Mobile',
      title: 'Layout', description: 'Buat layout', deadline: new Date(Date.now() + 7 * 86400000).toISOString(), submitted_at: null,
    }] });

    const response = await request(app).get('/api/v1/student/home/assignments');

    expect(response.status).toBe(200);
    expect(response.body.data[0].status).toBe('Belum dikumpulkan');
  });

  it('mengembalikan 404 untuk kelas yang bukan miliknya', async () => {
    query.mockResolvedValueOnce({ rows: [] });

    const response = await request(app).get('/api/v1/student/classes/33333333-3333-4333-8333-333333333333');

    expect(response.status).toBe(404);
    expect(response.body.error.code).toBe('NOT_FOUND');
  });

  it('menolak ekstensi PDF dengan isi bukan PDF', async () => {
    query.mockResolvedValueOnce({ rows: [{ deadline: '2099-12-08T09:59:00.000Z' }] });

    const response = await request(app)
      .post('/api/v1/student/assignments/44444444-4444-4444-8444-444444444444/submissions')
      .attach('file', Buffer.from('bukan-pdf'), { filename: 'tugas.pdf', contentType: 'application/pdf' });

    expect(response.status).toBe(400);
    expect(response.body.error.code).toBe('FILE_TYPE_NOT_ALLOWED');
  });

  it('menolak pengumpulan setelah deadline', async () => {
    query.mockResolvedValueOnce({ rows: [{ deadline: '2020-12-08T09:59:00.000Z' }] });

    const response = await request(app)
      .post('/api/v1/student/assignments/44444444-4444-4444-8444-444444444444/submissions')
      .attach('file', Buffer.from('%PDF-1.4\n%%EOF'), { filename: 'tugas.pdf', contentType: 'application/pdf' });

    expect(response.status).toBe(400);
    expect(response.body.error.code).toBe('DEADLINE_PASSED');
  });

  it('riwayat menghindari pengiriman path file', async () => {
    query.mockResolvedValueOnce({ rows: [{ '1': 1 }] });
    query.mockResolvedValueOnce({ rows: [{
      id: '55555555-5555-4555-8555-555555555555', original_filename: 'tugas.pdf', mime_type: 'application/pdf',
      size_bytes: 20, submitted_at: '2026-11-26T08:00:00.000Z', is_latest: true,
    }] });

    const response = await request(app).get('/api/v1/student/assignments/44444444-4444-4444-8444-444444444444/submissions');

    expect(response.status).toBe(200);
    expect(JSON.stringify(response.body)).not.toContain('stored_filename');
    expect(response.body.data[0].originalFilename).toBe('tugas.pdf');
  });

  it('menolak file berekstensi tetapi tipe tidak diizinkan', async () => {
    const response = await request(app)
      .post('/api/v1/student/assignments/44444444-4444-4444-8444-444444444444/submissions')
      .attach('file', Buffer.from('MZ'), { filename: 'tugas.exe', contentType: 'application/octet-stream' });

    expect(response.status).toBe(400);
    expect(response.body.error.code).toBe('FILE_TYPE_NOT_ALLOWED');
  });

  it('menolak file lebih besar dari 10 MB', async () => {
    const response = await request(app)
      .post('/api/v1/student/assignments/44444444-4444-4444-8444-444444444444/submissions')
      .attach('file', Buffer.alloc(10 * 1024 * 1024 + 1, 0), { filename: 'besar.pdf', contentType: 'application/pdf' });

    expect(response.status).toBe(413);
    expect(response.body.error.code).toBe('FILE_TOO_LARGE');
  });

  it.each([
    ['tugas.pdf', 'application/pdf', Buffer.from('%PDF-1.4\n%%EOF')],
    ['tugas.docx', 'application/vnd.openxmlformats-officedocument.wordprocessingml.document', Buffer.from([0x50, 0x4b, 0x03, 0x04])],
    ['tugas.zip', 'application/zip', Buffer.from([0x50, 0x4b, 0x03, 0x04])],
  ])('menerima %s valid sebagai pengumpulan pertama tanpa mematikan versi lama', async (filename, contentType, buffer) => {
    query.mockResolvedValueOnce({ rows: [{ deadline: '2099-12-08T09:59:00.000Z' }] });
    query.mockResolvedValueOnce({ rowCount: 0, rows: [] });
    __client.query.mockResolvedValue({ rows: [{ submitted_at: '2026-12-14T08:00:00.000Z' }] });

    const response = await request(app)
      .post('/api/v1/student/assignments/44444444-4444-4444-8444-444444444444/submissions')
      .attach('file', buffer, { filename, contentType });

    expect(response.status).toBe(201);
    expect(response.body.data.file.filename).toBe(filename);
    const calls = __client.query.mock.calls.map((call) => call[0]);
    expect(calls.join(' ')).not.toContain('SET is_latest = false');
    expect(calls.join(' ')).toContain('INSERT INTO assignment_submissions');
  });

  it('tidak menyediakan URL statis untuk direktori uploads', async () => {
    const response = await request(app).get('/api/v1/student/uploads/');

    expect(response.status).toBe(404);
    expect(response.body.error.code).toBe('NOT_FOUND');
  });

  it('tidak memiliki endpoint tulis untuk mengubah NIM atau IPK', async () => {
    const putResponse = await request(app).put('/api/v1/me').send({ nim: '9999999999', gpa: 4.0 });
    const patchResponse = await request(app).patch('/api/v1/me').send({ nim: '9999999999', gpa: 4.0 });

    expect(putResponse.status).toBe(404);
    expect(patchResponse.status).toBe(404);
  });
});
