const path = require('path');
const { publicError } = require('../middlewares/authenticate');

const MAX_FILE_BYTES = 10 * 1024 * 1024;

// Tiap tipe: ekstensi, MIME yang diterima, dan magic bytes.
const isPdf = (data) => data.length >= 5 && data.subarray(0, 5).toString('ascii') === '%PDF-';
const isZip = (data) => data.length >= 4 && data[0] === 0x50 && data[1] === 0x4b && [0x03, 0x05, 0x07].includes(data[2]);

const KINDS = {
  pdf: { ext: '.pdf', label: 'PDF', mimes: ['application/pdf'], magic: isPdf },
  docx: { ext: '.docx', label: 'DOCX', mimes: ['application/vnd.openxmlformats-officedocument.wordprocessingml.document', 'application/zip'], magic: isZip },
  pptx: { ext: '.pptx', label: 'PPTX', mimes: ['application/vnd.openxmlformats-officedocument.presentationml.presentation', 'application/zip'], magic: isZip },
  zip: { ext: '.zip', label: 'ZIP', mimes: ['application/zip', 'application/x-zip-compressed'], magic: isZip },
};

const SUBMISSION_KINDS = ['pdf', 'docx', 'pptx', 'zip'];
const ATTACHMENT_KINDS = ['pdf', 'docx', 'pptx'];

/** "PDF, DOCX, atau PPTX" */
function kindList(kinds) {
  const labels = kinds.map((kind) => KINDS[kind].label);
  return labels.length === 1 ? labels[0] : `${labels.slice(0, -1).join(', ')}, atau ${labels.at(-1)}`;
}

/** Validasi file multer (memoryStorage): wajib ada, ≤ 10 MB, ekstensi + MIME + magic bytes sesuai salah satu `kinds`. */
function validateUpload(file, kinds) {
  if (!file) throw publicError(400, 'VALIDATION_ERROR', 'File wajib dipilih.', [{ field: 'file', message: 'File wajib dipilih.' }]);
  if (file.size > MAX_FILE_BYTES) throw publicError(413, 'FILE_TOO_LARGE', 'Ukuran file maksimal 10 MB.');
  const ext = path.extname(file.originalname.toLowerCase());
  const allowed = kinds.some((kind) => {
    const rule = KINDS[kind];
    return ext === rule.ext && rule.mimes.includes(file.mimetype) && rule.magic(file.buffer);
  });
  if (!allowed) throw publicError(400, 'FILE_TYPE_NOT_ALLOWED', `File harus berupa ${kindList(kinds)} yang valid.`);
}

module.exports = { validateUpload, SUBMISSION_KINDS, ATTACHMENT_KINDS, MAX_FILE_BYTES };
