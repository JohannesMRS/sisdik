const { z } = require('zod');

const classParamsSchema = z.object({
  classId: z.string().uuid('ID kelas tidak valid.'),
});

const assignmentParamsSchema = z.object({
  assignmentId: z.string().uuid('ID tugas tidak valid.'),
});

// Jawaban teks pengumpulan (opsional bila ada file), maks 20.000 karakter.
const submissionBodySchema = z.object({
  answerText: z.string().max(20000, 'Jawaban maksimal 20.000 karakter.').optional(),
});

module.exports = { classParamsSchema, assignmentParamsSchema, submissionBodySchema };
