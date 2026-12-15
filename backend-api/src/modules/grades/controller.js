const { validate, handle } = require('../attendance/controller');
const studentService = require('./student.service');
const lecturerService = require('./lecturer.service');
const kaprodiService = require('./kaprodi.service');
const importService = require('./import.service');
const { publicError } = require('../../middlewares/authenticate');
const { importParamsSchema, importFieldsSchema, batchParamsSchema, revisionParamsSchema, noteSchema, classParamsSchema, classStudentParamsSchema, scoreSchema, revisionSchema } = require('./schema');

const classId = (req) => validate(classParamsSchema, req.params).classId;
const classStudent = (req) => validate(classStudentParamsSchema, req.params);

module.exports = {
  getTranscript: handle((req) => studentService.getTranscript(req.user.id)),
  getFinalGrades: handle((req) => lecturerService.getFinalGrades(req.user.id, classId(req), req.ip)),
  saveFinalGrade: handle((req) => {
    const params = classStudent(req);
    return lecturerService.saveFinalGrade(req.user.id, params.classId, params.studentId, validate(scoreSchema, req.body).score, req.ip);
  }),
  submitFinalGrades: handle((req) => lecturerService.submitFinalGrades(req.user.id, classId(req), req.ip)),
  requestRevision: handle((req) => {
    const params = classStudent(req);
    return lecturerService.requestRevision(req.user.id, params.classId, params.studentId, validate(revisionSchema, req.body), req.ip);
  }, 201),
  // Multer dijalankan di sini agar error ukuran/format menjadi respons JSON yang rapi.
  importGrades: (upload) => (req, res, next) => upload(req, res, async (uploadError) => {
    try {
      if (uploadError?.code === 'LIMIT_FILE_SIZE') throw publicError(413, 'FILE_TOO_LARGE', 'Ukuran file CSV maksimal 1 MB.');
      if (uploadError) throw publicError(400, 'IMPORT_INVALID', 'File CSV tidak valid.');
      const fields = validate(importFieldsSchema, req.body ?? {});
      const data = await importService.importGrades(req.adminScope, req.file?.buffer, fields, req.ip);
      res.status(fields.dryRun ? 200 : 201).json({ data });
    } catch (error) {
      next(error);
    }
  }),
  listImports: handle((req) => importService.listImports(req.adminScope)),
  deleteImport: handle((req) => importService.deleteImport(req.adminScope, validate(importParamsSchema, req.params).id, req.ip)),
  listApprovals: handle((req) => kaprodiService.listApprovals(req.user.id)),
  getBatch: handle((req) => kaprodiService.getBatch(req.user.id, validate(batchParamsSchema, req.params).batchId, req.ip)),
  approveBatch: handle((req) => kaprodiService.reviewBatch(req.user.id, validate(batchParamsSchema, req.params).batchId, 'approved', null, req.ip)),
  returnBatch: handle((req) => kaprodiService.reviewBatch(
    req.user.id, validate(batchParamsSchema, req.params).batchId, 'returned', validate(noteSchema, req.body).note, req.ip,
  )),
  approveRevision: handle((req) => kaprodiService.decideRevision(
    req.user.id, validate(revisionParamsSchema, req.params).revisionId, 'approved', validate(noteSchema, req.body).note, req.ip,
  )),
  rejectRevision: handle((req) => kaprodiService.decideRevision(
    req.user.id, validate(revisionParamsSchema, req.params).revisionId, 'rejected', validate(noteSchema, req.body).note, req.ip,
  )),
};
