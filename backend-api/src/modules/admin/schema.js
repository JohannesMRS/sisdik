const { z } = require('zod');
const { publicError } = require('../../middlewares/authenticate');
const { notFound } = require('./helpers');
const { profileFields, titleFields } = require('../profile/schema');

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
  degreeLevel: z.enum(['D3', 'D4'], 'Jenjang harus D3 atau D4.'),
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

const isoDate = z.iso.date('Format tanggal YYYY-MM-DD.');
const periodBodySchema = z.object({
  startYear: z.number().int().min(2000, 'Tahun 2000–2100.').max(2100, 'Tahun 2000–2100.'),
  term: z.enum(['ganjil', 'genap'], 'Semester harus ganjil atau genap.'),
  startsOn: isoDate,
  endsOn: isoDate,
}).refine((value) => value.endsOn > value.startsOn, { path: ['endsOn'], message: 'Tanggal selesai harus setelah tanggal mulai.' });


const fullName = z.string().trim().min(1, 'Nama wajib diisi.').max(150, 'Nama maksimal 150 karakter.');
const identifier = (label) => z.string().trim().min(1, `${label} wajib diisi.`).max(30, `${label} maksimal 30 karakter.`);
const cohortYear = z.number().int().min(2000, 'Angkatan 2000–2100.').max(2100, 'Angkatan 2000–2100.');
const atLeastOneField = (value) => Object.keys(value).length > 0;

// IPK tidak lagi diisi admin (berasal dari nilai dosen); field `gpa` di body dibuang oleh zod.
const studentStatus = z.enum(['aktif', 'cuti', 'lulus', 'keluar'], 'Status tidak valid.');
const studentCreateSchema = z.object({
  fullName, nim: identifier('NIM'), studyProgramId: uuid.optional(), cohortYear, classGroupId: uuid.optional(),
});
const studentUpdateSchema = z.object({
  fullName: fullName.optional(),
  nim: identifier('NIM').optional(),
  studyProgramId: uuid.optional(),
  cohortYear: cohortYear.optional(),
  classGroupId: uuid.nullable().optional(),
  status: studentStatus.optional(),
  semesterAdjustment: z.number().int().min(-8, 'Penyesuaian −8 sampai 8.').max(8, 'Penyesuaian −8 sampai 8.').optional(),
  gender: profileFields.gender,
  email: profileFields.email,
  phone: profileFields.phone,
}).refine(atLeastOneField, 'Minimal satu data diubah.');

const classGroupCreateSchema = z.object({
  studyProgramId: uuid.optional(),
  cohortYear,
  section: z.string().trim().toUpperCase().regex(/^[A-Z]{1,3}$/, 'Kelas 1–3 huruf, mis. A.'),
  advisorLecturerId: uuid.nullable().optional(),
});
const classGroupUpdateSchema = z.object({
  section: z.string().trim().toUpperCase().regex(/^[A-Z]{1,3}$/, 'Kelas 1–3 huruf, mis. A.').optional(),
  advisorLecturerId: uuid.nullable().optional(),
}).refine(atLeastOneField, 'Minimal satu data diubah.');
const classGroupFilterSchema = z.object({
  studyProgramId: uuid.optional(),
  cohortYear: z.coerce.number().int().min(2000).max(2100).optional(),
});
const adminCreateSchema = z.object({ identifier: identifier('NIP/ID'), fullName, studyProgramId: uuid });
const adminUpdateSchema = z.object({ fullName: fullName.optional(), studyProgramId: uuid.optional() })
  .refine(atLeastOneField, 'Minimal satu data diubah.');
const positionCreateSchema = z.object({
  lecturerId: uuid,
  position: z.enum(['kajur', 'sekjur', 'kaprodi', 'kalab'], 'Jabatan tidak valid.'),
  studyProgramId: uuid.optional(),
});
const positionEndSchema = z.object({ endsOn: z.iso.date('Format tanggal YYYY-MM-DD.').optional() });
const positionFilterSchema = z.object({ active: z.enum(['true', 'false']).default('true').transform((value) => value === 'true') });

// Field multipart import CSV: dryRun default true (pratinjau).
const importFieldsSchema = z.object({
  studyProgramId: uuid.optional(),
  dryRun: z.enum(['true', 'false']).default('true').transform((value) => value === 'true'),
});

const classGroupStatusSchema = z.object({ status: studentStatus });
const lecturerCreateSchema = z.object({ fullName, nip: identifier('NIP') });
const lecturerUpdateSchema = z.object({
  fullName: fullName.optional(),
  nip: identifier('NIP').optional(),
  gender: profileFields.gender,
  email: profileFields.email,
  phone: profileFields.phone,
  ...titleFields,
})
  .refine(atLeastOneField, 'Minimal satu data diubah.');
const searchSchema = z.object({ q: z.string().max(100).optional() });
const studentSearchSchema = searchSchema.extend({ studyProgramId: uuid.optional() });


const classLecturersSchema = z.object({
  lecturerIds: z.array(uuid).min(1, 'Pilih minimal satu dosen.').max(10, 'Maksimal 10 dosen.'),
  coordinatorId: uuid,
});
const openClassesSchema = z.object({
  courses: z.array(classLecturersSchema.extend({ courseId: uuid })).min(1, 'Pilih minimal satu mata kuliah.').max(20),
});
const classMemberSchema = z.object({ studentId: uuid });

module.exports = {
  classLecturersSchema, openClassesSchema, classMemberSchema,
  studentSearchSchema,
  adminCreateSchema, adminUpdateSchema, positionCreateSchema, positionEndSchema, positionFilterSchema, importFieldsSchema,
  periodBodySchema, classGroupCreateSchema, classGroupUpdateSchema, classGroupFilterSchema, classGroupStatusSchema,
  validate, validateId, studyProgramBodySchema, courseBodySchema, courseFilterSchema,
  studentCreateSchema, studentUpdateSchema, lecturerCreateSchema, lecturerUpdateSchema, searchSchema,
};
