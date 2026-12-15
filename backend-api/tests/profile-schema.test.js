/** Fase 4B: validasi & normalisasi field profil (tanpa DB). */
const { normalizePhone, selfProfileSchema, profileFields, titleFields } = require('../src/modules/profile/schema');
const { z } = require('zod');

const adminLecturer = z.object({ ...profileFields, ...titleFields });

describe('normalizePhone', () => {
  test.each([
    ['0812-3456-7890', '6281234567890'],
    ['+62 812 3456 789', '628123456789'],
    ['62812.3456.7890', '6281234567890'],
    ['', null],
    ['   ', null],
  ])('%p → %p', (input, expected) => {
    expect(normalizePhone(input)).toBe(expected);
  });
});

describe('selfProfileSchema', () => {
  test('email di-lowercase & di-trim, WA dinormalisasi', () => {
    const parsed = selfProfileSchema.parse({ email: '  Budi@Mail.COM ', phone: '0812-3456-7890' });
    expect(parsed).toEqual({ email: 'budi@mail.com', phone: '6281234567890' });
  });

  test('string kosong berarti dihapus (null)', () => {
    expect(selfProfileSchema.parse({ email: '', phone: '', bio: '  ' })).toEqual({ email: null, phone: null, bio: null });
  });

  test.each([
    [{ phone: '12345' }],
    [{ phone: '0812' }],
    [{ email: 'bukan-email' }],
    [{ bio: 'x'.repeat(301) }],
    [{ gender: 'L' }],
    [{}],
  ])('ditolak: %p', (body) => {
    expect(selfProfileSchema.safeParse(body).success).toBe(false);
  });

  test('bio 300 karakter diterima', () => {
    expect(selfProfileSchema.safeParse({ bio: 'x'.repeat(300) }).success).toBe(true);
  });
});

describe('field admin', () => {
  test('gender L/P/null, gelar dibatasi panjang & tanpa karakter kontrol', () => {
    expect(adminLecturer.parse({ gender: 'P', academicTitleSuffix: ' S.Kom., M.Kom. ' }))
      .toEqual({ gender: 'P', academicTitleSuffix: 'S.Kom., M.Kom.' });
    expect(adminLecturer.safeParse({ gender: 'X' }).success).toBe(false);
    expect(adminLecturer.safeParse({ academicTitlePrefix: 'x'.repeat(31) }).success).toBe(false);
    expect(adminLecturer.safeParse({ academicTitleSuffix: 'S.Kom.\u0007' }).success).toBe(false);
    expect(adminLecturer.parse({ gender: null })).toEqual({ gender: null });
  });
});
