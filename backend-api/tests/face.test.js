process.env.JWT_SECRET = process.env.JWT_SECRET || 'rahasia-uji-face-minimal-32-karakter!!';
const request = require('supertest');
const app = require('../src/app');

jest.mock('../src/config/db', () => {
  const query = jest.fn();
  const pool = { connect: jest.fn() };
  return { pool, query, testConnection: jest.fn() };
});

const { query } = require('../src/config/db');

const jpeg = Buffer.from([0xff, 0xd8, 0xff, 0xe0, 0x00, 0x10]);
const faceUser = {
  id: '11111111-1111-4111-8111-111111111111',
  identifier: '2301001',
  role: 'student',
  must_change_password: false,
  is_active: true,
  full_name: 'Mahasiswa Uji',
  gpa: '3.50',
  lecturer_name: null,
  embedding: Buffer.from('00', 'hex'),
  model_version: 'opencv-yunet-sface-v3',
};

async function newChallenge() {
  const response = await request(app).post('/api/v1/auth/face/challenge');
  expect(response.status).toBe(201);
  return response.body.data;
}

function verifyRequest(challengeId) {
  return request(app)
    .post('/api/v1/auth/face/verify')
    .field('identifier', faceUser.identifier)
    .field('challengeId', challengeId)
    .attach('selfie', jpeg, { filename: 'a.jpg', contentType: 'image/jpeg' })
    .attach('selfieTurn', jpeg, { filename: 'b.jpg', contentType: 'image/jpeg' });
}

function mockFaceService(result) {
  global.fetch = jest.fn().mockResolvedValue({ ok: true, status: 200, json: async () => result });
}

describe('Face liveness challenge', () => {
  const originalFetch = global.fetch;

  beforeEach(() => {
    jest.clearAllMocks();
    // Default: audit dan query lain berhasil tanpa data.
    query.mockResolvedValue({ rows: [], rowCount: 0 });
  });

  afterAll(() => {
    global.fetch = originalFetch;
  });

  it('status face service online bila /health merespons ok', async () => {
    global.fetch = jest.fn().mockResolvedValue({ ok: true, status: 200 });
    const response = await request(app).get('/api/v1/auth/face/status');
    expect(response.status).toBe(200);
    expect(response.body.data).toEqual({ available: true });
    expect(global.fetch.mock.calls[0][0]).toMatch(/\/health$/);
  });

  it('status face service offline bila tidak terjangkau atau error', async () => {
    global.fetch = jest.fn().mockRejectedValue(new Error('ECONNREFUSED'));
    const down = await request(app).get('/api/v1/auth/face/status');
    expect(down.status).toBe(200);
    expect(down.body.data).toEqual({ available: false });

    global.fetch = jest.fn().mockResolvedValue({ ok: false, status: 503 });
    const noModel = await request(app).get('/api/v1/auth/face/status');
    expect(noModel.body.data).toEqual({ available: false });
  });

  it('challenge memberi arah kiri/kanan acak dan masa berlaku', async () => {
    const challenge = await newChallenge();
    expect(challenge.challengeId).toMatch(/^[0-9a-f-]{36}$/);
    expect(['left', 'right']).toContain(challenge.direction);
    expect(challenge.expiresInSeconds).toBe(60);
  });

  it('verify menolak tanpa foto menoleh', async () => {
    const { challengeId } = await newChallenge();
    const response = await request(app)
      .post('/api/v1/auth/face/verify')
      .field('identifier', faceUser.identifier)
      .field('challengeId', challengeId)
      .attach('selfie', jpeg, { filename: 'a.jpg', contentType: 'image/jpeg' });
    expect(response.status).toBe(400);
    expect(response.body.error.code).toBe('VALIDATION_ERROR');
  });

  it('verify menolak challenge yang tidak dikenal', async () => {
    const response = await verifyRequest('22222222-2222-4222-8222-222222222222');
    expect(response.status).toBe(401);
    expect(response.body.error.code).toBe('FACE_CHALLENGE_INVALID');
  });

  it('challenge hanya bisa dipakai sekali dan arah diteruskan ke face service', async () => {
    const { challengeId, direction } = await newChallenge();
    query.mockResolvedValueOnce({ rows: [faceUser] });
    mockFaceService({ verified: true, liveness: false });

    const first = await verifyRequest(challengeId);
    expect(first.status).toBe(401);
    expect(first.body.error.code).toBe('FACE_LIVENESS_FAILED');
    const form = global.fetch.mock.calls[0][1].body;
    expect(form.get('direction')).toBe(direction);
    expect(form.get('file')).toBeTruthy();
    expect(form.get('turn_file')).toBeTruthy();

    const second = await verifyRequest(challengeId);
    expect(second.status).toBe(401);
    expect(second.body.error.code).toBe('FACE_CHALLENGE_INVALID');
  });

  it('wajah tidak cocok tetap FACE_INVALID meski liveness lolos', async () => {
    const { challengeId } = await newChallenge();
    query.mockResolvedValueOnce({ rows: [faceUser] });
    mockFaceService({ verified: false, liveness: true });
    const response = await verifyRequest(challengeId);
    expect(response.status).toBe(401);
    expect(response.body.error.code).toBe('FACE_INVALID');
  });

  it('wajah cocok dan liveness lolos membuat sesi', async () => {
    const { challengeId } = await newChallenge();
    query.mockResolvedValueOnce({ rows: [faceUser] });
    mockFaceService({ verified: true, liveness: true });
    const response = await verifyRequest(challengeId);
    expect(response.status).toBe(200);
    expect(response.body.data.token).toBeTruthy();
  });
});
