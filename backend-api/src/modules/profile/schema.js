/**
 * Fase 4B: field profil diperluas. String kosong (setelah trim) berarti "hapus" (null).
 */
const { z } = require('zod');

/** Normalisasi no. WA ke format `62…`: buang spasi/strip/titik, `0…` → `62…`, `+62…` → `62…`. */
function normalizePhone(input) {
  const digits = String(input).replace(/[\s.\-()]/g, '');
  if (!digits) return null;
  if (digits.startsWith('+')) return digits.slice(1);
  if (digits.startsWith('0')) return `62${digits.slice(1)}`;
  return digits;
}

const blankToNull = (transform = (v) => v) => (value) => {
  if (typeof value !== 'string') return value;
  const trimmed = value.trim();
  return trimmed === '' ? null : transform(trimmed);
};

const NO_CONTROL = /^[^\u0000-\u001f\u007f]*$/;

const email = z.preprocess(
  blankToNull((v) => v.toLowerCase()),
  z.email('Format email tidak valid.').max(120, 'Email maksimal 120 karakter.').nullable(),
);
const phone = z.preprocess(
  (value) => (typeof value === 'string' ? normalizePhone(value) : value),
  z.string().regex(/^62\d{8,13}$/, 'Nomor WA tidak valid.').nullable(),
);
const bio = z.preprocess(blankToNull(), z.string().max(300, 'Bio maksimal 300 karakter.').nullable());
const gender = z.enum(['L', 'P'], 'Jenis kelamin harus L atau P.').nullable();
const title = (max) => z.preprocess(
  blankToNull(),
  z.string().max(max, `Gelar maksimal ${max} karakter.`).regex(NO_CONTROL, 'Gelar mengandung karakter tidak valid.').nullable(),
);

const profileFields = {
  gender: gender.optional(), bio: bio.optional(), email: email.optional(), phone: phone.optional(),
};
const titleFields = { academicTitlePrefix: title(30).optional(), academicTitleSuffix: title(60).optional() };

/** Edit profil sendiri: hanya bio, email, WA. Field lain ditolak. */
const selfProfileSchema = z.object({ bio: profileFields.bio, email: profileFields.email, phone: profileFields.phone })
  .strict('Hanya bio, email, dan no. WA yang bisa diubah sendiri.')
  .refine((value) => Object.keys(value).length > 0, 'Minimal satu data diubah.');

const COLUMNS = {
  gender: 'gender', bio: 'bio', email: 'email', phone: 'phone',
  academicTitlePrefix: 'academic_title_prefix', academicTitleSuffix: 'academic_title_suffix',
};

module.exports = { normalizePhone, profileFields, titleFields, selfProfileSchema, COLUMNS };
