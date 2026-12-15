const { z } = require('zod');

const uuid = (label) => z.string().uuid(`ID ${label} tidak valid.`);

const batchParamsSchema = z.object({ batchId: uuid('batch') });
const revisionParamsSchema = z.object({ revisionId: uuid('revisi') });
const noteSchema = z.object({ note: z.string().max(1000, 'Catatan maksimal 1000 karakter.').optional() });

const classParamsSchema = z.object({ classId: uuid('kelas') });
const classStudentParamsSchema = z.object({ classId: uuid('kelas'), studentId: uuid('mahasiswa') });

// Nilai akhir 0–100, paling banyak 1 desimal.
const score = z.number({ message: 'Nilai harus angka.' })
  .min(0, 'Nilai minimal 0.').max(100, 'Nilai maksimal 100.')
  .refine((value) => Number.isInteger(Math.round(value * 1000) / 100), 'Nilai paling banyak 1 angka desimal.');

const scoreSchema = z.object({ score });
const revisionSchema = z.object({
  score,
  reason: z.string({ message: 'Alasan revisi wajib diisi.' }).trim().min(1, 'Alasan revisi wajib diisi.').max(1000, 'Alasan maksimal 1000 karakter.'),
});

const importParamsSchema = z.object({ id: uuid('import') });
const importFieldsSchema = z.object({
  dryRun: z.enum(['true', 'false']).default('true').transform((value) => value === 'true'),
});

module.exports = { importParamsSchema, importFieldsSchema, batchParamsSchema, revisionParamsSchema, noteSchema, classParamsSchema, classStudentParamsSchema, scoreSchema, revisionSchema };
