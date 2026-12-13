const { z } = require('zod');

const classParamsSchema = z.object({
  classId: z.string().uuid('ID kelas tidak valid.'),
});

const assignmentParamsSchema = z.object({
  assignmentId: z.string().uuid('ID tugas tidak valid.'),
});

module.exports = { classParamsSchema, assignmentParamsSchema };
