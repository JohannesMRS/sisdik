const { validate, handle } = require('../attendance/controller');
const studentService = require('./student.service');
const lecturerService = require('./lecturer.service');
const kaprodiService = require('./kaprodi.service');
const { batchParamsSchema, revisionParamsSchema, noteSchema, classParamsSchema, classStudentParamsSchema, scoreSchema, revisionSchema } = require('./schema');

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
