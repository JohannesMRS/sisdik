const { validate, handle } = require('../attendance/controller');
const studentService = require('./student.service');
const lecturerService = require('./lecturer.service');
const { classParamsSchema, classStudentParamsSchema, scoreSchema, revisionSchema } = require('./schema');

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
};
