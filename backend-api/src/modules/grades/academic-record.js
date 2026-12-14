/**
 * Rekam akademik (Fase 3): satu-satunya tempat transkrip, IPS, dan IPK dihitung.
 * Hanya nilai dengan batch `approved`. MK diulang: IPK memakai periode terbaru, yang lama `repeated`.
 */
const { query } = require('../../config/db');
const { gpa } = require('./scale');
const { periodLabel } = require('../../utils/semester');

// Urutan periode: tahun mulai, lalu ganjil sebelum genap.
const periodOrder = (row) => row.start_year * 2 + (row.term === 'genap' ? 1 : 0);

async function approvedGrades(studentIds) {
  const result = await query(
    `SELECT g.student_id, g.course_id, g.score, g.letter, g.points, g.source,
            c.code, c.name, c.credits,
            ap.id AS period_id, ap.start_year, ap.term
     FROM course_grades g
     JOIN grade_batches b ON b.id = g.batch_id AND b.status = 'approved'
     JOIN courses c ON c.id = g.course_id
     JOIN academic_periods ap ON ap.id = g.academic_period_id
     WHERE g.student_id = ANY($1::uuid[])
     ORDER BY ap.start_year, ap.term = 'genap', c.code`,
    [studentIds],
  );
  return result.rows;
}

/** Tandai nilai lama dari MK yang diulang; baris yang tidak diulang dipakai untuk IPK. */
function markRepeated(rows) {
  const latest = new Map();
  for (const row of rows) {
    const key = `${row.student_id}:${row.course_id}`;
    const current = latest.get(key);
    if (!current || periodOrder(row) > periodOrder(current)) latest.set(key, row);
  }
  return rows.map((row) => ({ ...row, repeated: latest.get(`${row.student_id}:${row.course_id}`) !== row }));
}

function totals(rows) {
  const counted = rows.filter((row) => !row.repeated);
  return { gpa: gpa(counted), totalCredits: counted.reduce((sum, row) => sum + Number(row.credits), 0) };
}

async function academicRecord(studentId) {
  const rows = markRepeated(await approvedGrades([studentId]));
  const semesters = [];
  for (const row of rows) {
    let semester = semesters[semesters.length - 1];
    if (!semester || semester.period.id !== row.period_id) {
      semester = {
        period: { id: row.period_id, label: periodLabel({ startYear: row.start_year, term: row.term }), startYear: row.start_year, term: row.term },
        rows: [],
      };
      semesters.push(semester);
    }
    semester.rows.push(row);
  }
  return {
    ...totals(rows),
    semesters: semesters.map(({ period, rows: items }) => ({
      period,
      ips: gpa(items),
      credits: items.reduce((sum, row) => sum + Number(row.credits), 0),
      courses: items.map((row) => ({
        courseId: row.course_id,
        code: row.code,
        name: row.name,
        credits: Number(row.credits),
        score: row.score === null ? null : Number(row.score),
        letter: row.letter.trim(),
        points: Number(row.points),
        source: row.source,
        repeated: row.repeated,
      })),
    })),
  };
}

/** IPK & total SKS untuk banyak mahasiswa sekaligus: Map<studentId, {gpa, totalCredits}>. */
async function summaries(studentIds) {
  const result = new Map(studentIds.map((studentId) => [studentId, { gpa: null, totalCredits: 0 }]));
  if (!studentIds.length) return result;
  const rows = markRepeated(await approvedGrades(studentIds));
  for (const studentId of studentIds) result.set(studentId, totals(rows.filter((row) => row.student_id === studentId)));
  return result;
}

const summaryOf = async (studentId) => (await summaries([studentId])).get(studentId);

module.exports = { academicRecord, summaries, summaryOf };
