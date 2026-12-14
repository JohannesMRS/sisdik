jest.mock('../src/config/db', () => {
  const query = jest.fn();
  const client = { query: jest.fn(), release: jest.fn() };
  const pool = { connect: jest.fn(async () => client) };
  return { pool, query, testConnection: jest.fn(), __client: client };
});

jest.mock('../src/utils/password', () => ({
  hashPassword: jest.fn(async () => 'hash-baru'),
  verifyPassword: jest.fn(async () => true),
  validatePasswordPolicy: jest.fn(() => []),
}));

const service = require('../src/modules/auth/service');
const db = require('../src/config/db');

const userId = '11111111-1111-4111-8111-111111111111';

describe('Pencabutan kredensial wajah', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    db.query.mockResolvedValue({ rows: [], rowCount: 0 });
    db.__client.query.mockResolvedValue({ rows: [] });
  });

  it('ganti password mencabut data wajah dalam transaksi yang sama', async () => {
    db.query.mockResolvedValueOnce({ rows: [{ password_hash: 'hash-lama' }] });

    await service.changePassword({
      userId,
      identifier: '2301001',
      currentPassword: 'Lama12345',
      newPassword: 'Baru12345',
      confirmPassword: 'Baru12345',
      ipAddress: '127.0.0.1',
    });

    const statements = db.__client.query.mock.calls.map(([sql]) => sql);
    const revokeFace = statements.findIndex((sql) => sql.startsWith('UPDATE face_credentials SET revoked_at'));
    expect(revokeFace).toBeGreaterThan(statements.indexOf('BEGIN'));
    expect(revokeFace).toBeLessThan(statements.indexOf('COMMIT'));
    expect(db.__client.query.mock.calls[revokeFace][1]).toEqual([userId]);
  });

  it('nonaktifkan wajah mencabut kredensial aktif milik user', async () => {
    await service.disableFace(userId, '127.0.0.1');
    const [sql, params] = db.query.mock.calls[0];
    expect(sql).toMatch(/UPDATE face_credentials SET revoked_at = now\(\)/);
    expect(sql).toMatch(/revoked_at IS NULL/);
    expect(params).toEqual([userId]);
  });

  it('profil melaporkan faceEnrolled sesuai kredensial wajah aktif', async () => {
    const userRow = { id: userId, identifier: '2301001', role: 'student', must_change_password: false, full_name: 'Mahasiswa Uji' };
    // Urutan query: profil, nilai disahkan (IPK), status wajah.
    db.query
      .mockResolvedValueOnce({ rows: [userRow] })
      .mockResolvedValueOnce({ rows: [] })
      .mockResolvedValueOnce({ rows: [{ '?column?': 1 }], rowCount: 1 });
    const enrolled = await service.getProfile(userId);
    expect(enrolled.faceEnrolled).toBe(true);
    expect(db.query.mock.calls[2][0]).toMatch(/face_credentials WHERE user_id = \$1 AND revoked_at IS NULL/);

    db.query
      .mockResolvedValueOnce({ rows: [userRow] })
      .mockResolvedValueOnce({ rows: [] })
      .mockResolvedValueOnce({ rows: [], rowCount: 0 });
    const notEnrolled = await service.getProfile(userId);
    expect(notEnrolled.faceEnrolled).toBe(false);
  });

  it('login wajah hanya memakai kredensial yang belum dicabut dan ditolak bila tidak ada', async () => {
    const { challengeId } = service.createFaceChallenge();
    global.fetch = jest.fn();

    await expect(service.verifyFace({
      identifier: '2301001',
      challengeId,
      selfie: Buffer.from('a'),
      selfieTurn: Buffer.from('b'),
      ipAddress: '127.0.0.1',
    })).rejects.toMatchObject({ status: 401, code: 'FACE_INVALID' });

    expect(db.query.mock.calls[0][0]).toMatch(/fc\.revoked_at IS NULL/);
    // Kredensial dicabut: face service tidak pernah dipanggil.
    expect(global.fetch).not.toHaveBeenCalled();
  });
});
