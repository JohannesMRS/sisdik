const request = require('supertest');

jest.mock('fs/promises', () => ({
  readFile: jest.fn(async () => Buffer.from('%PDF-1.4\n%%EOF')),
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
    authenticate: (req, res, next) => {
      req.user = { id: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', role: req.headers['x-test-role'] || 'lecturer', identifier: '19800101' };
      next();
    },
    requireRole: (role) => (req, res, next) => req.user.role === role ? next() : next(publicError(403, 'FORBIDDEN', 'Anda tidak memiliki hak akses untuk tindakan ini.')),
    requirePasswordChanged: (req, res, next) => next(),
  };
});

jest.mock('../src/config/db', () => ({
  query: jest.fn(),
  testConnection: jest.fn(),
}));

jest.mock('../src/utils/audit', () => ({
  writeAudit: jest.fn(async () => undefined),
}));

const app = require('../src/app');
const { query } = require('../src/config/db');

describe('Lecturer API', () => {
  beforeEach(() => {
    jest.resetAllMocks();
    require('fs/promises').readFile.mockResolvedValue(Buffer.from('%PDF-1.4\n%%EOF'));
  });

  it('mahasiswa ditolak saat memanggil endpoint dosen', async () => {
    const response = await request(app)
      .get('/api/v1/lecturer/home/assignments')
      .set('x-test-role', 'student');

    expect(response.status).toBe(403);
    expect(response.body.error.code).toBe('FORBIDDEN');
  });

  it('dosen ditolak saat memanggil endpoint mahasiswa', async () => {
    const response = await request(app)
      .get('/api/v1/student/home/assignments')
      .set('x-test-role', 'lecturer');

    expect(response.status).toBe(403);
    expect(response.body.error.code).toBe('FORBIDDEN');
  });

  it('mengembalikan home tugas dosen beserta jumlah pengumpulan', async () => {
    query.mockResolvedValueOnce({ rows: [{
      id: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', course_code: 'IF301', course_name: 'Mobile',
      title: 'Layout', deadline: '2026-12-08T09:59:00.000Z', submission_count: '2',
    }] });

    const response = await request(app).get('/api/v1/lecturer/home/assignments');

    expect(response.status).toBe(200);
    expect(response.body.data[0].submissionCount).toBe(2);
  });

  it('mengembalikan 404 untuk course dosen lain', async () => {
    query.mockResolvedValueOnce({ rows: [] });

    const response = await request(app)
      .get('/api/v1/lecturer/courses/cccccccc-cccc-4ccc-8ccc-cccccccccccc/assignments');

    expect(response.status).toBe(404);
    expect(response.body.error.code).toBe('NOT_FOUND');
  });

  it('menolak pembuatan tugas dengan deadline lewat', async () => {
    query.mockResolvedValueOnce({ rows: [{ id: 'cccccccc-cccc-4ccc-8ccc-cccccccccccc' }] });

    const response = await request(app)
      .post('/api/v1/lecturer/courses/cccccccc-cccc-4ccc-8ccc-cccccccccccc/assignments')
      .send({ title: 'Tugas Lama', description: '', deadline: '2020-01-01T08:00:00.000Z' });

    expect(response.status).toBe(400);
    expect(response.body.error.code).toBe('INVALID_DEADLINE');
  });

  it('menolak hapus tugas yang sudah punya pengumpulan', async () => {
    query.mockResolvedValueOnce({ rows: [{ id: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', course_id: 'cccccccc-cccc-4ccc-8ccc-cccccccccccc' }] });
    query.mockResolvedValueOnce({ rows: [{ 1: 1 }] });

    const response = await request(app)
      .delete('/api/v1/lecturer/assignments/bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb');

    expect(response.status).toBe(409);
    expect(response.body.error.code).toBe('ASSIGNMENT_HAS_SUBMISSIONS');
  });

  it('mengunduh file hanya dari pengumpulan milik MK dosen', async () => {
    const storedFilename = 'dddddddd-dddd-4ddd-8ddd-dddddddddddd.pdf';
    query.mockResolvedValueOnce({ rows: [{
      id: 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee',
      original_filename: 'jawaban.pdf',
      mime_type: 'application/pdf',
      stored_filename: storedFilename,
      sha256: require('crypto').createHash('sha256').update(Buffer.from('%PDF-1.4\n%%EOF')).digest('hex'),
    }] });

    const response = await request(app)
      .get('/api/v1/lecturer/submissions/eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee/file');

    expect(response.status).toBe(200);
    expect(response.headers['content-disposition']).toContain('jawaban.pdf');
  });

  it('mengembalikan 404 untuk submission dosen lain', async () => {
    query.mockResolvedValueOnce({ rows: [] });

    const response = await request(app)
      .get('/api/v1/lecturer/submissions/eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee/file');

    expect(response.status).toBe(404);
    expect(response.body.error.code).toBe('NOT_FOUND');
  });

  it('tugas dosen baru tersedia pada Home mahasiswa yang mengambil MK terkait', async () => {
    query.mockResolvedValueOnce({ rows: [{ id: 'cccccccc-cccc-4ccc-8ccc-cccccccccccc' }] });
    query.mockResolvedValueOnce({ rows: [{ id: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', title: 'Tugas Baru', deadline: '2099-12-08T09:59:00.000Z' }] });

    const createResponse = await request(app)
      .post('/api/v1/lecturer/courses/cccccccc-cccc-4ccc-8ccc-cccccccccccc/assignments')
      .send({ title: 'Tugas Baru', description: 'Deskripsi tugas', deadline: '2099-12-08T09:59:00.000Z' });

    expect(createResponse.status).toBe(201);

    query.mockResolvedValueOnce({ rows: [{ id: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', course_code: 'IF301', title: 'Tugas Baru', submitted_at: null }] });
    const studentResponse = await request(app)
      .get('/api/v1/student/home/assignments')
      .set('x-test-role', 'student');

    expect(studentResponse.status).toBe(200);
    expect(studentResponse.body.data[0].courseCode).toBe('IF301');
  });
});
