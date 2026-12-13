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

// Perilaku SQL dosen (kelas, tugas, lampiran, perwalian) diuji ke database di tests/db/lecturer.db.test.js.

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

  it('ID kelas atau tugas bukan UUID → 400 tanpa menyentuh database', async () => {
    expect((await request(app).get('/api/v1/lecturer/classes/bukan-uuid')).status).toBe(400);
    expect((await request(app).put('/api/v1/lecturer/assignments/bukan-uuid/attachment')).status).toBe(400);
    expect(query).not.toHaveBeenCalled();
  });
});
