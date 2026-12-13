const { computeSemester, semesterStatus, periodLabel, classGroupName } = require('../src/utils/semester');

describe('computeSemester', () => {
  it('angkatan 2025 pada 2026 ganjil → 3, genap → 4', () => {
    expect(computeSemester({ startYear: 2026, term: 'ganjil' }, { cohortYear: 2025 })).toBe(3);
    expect(computeSemester({ startYear: 2026, term: 'genap' }, { cohortYear: 2025 })).toBe(4);
  });

  it('angkatan 2026 pada 2026 ganjil → 1', () => {
    expect(computeSemester({ startYear: 2026, term: 'ganjil' }, { cohortYear: 2026 })).toBe(1);
  });

  it('penyesuaian cuti −1 → 2', () => {
    expect(computeSemester({ startYear: 2026, term: 'ganjil' }, { cohortYear: 2025, semesterAdjustment: -1 })).toBe(2);
  });

  it('tanpa periode atau angkatan → null', () => {
    expect(computeSemester(null, { cohortYear: 2025 })).toBeNull();
    expect(computeSemester({ startYear: 2026, term: 'ganjil' }, { cohortYear: null })).toBeNull();
  });
});

describe('semesterStatus', () => {
  it('membedakan normal, belum mulai, dan lewat masa studi', () => {
    expect(semesterStatus(9, 8)).toBe('lewat_masa_studi');
    expect(semesterStatus(0, 6)).toBe('belum_mulai');
    expect(semesterStatus(3, 6)).toBe('normal');
    expect(semesterStatus(null, 6)).toBeNull();
  });
});

describe('label', () => {
  it('periodLabel', () => {
    expect(periodLabel({ startYear: 2026, term: 'genap' })).toBe('2026/2027 Genap');
    expect(periodLabel({ startYear: 2026, term: 'ganjil' })).toBe('2026/2027 Ganjil');
  });

  it('classGroupName memakai semester, atau angkatan bila semester tidak diketahui', () => {
    expect(classGroupName('TRPL', 3, 'A')).toBe('TRPL 3A');
    expect(classGroupName('TRPL', null, 'A', 2025)).toBe('TRPL 2025-A');
  });
});
