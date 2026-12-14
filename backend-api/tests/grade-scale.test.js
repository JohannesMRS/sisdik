/**
 * Fase 3: skala huruf/bobot dan rumus IPS/IPK (murni, tanpa DB).
 */
const { letterFor, pointsFor, gpa } = require('../src/modules/grades/scale');

describe('Skala nilai', () => {
  it.each([
    [100, 'A', 4], [81, 'A', 4], [80.9, 'B', 3], [71, 'B', 3], [70.9, 'C', 2],
    [61, 'C', 2], [60.9, 'D', 1], [41, 'D', 1], [40.9, 'E', 0], [0, 'E', 0],
  ])('%s → %s/%s', (score, letter, points) => {
    expect(letterFor(score)).toEqual({ letter, points });
  });

  it('angka di luar 0–100 ditolak', () => {
    expect(() => letterFor(-1)).toThrow();
    expect(() => letterFor(100.1)).toThrow();
  });

  it('bobot dari huruf', () => {
    expect(['A', 'B', 'C', 'D', 'E'].map(pointsFor)).toEqual([4, 3, 2, 1, 0]);
    expect(() => pointsFor('F')).toThrow();
  });
});

describe('IPS/IPK', () => {
  it('Σ(bobot × SKS) ÷ ΣSKS, dua desimal', () => {
    expect(gpa([{ credits: 3, points: 4 }, { credits: 2, points: 3 }])).toBe(3.6);
    expect(gpa([{ credits: 3, points: 4 }, { credits: 3, points: 0 }])).toBe(2);
  });

  it('pembulatan setengah ke atas', () => {
    // 23 ÷ 8 = 2,875 → 2,88; 27 ÷ 8 = 3,375 → 3,38; 49 ÷ 16 = 3,0625 → 3,06
    expect(gpa([{ credits: 1, points: 4 }, { credits: 5, points: 3 }, { credits: 2, points: 2 }])).toBe(2.88);
    expect(gpa([{ credits: 5, points: 3 }, { credits: 3, points: 4 }])).toBe(3.38);
    expect(gpa([{ credits: 8, points: 3 }, { credits: 1, points: 4 }, { credits: 7, points: 3 }])).toBe(3.06);
  });

  it('tanpa SKS → null', () => {
    expect(gpa([])).toBeNull();
  });
});
