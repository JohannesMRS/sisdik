/** Program studi yang sah (sesuai CHECK pada migrasi 6). Diatur admin, tidak lewat API. */
const STUDY_PROGRAMS = Object.freeze([
  'Manajemen Informatika',
  'Teknik Komputer',
  'Teknologi Rekayasa Perangkat Lunak',
  'Teknologi Rekayasa Multimedia Grafis',
]);

/** Cocok persis (tanpa trim/ubah huruf) agar salah ketik tidak lolos diam-diam. */
function isValidStudyProgram(value) {
  return typeof value === 'string' && STUDY_PROGRAMS.includes(value);
}

function studyProgramError(value) {
  return `Program studi tidak sah: "${value}". Pilih salah satu: ${STUDY_PROGRAMS.join(', ')}.`;
}

module.exports = { STUDY_PROGRAMS, isValidStudyProgram, studyProgramError };
