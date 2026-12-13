/**
 * Parse + validasi CSV mahasiswa (tanpa database).
 * Header wajib: nim,nama,angkatan,rombel (+ email opsional), urutan bebas, tidak peka huruf besar.
 * Format sederhana: pemisah koma, tanpa tanda kutip.
 */
const MAX_ROWS = 1000;
const REQUIRED = ['nim', 'nama', 'angkatan', 'rombel'];
const EMAIL = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

function parseStudentCsv(text) {
  const lines = String(text).replace(/^﻿/, '').split(/\r?\n/);
  while (lines.length && lines[lines.length - 1].trim() === '') lines.pop();
  if (lines.length < 2) return { rows: [], errors: [{ line: 0, field: 'file', message: 'File kosong atau tanpa baris data.' }] };
  if (lines.length - 1 > MAX_ROWS) {
    return { rows: [], errors: [{ line: 0, field: 'file', message: `Maksimal ${MAX_ROWS} baris data per file.` }] };
  }

  const headers = lines[0].split(',').map((value) => value.trim().toLowerCase());
  const missing = REQUIRED.filter((name) => !headers.includes(name));
  if (missing.length) {
    return { rows: [], errors: [{ line: 1, field: 'header', message: `Kolom wajib tidak ada: ${missing.join(', ')}.` }] };
  }

  const rows = [];
  const errors = [];
  const seen = new Set();
  lines.slice(1).forEach((raw, index) => {
    const line = index + 2;
    if (raw.trim() === '') return;
    const fail = (field, message) => errors.push({ line, field, message });
    if (raw.includes('"')) return fail('baris', 'Tanda kutip tidak didukung; hapus koma dan kutip dari isi data.');
    const values = raw.split(',').map((value) => value.trim());
    const cell = (name) => values[headers.indexOf(name)] ?? '';

    const nim = cell('nim');
    const fullName = cell('nama');
    const cohortYear = Number(cell('angkatan'));
    const section = cell('rombel').toUpperCase();
    const email = headers.includes('email') && cell('email') ? cell('email') : null;
    const before = errors.length;
    if (!nim || nim.length > 30) fail('nim', 'NIM wajib diisi (maksimal 30 karakter).');
    else if (seen.has(nim)) fail('nim', 'NIM muncul lebih dari sekali di file.');
    if (!fullName || fullName.length > 150) fail('nama', 'Nama wajib diisi (maksimal 150 karakter).');
    if (!Number.isInteger(cohortYear) || cohortYear < 2000 || cohortYear > 2100) fail('angkatan', 'Angkatan harus tahun 2000–2100.');
    if (!/^[A-Z]{1,3}$/.test(section)) fail('rombel', 'Rombel 1–3 huruf, mis. A.');
    if (email && !EMAIL.test(email)) fail('email', 'Format email tidak valid.');
    if (nim) seen.add(nim);
    if (errors.length === before) rows.push({ line, nim, fullName, cohortYear, section, email });
  });
  return { rows, errors };
}

module.exports = { parseStudentCsv, MAX_ROWS };
