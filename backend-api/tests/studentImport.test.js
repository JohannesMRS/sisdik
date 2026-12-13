const { parseStudentCsv } = require('../src/modules/admin/studentImport');

describe('parseStudentCsv', () => {
  it('menerima BOM, CRLF, header beda huruf/urutan, dan baris kosong di akhir', () => {
    const text = '﻿Nama,NIM,rombel,angkatan,email\r\nAni Lestari,2305001,a,2025,ani@mail.com\r\nBudi,2305002,B,2025,\r\n\r\n';
    const result = parseStudentCsv(text);
    expect(result.errors).toEqual([]);
    expect(result.rows).toEqual([
      { line: 2, nim: '2305001', fullName: 'Ani Lestari', cohortYear: 2025, section: 'A', email: 'ani@mail.com' },
      { line: 3, nim: '2305002', fullName: 'Budi', cohortYear: 2025, section: 'B', email: null },
    ]);
  });

  it('header tanpa angkatan → error baris 1', () => {
    const result = parseStudentCsv('nim,nama,rombel\n1,Ani,A\n');
    expect(result.errors).toEqual([expect.objectContaining({ line: 1, field: 'header' })]);
  });

  it('NIM dobel di file → error di baris kedua', () => {
    const result = parseStudentCsv('nim,nama,angkatan,rombel\n1,Ani,2025,A\n1,Budi,2025,A\n');
    expect(result.errors).toEqual([expect.objectContaining({ line: 3, field: 'nim' })]);
  });

  it('tanda kutip ditolak; angkatan, rombel, dan email divalidasi', () => {
    const result = parseStudentCsv('nim,nama,angkatan,rombel,email\n1,"Ani, S",2025,A,\n2,Budi,1990,A,\n3,Caca,2025,A1,\n4,Dodi,2025,A,bukan-email\n');
    expect(result.errors.map((error) => [error.line, error.field])).toEqual([[2, 'baris'], [3, 'angkatan'], [4, 'rombel'], [5, 'email']]);
  });

  it('lebih dari 1000 baris → error file', () => {
    const lines = ['nim,nama,angkatan,rombel'];
    for (let index = 0; index < 1001; index += 1) lines.push(`${index},Mhs ${index},2025,A`);
    const result = parseStudentCsv(lines.join('\n'));
    expect(result.errors).toEqual([expect.objectContaining({ line: 0, field: 'file' })]);
  });

  it('file kosong → error file', () => {
    expect(parseStudentCsv('').errors).toEqual([expect.objectContaining({ line: 0, field: 'file' })]);
  });
});
