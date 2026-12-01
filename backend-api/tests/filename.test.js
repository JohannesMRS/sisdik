const { decodeUploadFilename, contentDisposition } = require('../src/utils/filename');

describe('Nama file upload/unduh', () => {
  it('memulihkan nama UTF-8 yang dibaca multer sebagai latin1', () => {
    for (const name of ['Laporan—final.pdf', '报告.pdf', 'tugás.pdf']) {
      const asMulterReadsIt = Buffer.from(name, 'utf8').toString('latin1');
      expect(decodeUploadFilename(asMulterReadsIt)).toBe(name);
    }
  });

  it('nama ASCII dan latin1 asli tidak diubah', () => {
    expect(decodeUploadFilename('laporan.pdf')).toBe('laporan.pdf');
    expect(decodeUploadFilename('café.pdf')).toBe('café.pdf');
  });

  it('header Content-Disposition hanya berisi ASCII dan memuat nama asli di filename*', () => {
    const header = contentDisposition('Laporan—final "v2".pdf');
    expect(header).toMatch(/^[\x20-\x7e]+$/);
    expect(header).toContain('filename="Laporan_final _v2_.pdf"');
    expect(header).toContain("filename*=UTF-8''Laporan%E2%80%94final%20%22v2%22.pdf");
  });

  it('CR/LF dibuang agar tidak bisa menyisipkan header', () => {
    expect(contentDisposition('a\r\nSet-Cookie: x.pdf')).not.toMatch(/[\r\n]/);
  });
});
