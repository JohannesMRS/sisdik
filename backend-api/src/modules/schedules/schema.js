const { z } = require('zod');

const uuid = (label) => z.string().uuid(`ID ${label} tidak valid.`);
const time = (label) => z.string({ message: `${label} wajib diisi.` }).regex(/^([01]\d|2[0-3]):[0-5]\d$/, `${label} ditulis HH:MM.`);

const classParamsSchema = z.object({ id: uuid('kelas') });
const scheduleParamsSchema = z.object({ id: uuid('kelas'), scheduleId: uuid('jadwal') });

// Senin–Sabtu, 06:00–22:00, selesai setelah mulai; ruang dinormalkan (trim, huruf besar).
const scheduleSchema = z.object({
  dayOfWeek: z.number({ message: 'Hari wajib dipilih.' }).int().min(1, 'Hari tidak valid.').max(6, 'Kuliah hanya Senin–Sabtu.'),
  startTime: time('Jam mulai'),
  endTime: time('Jam selesai'),
  room: z.string({ message: 'Ruang wajib diisi.' }).trim().min(1, 'Ruang wajib diisi.').max(30, 'Ruang maksimal 30 karakter.')
    .transform((value) => value.replace(/\s+/g, ' ').toUpperCase()),
})
  .refine((value) => value.startTime >= '06:00' && value.endTime <= '22:00', { message: 'Jam kuliah antara 06:00 dan 22:00.', path: ['startTime'] })
  .refine((value) => value.endTime > value.startTime, { message: 'Jam selesai harus setelah jam mulai.', path: ['endTime'] });

module.exports = { classParamsSchema, scheduleParamsSchema, scheduleSchema };
