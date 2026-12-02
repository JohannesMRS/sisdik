const { z } = require('zod');
const { publicError } = require('../../middlewares/authenticate');
const { notFound } = require('./helpers');

/** Validasi body/query dengan zod → 400 VALIDATION_ERROR (pola sama dengan modul dosen). */
function validate(schema, value) {
  const parsed = schema.safeParse(value);
  if (!parsed.success) {
    throw publicError(400, 'VALIDATION_ERROR', 'Data permintaan tidak valid.', parsed.error.issues.map((issue) => ({ field: issue.path.join('.'), message: issue.message })));
  }
  return parsed.data;
}

// UUID dinormalkan ke huruf kecil agar sama dengan nilai dari PostgreSQL saat dibandingkan sebagai string.
const uuid = z.string().uuid().transform((value) => value.toLowerCase());

/** ID di path yang bukan UUID diperlakukan sebagai data tidak ditemukan (404). */
function validateId(value) {
  const parsed = uuid.safeParse(value);
  if (!parsed.success) throw notFound();
  return parsed.data;
}

const studyProgramBodySchema = z.object({
  code: z.string().trim().min(1, 'Kode prodi wajib diisi.').max(10, 'Kode prodi maksimal 10 karakter.')
    .transform((value) => value.toUpperCase()),
  name: z.string().trim().min(1, 'Nama prodi wajib diisi.').max(100, 'Nama prodi maksimal 100 karakter.'),
});

const courseBodySchema = z.object({
  code: z.string().trim().min(1, 'Kode MK wajib diisi.').max(20, 'Kode MK maksimal 20 karakter.')
    .transform((value) => value.toUpperCase()),
  name: z.string().trim().min(1, 'Nama MK wajib diisi.').max(150, 'Nama MK maksimal 150 karakter.'),
  credits: z.number().int().min(1, 'SKS 1–6.').max(6, 'SKS 1–6.'),
  semester: z.number().int().min(1, 'Semester 1–8.').max(8, 'Semester 1–8.'),
  // null = MK Umum (semua prodi).
  studyProgramId: uuid.nullable(),
});

const courseFilterSchema = z.object({
  semester: z.coerce.number().int().min(1).max(8).optional(),
  studyProgramId: uuid.optional(),
});

const lecturerLinkSchema = z.object({ lecturerId: uuid });

const fullName = z.string().trim().min(1, 'Nama wajib diisi.').max(150, 'Nama maksimal 150 karakter.');
const identifier = (label) => z.string().trim().min(1, `${label} wajib diisi.`).max(30, `${label} maksimal 30 karakter.`);
const gpa = z.number().min(0, 'IPK 0.00–4.00.').max(4, 'IPK 0.00–4.00.');
const atLeastOneField = (value) => Object.keys(value).length > 0;

const studentCreateSchema = z.object({ fullName, nim: identifier('NIM'), studyProgramId: uuid, gpa: gpa.optional() });
const studentUpdateSchema = z.object({
  fullName: fullName.optional(), nim: identifier('NIM').optional(), studyProgramId: uuid.optional(), gpa: gpa.optional(),
}).refine(atLeastOneField, 'Minimal satu data diubah.');
const lecturerCreateSchema = z.object({ fullName, nip: identifier('NIP') });
const lecturerUpdateSchema = z.object({ fullName: fullName.optional(), nip: identifier('NIP').optional() })
  .refine(atLeastOneField, 'Minimal satu data diubah.');
const searchSchema = z.object({ q: z.string().max(100).optional() });

const semesterParamSchema = z.object({ semester: z.coerce.number().int().min(1, 'Semester 1–8.').max(8, 'Semester 1–8.') });
const ACADEMIC_TERM = /^(\d{4})\/(\d{4}) (Ganjil|Genap)$/;
const semesterCoursesSchema = z.object({
  academicTerm: z.string().regex(ACADEMIC_TERM, 'Format tahun akademik: YYYY/YYYY Ganjil|Genap.')
    .refine((value) => {
      const [, first, second] = value.match(ACADEMIC_TERM) ?? [];
      return Number(second) === Number(first) + 1;
    }, 'Tahun kedua harus tahun pertama + 1.'),
  courseIds: z.array(uuid).max(30, 'Maksimal 30 mata kuliah.')
    .refine((ids) => new Set(ids).size === ids.length, 'Mata kuliah tidak boleh ganda.'),
});

module.exports = {
  semesterParamSchema, semesterCoursesSchema,
  validate, validateId, studyProgramBodySchema, courseBodySchema, courseFilterSchema, lecturerLinkSchema,
  studentCreateSchema, studentUpdateSchema, lecturerCreateSchema, lecturerUpdateSchema, searchSchema,
};
