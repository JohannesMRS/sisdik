const { z } = require('zod');

const uuid = (label) => z.string().uuid(`ID ${label} tidak valid.`);

const classParamsSchema = z.object({ classId: uuid('kelas') });
const sessionParamsSchema = z.object({ sessionId: uuid('sesi') });
const sessionStudentParamsSchema = z.object({ sessionId: uuid('sesi'), studentId: uuid('mahasiswa') });

// Durasi 5–60 menit (bawaan 15); pertemuan 1–32 (bawaan = terbesar + 1).
const openSessionSchema = z.object({
  meetingNumber: z.number().int().min(1, 'Pertemuan minimal 1.').max(32, 'Pertemuan maksimal 32.').optional(),
  durationMinutes: z.number().int().min(5, 'Durasi minimal 5 menit.').max(60, 'Durasi maksimal 60 menit.').default(15),
  requireFace: z.boolean().default(false),
});

const STATUSES = ['hadir', 'izin', 'sakit', 'alpa'];
const statusSchema = z.object({ status: z.enum(STATUSES, { message: 'Status harus hadir, izin, sakit, atau alpa.' }) });

// Kode presensi: tepat 6 digit (boleh diawali 0).
const checkInSchema = z.object({
  code: z.string().trim().regex(/^[0-9]{6}$/, 'Kode harus 6 digit angka.'),
  challengeId: z.string().uuid('Tantangan wajah tidak valid.').optional(),
});

module.exports = {
  classParamsSchema, sessionParamsSchema, sessionStudentParamsSchema, openSessionSchema, statusSchema, checkInSchema, STATUSES,
};
