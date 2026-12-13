/**
 * Semester mahasiswa dihitung dari angkatan dan periode akademik aktif, tidak diinput admin.
 * semester = (tahun awal periode − angkatan) × 2 + (ganjil ? 1 : 2) + penyesuaian (mis. −1 per semester cuti).
 */

function computeSemester(period, { cohortYear, semesterAdjustment = 0 }) {
  if (!period || cohortYear === null || cohortYear === undefined) return null;
  return (period.startYear - cohortYear) * 2 + (period.term === 'ganjil' ? 1 : 2) + (semesterAdjustment ?? 0);
}

function semesterStatus(semester, maxSemester) {
  if (semester === null || semester === undefined) return null;
  if (semester < 1) return 'belum_mulai';
  if (semester > maxSemester) return 'lewat_masa_studi';
  return 'normal';
}

function periodLabel({ startYear, term }) {
  return `${startYear}/${startYear + 1} ${term === 'ganjil' ? 'Ganjil' : 'Genap'}`;
}

/** "TRPL 3A"; bila semester belum diketahui (tanpa periode aktif) memakai angkatan: "TRPL 2025-A". */
function classGroupName(programCode, semester, section, cohortYear) {
  return semester === null || semester === undefined
    ? `${programCode} ${cohortYear}-${section}`
    : `${programCode} ${semester}${section}`;
}

/** Periode aktif atau null. `run` = query(text, params) dari config/db atau client transaksi. */
async function getActivePeriod(run) {
  const result = await run(
    'SELECT id, start_year, term, starts_on, ends_on FROM academic_periods WHERE is_active LIMIT 1',
  );
  const row = result.rows[0];
  return row ? { id: row.id, startYear: row.start_year, term: row.term, startsOn: row.starts_on, endsOn: row.ends_on } : null;
}

module.exports = { computeSemester, semesterStatus, periodLabel, classGroupName, getActivePeriod };
