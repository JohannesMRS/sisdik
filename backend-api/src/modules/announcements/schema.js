const { z } = require('zod');

const uuid = (label) => z.string().uuid(`ID ${label} tidak valid.`);

const title = z.string({ message: 'Judul wajib diisi.' }).trim().min(1, 'Judul wajib diisi.').max(150, 'Judul maksimal 150 karakter.');
const body = z.string({ message: 'Isi wajib diisi.' }).trim().min(1, 'Isi wajib diisi.').max(5000, 'Isi maksimal 5.000 karakter.');
const editable = {
  title,
  body,
  pinned: z.boolean().default(false),
  expiresAt: z.string().datetime({ offset: true, message: 'Tanggal kedaluwarsa tidak valid.' }).nullable().default(null),
};

const createSchema = z.object({
  scope: z.enum(['department', 'study_program', 'class'], { message: 'Sasaran tidak valid.' }),
  audience: z.enum(['all', 'students', 'lecturers'], { message: 'Penerima tidak valid.' }).default('all'),
  studyProgramId: uuid('prodi').optional(),
  classId: uuid('kelas').optional(),
  cohortYear: z.number().int().min(2000).max(2100).optional(),
  classGroupId: uuid('rombel').optional(),
  ...editable,
})
  .refine((v) => v.scope === 'study_program' || (v.cohortYear === undefined && v.classGroupId === undefined),
    { message: 'Saringan angkatan/rombel hanya untuk pengumuman prodi.', path: ['cohortYear'] })
  .refine((v) => !(v.cohortYear !== undefined && v.classGroupId !== undefined),
    { message: 'Pilih angkatan atau rombel, tidak keduanya.', path: ['classGroupId'] })
  .refine((v) => v.scope !== 'class' || v.classId, { message: 'Kelas wajib dipilih.', path: ['classId'] });

const updateSchema = z.object({ audience: z.enum(['all', 'students', 'lecturers']).optional(), ...editable });
const pageSchema = z.object({ page: z.coerce.number().int().min(1).max(1000).default(1) });
const idParamsSchema = z.object({ id: uuid('pengumuman') });
const classParamsSchema = z.object({ classId: uuid('kelas') });

module.exports = { createSchema, updateSchema, pageSchema, idParamsSchema, classParamsSchema };
