const { validateUpload, SUBMISSION_KINDS, ATTACHMENT_KINDS } = require('../src/utils/fileValidation');

const PPTX_MIME = 'application/vnd.openxmlformats-officedocument.presentationml.presentation';
const zipBytes = Buffer.from([0x50, 0x4b, 0x03, 0x04, 1, 2, 3]);
const file = (originalname, mimetype, buffer, size = buffer.length) => ({ originalname, mimetype, buffer, size });
const codeOf = (fn) => { try { fn(); return null; } catch (error) { return error.code; } };

test('PDF asli lolos untuk lampiran dan pengumpulan', () => {
  const pdf = file('soal.pdf', 'application/pdf', Buffer.from('%PDF-1.7 isi'));
  expect(codeOf(() => validateUpload(pdf, ATTACHMENT_KINDS))).toBeNull();
  expect(codeOf(() => validateUpload(pdf, SUBMISSION_KINDS))).toBeNull();
});

test('PPTX asli lolos, PPTX palsu ditolak', () => {
  expect(codeOf(() => validateUpload(file('slide.pptx', PPTX_MIME, zipBytes), ATTACHMENT_KINDS))).toBeNull();
  expect(codeOf(() => validateUpload(file('slide.pptx', PPTX_MIME, Buffer.from('bukan zip')), ATTACHMENT_KINDS))).toBe('FILE_TYPE_NOT_ALLOWED');
});

test('ZIP ditolak untuk lampiran dosen tetapi diterima untuk pengumpulan', () => {
  const zip = file('kode.zip', 'application/zip', zipBytes);
  expect(codeOf(() => validateUpload(zip, ATTACHMENT_KINDS))).toBe('FILE_TYPE_NOT_ALLOWED');
  expect(codeOf(() => validateUpload(zip, SUBMISSION_KINDS))).toBeNull();
});

test('lebih dari 10 MB → 413, tanpa file → 400', () => {
  expect(codeOf(() => validateUpload(file('a.pdf', 'application/pdf', Buffer.from('%PDF-'), 10 * 1024 * 1024 + 1), ATTACHMENT_KINDS))).toBe('FILE_TOO_LARGE');
  expect(codeOf(() => validateUpload(undefined, ATTACHMENT_KINDS))).toBe('VALIDATION_ERROR');
});

test('pesan menyebut tipe yang diizinkan', () => {
  try { validateUpload(file('a.exe', 'application/octet-stream', Buffer.from('MZ')), ATTACHMENT_KINDS); } catch (error) {
    expect(error.message).toBe('File harus berupa PDF, DOCX, atau PPTX yang valid.');
  }
  try { validateUpload(file('a.exe', 'application/octet-stream', Buffer.from('MZ')), SUBMISSION_KINDS); } catch (error) {
    expect(error.message).toBe('File harus berupa PDF, DOCX, PPTX, atau ZIP yang valid.');
  }
});
