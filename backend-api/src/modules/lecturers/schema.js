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

module.exports = {
  classParamsSchema,
  assignmentParamsSchema,
  submissionParamsSchema,
  assignmentBodySchema,
};
