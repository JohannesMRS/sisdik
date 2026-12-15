/**
 * Parse + validasi CSV riwayat nilai (tanpa database). Format sederhana seperti import mahasiswa:
 * pemisah koma, tanpa tanda kutip; header wajib nim,kode_mk,tahun_akademik,periode + nilai_angka dan/atau nilai_huruf.
 */
const { letterFor, LETTERS } = require('./scale');

const MAX_ROWS = 2000;
const REQUIRED = ['nim', 'kode_mk', 'tahun_akademik', 'periode'];

function parseScore(raw) {
  if (raw === '') return { value: null };
  if (!/^\d{1,3}(\.\d)?$/.test(raw)) return { error: 'Nilai angka 0–100, paling banyak 1 desimal (pakai titik).' };
  const value = Number(raw);
  return value > 100 ? { error: 'Nilai angka 0–100.' } : { value };
}

function parseGradeCsv(text) {
  const lines = String(text).replace(/^﻿/, '').split(/\r?\n/);
  while (lines.length && lines[lines.length - 1].trim() === '') lines.pop();
  if (lines.length < 2) return { rows: [], errors: [{ line: 0, field: 'file', message: 'File kosong atau tanpa baris data.' }] };
  if (lines.length - 1 > MAX_ROWS) return { rows: [], errors: [{ line: 0, field: 'file', message: `Maksimal ${MAX_ROWS} baris data per file.` }] };

  const headers = lines[0].split(',').map((value) => value.trim().toLowerCase());
  const missing = REQUIRED.filter((name) => !headers.includes(name));
  if (!headers.includes('nilai_angka') && !headers.includes('nilai_huruf')) missing.push('nilai_angka/nilai_huruf');
  if (missing.length) return { rows: [], errors: [{ line: 1, field: 'header', message: `Kolom wajib tidak ada: ${missing.join(', ')}.` }] };

  const rows = [];
  const errors = [];
  const seen = new Set();
  lines.slice(1).forEach((raw, index) => {
    const line = index + 2;
    if (raw.trim() === '') return;
    const fail = (field, message) => errors.push({ line, field, message });
    if (raw.includes('"')) return fail('baris', 'Tanda kutip tidak didukung; pakai titik untuk desimal.');
    const values = raw.split(',').map((value) => value.trim());
    const cell = (name) => (headers.includes(name) ? values[headers.indexOf(name)] ?? '' : '');

    const nim = cell('nim');
    const courseCode = cell('kode_mk').toUpperCase();
    const year = /^(\d{4})\/(\d{4})$/.exec(cell('tahun_akademik'));
    const term = cell('periode').toLowerCase();
    const score = parseScore(cell('nilai_angka'));
    const letterRaw = cell('nilai_huruf').toUpperCase();
    const before = errors.length;

    if (!nim) fail('nim', 'NIM wajib diisi.');
    if (!courseCode) fail('kode_mk', 'Kode MK wajib diisi.');
    if (!year || Number(year[2]) !== Number(year[1]) + 1) fail('tahun_akademik', 'Tahun akademik ditulis seperti 2024/2025.');
    if (!['ganjil', 'genap'].includes(term)) fail('periode', 'Periode harus ganjil atau genap.');
    if (score.error) fail('nilai_angka', score.error);
    if (letterRaw && !LETTERS.includes(letterRaw)) fail('nilai_huruf', 'Nilai huruf A, B, C, D, atau E.');
    if (errors.length === before && score.value === null && !letterRaw) fail('nilai', 'Isi nilai angka atau nilai huruf.');

    let letter = letterRaw || null;
    if (errors.length === before && score.value !== null) {
      const computed = letterFor(score.value).letter;
      if (letterRaw && letterRaw !== computed) fail('nilai_huruf', `Huruf tidak sesuai angka (${score.value} = ${computed}).`);
      letter = computed;
    }
    const key = `${nim}|${courseCode}|${year?.[1]}|${term}`;
    if (errors.length === before && seen.has(key)) fail('baris', 'Nilai MK & periode yang sama untuk NIM ini muncul lebih dari sekali.');
    if (errors.length === before) {
      seen.add(key);
      rows.push({ line, nim, courseCode, startYear: Number(year[1]), term, score: score.value, letter });
    }
  });
  return { rows, errors };
}

module.exports = { parseGradeCsv, MAX_ROWS };
