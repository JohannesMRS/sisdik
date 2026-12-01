const request = require('supertest');

jest.mock('../src/config/db', () => ({ query: jest.fn(), pool: { connect: jest.fn() }, testConnection: jest.fn() }));

const app = require('../src/app');

describe('Keamanan HTTP dasar (D-20)', () => {
  it('CORS tertutup: tidak ada header Access-Control-Allow-Origin untuk origin lain', async () => {
    const preflight = await request(app).options('/api/v1/auth/login')
      .set('Origin', 'https://situs-lain.example').set('Access-Control-Request-Method', 'POST');
    expect(preflight.headers['access-control-allow-origin']).toBeUndefined();
    const normal = await request(app).post('/api/v1/auth/login').set('Origin', 'https://situs-lain.example').send({});
    expect(normal.headers['access-control-allow-origin']).toBeUndefined();
  });

  it('body JSON lebih dari 100 KB ditolak 413 PAYLOAD_TOO_LARGE', async () => {
    const response = await request(app).post('/api/v1/auth/login')
      .set('Content-Type', 'application/json')
      .send(JSON.stringify({ identifier: 'x', password: 'a'.repeat(110 * 1024) }));
    expect(response.status).toBe(413);
    expect(response.body.error.code).toBe('PAYLOAD_TOO_LARGE');
  });

  it('JSON rusak ditolak 400 tanpa detail teknis', async () => {
    const response = await request(app).post('/api/v1/auth/login')
      .set('Content-Type', 'application/json').send('{"identifier": ');
    expect(response.status).toBe(400);
    expect(response.body.error).toEqual({ code: 'VALIDATION_ERROR', message: 'Format data permintaan tidak valid.', details: [] });
  });

  it('header x-powered-by tidak dikirim (helmet)', async () => {
    const response = await request(app).get('/api/v1/rute-tidak-ada');
    expect(response.headers['x-powered-by']).toBeUndefined();
  });
});
