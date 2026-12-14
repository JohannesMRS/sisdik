/**
 * Skala nilai resmi Jurusan KI (Fase 3) dan rumus IPS/IPK. Murni, tanpa DB.
 * A ≥ 81 (4), B ≥ 71 (3), C ≥ 61 (2), D ≥ 41 (1), E < 41 (0).
 */
const SCALE = [
  { min: 81, letter: 'A', points: 4 },
  { min: 71, letter: 'B', points: 3 },
  { min: 61, letter: 'C', points: 2 },
  { min: 41, letter: 'D', points: 1 },
  { min: 0, letter: 'E', points: 0 },
];
const LETTERS = SCALE.map((step) => step.letter);

function letterFor(score) {
  const value = Number(score);
  if (!Number.isFinite(value) || value < 0 || value > 100) throw new RangeError('Nilai harus 0–100.');
  const step = SCALE.find((item) => value >= item.min);
  return { letter: step.letter, points: step.points };
}

function pointsFor(letter) {
  const step = SCALE.find((item) => item.letter === letter);
  if (!step) throw new RangeError('Huruf nilai tidak dikenal.');
  return step.points;
}

/** Σ(bobot × SKS) ÷ ΣSKS, dua desimal setengah ke atas; tanpa SKS → null. Dihitung dalam bilangan bulat. */
function gpa(rows) {
  const credits = rows.reduce((sum, row) => sum + Number(row.credits), 0);
  if (!credits) return null;
  const weighted = rows.reduce((sum, row) => sum + Number(row.points) * Number(row.credits), 0);
  return Math.floor((weighted * 200 + credits) / (2 * credits)) / 100;
}

module.exports = { SCALE, LETTERS, letterFor, pointsFor, gpa };
