const { z } = require('zod');

const uuidParamsSchema = z.object({
  courseId: z.string().uuid('ID mata kuliah tidak valid.'),
});

const assignmentParamsSchema = z.object({
  assignmentId: z.string().uuid('ID tugas tidak valid.'),
});

const submissionParamsSchema = z.object({
  submissionId: z.string().uuid('ID pengumpulan tidak valid.'),
});

const assignmentBodySchema = z.object({
  title: z.string().trim().min(1, 'Judul wajib diisi.').max(200, 'Judul maksimal 200 karakter.'),
  description: z.string().trim().max(5000, 'Deskripsi terlalu panjang.'),
  deadline: z.string().datetime({ offset: true, message: 'Deadline tidak valid.' }),
});

module.exports = {
  uuidParamsSchema,
  assignmentParamsSchema,
  submissionParamsSchema,
  assignmentBodySchema,
};
