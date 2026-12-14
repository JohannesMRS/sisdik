const { z } = require('zod');

const classParamsSchema = z.object({
  classId: z.string().uuid('ID kelas tidak valid.'),
});

const assignmentParamsSchema = z.object({
  assignmentId: z.string().uuid('ID tugas tidak valid.'),
});

const submissionParamsSchema = z.object({
  submissionId: z.string().uuid('ID pengumpulan tidak valid.'),
});

// description = teks soal/instruksi (essay), maks 20.000 karakter.
const assignmentBodySchema = z.object({
  title: z.string().trim().min(1, 'Judul wajib diisi.').max(200, 'Judul maksimal 200 karakter.'),
  description: z.string().trim().max(20000, 'Soal maksimal 20.000 karakter.'),
  deadline: z.string().datetime({ offset: true, message: 'Deadline tidak valid.' }),
});

// Link pertemuan daring: hanya https, maks 500 karakter; null = hapus.
const meetingUrlSchema = z.object({
  meetingUrl: z.string().trim().max(500, 'Link maksimal 500 karakter.')
    .refine((value) => {
      try { return new URL(value).protocol === 'https:'; } catch { return false; }
    }, 'Link harus diawali https:// dan valid.')
    .nullable(),
});

const studentParamsSchema = z.object({
  assignmentId: z.string().uuid('ID tugas tidak valid.'),
  studentId: z.string().uuid('ID mahasiswa tidak valid.'),
});

// Skor 0–100, maksimal satu angka desimal; komentar opsional maks 2.000 karakter.
const gradeBodySchema = z.object({
  score: z.number({ message: 'Skor harus angka.' }).min(0, 'Skor minimal 0.').max(100, 'Skor maksimal 100.')
    .refine((value) => Math.abs(value * 10 - Math.round(value * 10)) < 1e-9, 'Skor maksimal satu angka desimal.'),
  comment: z.string().trim().max(2000, 'Komentar maksimal 2.000 karakter.').nullable().optional()
    .transform((value) => (value ? value : null)),
});

module.exports = {
  studentParamsSchema,
  gradeBodySchema,
  meetingUrlSchema,
  classParamsSchema,
  assignmentParamsSchema,
  submissionParamsSchema,
  assignmentBodySchema,
};
