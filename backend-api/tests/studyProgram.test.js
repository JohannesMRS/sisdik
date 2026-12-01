const { STUDY_PROGRAMS, isValidStudyProgram } = require('../src/utils/studyProgram');

describe('Program studi', () => {
  it('memuat tepat empat prodi sah', () => {
    expect(STUDY_PROGRAMS).toEqual([
      'Manajemen Informatika',
      'Teknik Komputer',
      'Teknologi Rekayasa Perangkat Lunak',
      'Teknologi Rekayasa Multimedia Grafis',
    ]);
    expect(Object.isFrozen(STUDY_PROGRAMS)).toBe(true);
  });

  it.each(STUDY_PROGRAMS)('"%s" sah', (program) => {
    expect(isValidStudyProgram(program)).toBe(true);
  });

  it.each(['Manajemen Informatik', '', null, undefined, ' Teknik Komputer', 'teknik komputer', 42])(
    '%p tidak sah (tidak di-trim/diubah diam-diam)',
    (value) => {
      expect(isValidStudyProgram(value)).toBe(false);
    },
  );
});
