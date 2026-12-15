const { z } = require('zod');

const uuid = (label) => z.string().uuid(`ID ${label} tidak valid.`);
const date = (label) => z.string({ message: `${label} wajib diisi.` }).regex(/^\d{4}-\d{2}-\d{2}$/, `${label} ditulis YYYY-MM-DD.`);

const eventSchema = z.object({
  periodId: uuid('periode'),
  title: z.string({ message: 'Judul wajib diisi.' }).trim().min(1, 'Judul wajib diisi.').max(150, 'Judul maksimal 150 karakter.'),
  kind: z.enum(['kuliah', 'uts', 'uas', 'libur', 'lainnya'], { message: 'Jenis agenda tidak valid.' }),
  startsOn: date('Tanggal mulai'),
  endsOn: date('Tanggal selesai'),
  description: z.string().trim().max(1000, 'Keterangan maksimal 1000 karakter.').nullable().optional()
    .transform((value) => value || null),
}).refine((value) => value.endsOn >= value.startsOn, { message: 'Tanggal selesai tidak boleh sebelum tanggal mulai.', path: ['endsOn'] });

const listSchema = z.object({ periodId: uuid('periode').optional() });
const idParamsSchema = z.object({ id: uuid('agenda') });

module.exports = { eventSchema, listSchema, idParamsSchema };
