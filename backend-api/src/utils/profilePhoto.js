/**
 * Pemrosesan foto profil di server: validasi isi file, potong persegi 512x512,
 * latar putih untuk PNG transparan, dan buang seluruh metadata (EXIF, lokasi GPS).
 */
const sharp = require('sharp');
const { publicError } = require('../middlewares/authenticate');

const PHOTO_SIZE = 512;
// Tolak "bom dekompresi": file kecil berdimensi raksasa.
const MAX_INPUT_PIXELS = 40_000_000;
const INVALID_MESSAGE = 'Foto harus berupa JPEG atau PNG yang valid.';

function isJpeg(buffer) {
  return buffer.length >= 3 && buffer[0] === 0xff && buffer[1] === 0xd8 && buffer[2] === 0xff;
}

function isPng(buffer) {
  return buffer.length >= 8 && buffer.subarray(0, 8).equals(Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]));
}

async function processProfilePhoto(buffer) {
  if (!Buffer.isBuffer(buffer) || !(isJpeg(buffer) || isPng(buffer))) {
    throw publicError(400, 'FILE_TYPE_NOT_ALLOWED', INVALID_MESSAGE);
  }
  try {
    // Output JPEG tanpa withMetadata(): sharp tidak menyalin EXIF/GPS/ICC dari input.
    return await sharp(buffer, { limitInputPixels: MAX_INPUT_PIXELS })
      .rotate()
      .resize(PHOTO_SIZE, PHOTO_SIZE, { fit: 'cover', position: 'centre' })
      .flatten({ background: '#ffffff' })
      .jpeg({ quality: 85 })
      .toBuffer();
  } catch (_) {
    throw publicError(400, 'FILE_TYPE_NOT_ALLOWED', INVALID_MESSAGE);
  }
}

module.exports = { processProfilePhoto, PHOTO_SIZE };
