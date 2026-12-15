const summaryService = require('./summary.service');
const studyProgramService = require('./studyPrograms.service');
const courseService = require('./courses.service');
const accountService = require('./accounts.service');
const periodService = require('./periods.service');
const classGroupService = require('./classGroups.service');
const classService = require('./classes.service');
const adminAccountService = require('./adminAccounts.service');
const positionService = require('./positions.service');
const studentImportService = require('./studentImport.service');
const securityAlertService = require('./security-alerts.service');
const { publicError } = require('../../middlewares/authenticate');
const {
  validate, validateId, studyProgramBodySchema, courseBodySchema, courseFilterSchema,
  studentCreateSchema, studentUpdateSchema, lecturerCreateSchema, lecturerUpdateSchema, searchSchema, studentSearchSchema,
  periodBodySchema,
  classGroupCreateSchema, classGroupUpdateSchema, classGroupFilterSchema, classGroupStatusSchema,
  classLecturersSchema, openClassesSchema, classMemberSchema,
  adminCreateSchema, adminUpdateSchema, positionCreateSchema, positionEndSchema, positionFilterSchema, importFieldsSchema,
} = require('./schema');

/** Bungkus handler async: hasil → { data }, error → next(). */
const handle = (fn, status = 200) => async (req, res, next) => {
  try { res.status(status).json({ data: await fn(req) }); }
  catch (error) { next(error); }
};

module.exports = {
  /** Upload CSV lewat multer lalu import; batas ukuran → 413. */
  importStudents: (upload) => (req, res, next) => upload(req, res, async (uploadError) => {
    try {
      if (uploadError?.code === 'LIMIT_FILE_SIZE') throw publicError(413, 'FILE_TOO_LARGE', 'Ukuran file CSV maksimal 1 MB.');
      if (uploadError) throw publicError(400, 'IMPORT_INVALID', 'File CSV tidak valid.');
      const fields = validate(importFieldsSchema, req.body ?? {});
      res.json({ data: await studentImportService.importStudents(req.adminScope, req.file?.buffer, fields, req.ip) });
    } catch (error) {
      next(error);
    }
  }),

  getSummary: handle((req) => summaryService.getSummary(req.adminScope)),
  listSecurityAlerts: handle((req) => securityAlertService.listSecurityAlerts(req.adminScope, validate(securityAlertService.alertsQuerySchema, req.query))),
  listResetRequests: handle((req) => summaryService.listResetRequests(req.adminScope)),

  listStudents: handle((req) => accountService.listStudents(req.adminScope, validate(studentSearchSchema, req.query))),
  getStudent: handle((req) => accountService.getStudent(req.adminScope, validateId(req.params.id))),
  createStudent: handle((req) => accountService.createStudent(req.adminScope, validate(studentCreateSchema, req.body), req.ip), 201),
  updateStudent: handle((req) => {
    const id = validateId(req.params.id);
    return accountService.updateStudent(req.adminScope, id, validate(studentUpdateSchema, req.body), req.ip);
  }),
  listLecturers: handle((req) => accountService.listLecturers(validate(searchSchema, req.query).q)),
  getLecturer: handle((req) => accountService.getLecturer(validateId(req.params.id))),
  createLecturer: handle((req) => accountService.createLecturer(req.adminScope, validate(lecturerCreateSchema, req.body), req.ip), 201),
  updateLecturer: handle((req) => {
    const id = validateId(req.params.id);
    return accountService.updateLecturer(req.adminScope, id, validate(lecturerUpdateSchema, req.body), req.ip);
  }),
  deactivateUser: handle((req) => accountService.setActive(req.adminScope, validateId(req.params.id), false, req.ip)),
  activateUser: handle((req) => accountService.setActive(req.adminScope, validateId(req.params.id), true, req.ip)),
  resetPassword: handle((req) => accountService.resetPassword(req.adminScope, validateId(req.params.id), req.ip)),

  listPeriods: handle(() => periodService.listPeriods()),
  createPeriod: handle((req) => periodService.createPeriod(req.adminScope, validate(periodBodySchema, req.body), req.ip), 201),
  updatePeriod: handle((req) => {
    const id = validateId(req.params.id);
    return periodService.updatePeriod(req.adminScope, id, validate(periodBodySchema, req.body), req.ip);
  }),
  activatePeriod: handle((req) => periodService.activatePeriod(req.adminScope, validateId(req.params.id), req.ip)),
  deletePeriod: handle((req) => periodService.deletePeriod(req.adminScope, validateId(req.params.id), req.ip)),

  listGroupClasses: handle((req) => classService.listGroupClasses(req.adminScope, validateId(req.params.id))),
  openGroupClasses: handle((req) => {
    const id = validateId(req.params.id);
    return classService.openGroupClasses(req.adminScope, id, validate(openClassesSchema, req.body), req.ip);
  }, 201),
  getClass: handle((req) => classService.getClass(req.adminScope, validateId(req.params.id))),
  setClassLecturers: handle((req) => {
    const id = validateId(req.params.id);
    return classService.setClassLecturers(req.adminScope, id, validate(classLecturersSchema, req.body), req.ip);
  }),
  addClassMember: handle((req) => {
    const id = validateId(req.params.id);
    return classService.addClassMember(req.adminScope, id, validate(classMemberSchema, req.body), req.ip);
  }, 201),
  removeClassMember: handle((req) => {
    const id = validateId(req.params.id);
    return classService.removeClassMember(req.adminScope, id, validateId(req.params.studentId), req.ip);
  }),
  deleteClass: handle((req) => classService.deleteClass(req.adminScope, validateId(req.params.id), req.ip)),
  listClassGroups: handle((req) => classGroupService.listClassGroups(req.adminScope, validate(classGroupFilterSchema, req.query))),
  getClassGroup: handle((req) => classGroupService.getClassGroup(req.adminScope, validateId(req.params.id))),
  createClassGroup: handle((req) => classGroupService.createClassGroup(req.adminScope, validate(classGroupCreateSchema, req.body), req.ip), 201),
  updateClassGroup: handle((req) => {
    const id = validateId(req.params.id);
    return classGroupService.updateClassGroup(req.adminScope, id, validate(classGroupUpdateSchema, req.body), req.ip);
  }),
  deleteClassGroup: handle((req) => classGroupService.deleteClassGroup(req.adminScope, validateId(req.params.id), req.ip)),
  setClassGroupStatus: handle((req) => {
    const id = validateId(req.params.id);
    return classGroupService.setClassGroupStatus(req.adminScope, id, validate(classGroupStatusSchema, req.body).status, req.ip);
  }),

  listAdmins: handle(() => adminAccountService.listAdmins()),
  createAdmin: handle((req) => adminAccountService.createAdmin(req.adminScope, validate(adminCreateSchema, req.body), req.ip), 201),
  updateAdmin: handle((req) => {
    const id = validateId(req.params.id);
    return adminAccountService.updateAdmin(req.adminScope, id, validate(adminUpdateSchema, req.body), req.ip);
  }),
  deactivateAdmin: handle((req) => adminAccountService.setAdminActive(req.adminScope, validateId(req.params.id), false, req.ip)),
  activateAdmin: handle((req) => adminAccountService.setAdminActive(req.adminScope, validateId(req.params.id), true, req.ip)),
  resetAdminPassword: handle((req) => adminAccountService.resetAdminPassword(req.adminScope, validateId(req.params.id), req.ip)),

  listPositions: handle((req) => positionService.listPositions(validate(positionFilterSchema, req.query))),
  assignPosition: handle((req) => positionService.assignPosition(req.adminScope, validate(positionCreateSchema, req.body), req.ip), 201),
  endPosition: handle((req) => {
    const id = validateId(req.params.id);
    return positionService.endPosition(req.adminScope, id, validate(positionEndSchema, req.body ?? {}), req.ip);
  }),

  listStudyPrograms: handle((req) => studyProgramService.listStudyPrograms(req.adminScope)),
  createStudyProgram: handle((req) => studyProgramService.createStudyProgram(
    req.adminScope, validate(studyProgramBodySchema, req.body), req.ip,
  ), 201),
  updateStudyProgram: handle((req) => {
    const id = validateId(req.params.id);
    return studyProgramService.updateStudyProgram(req.adminScope, id, validate(studyProgramBodySchema, req.body), req.ip);
  }),
  deleteStudyProgram: handle((req) => studyProgramService.deleteStudyProgram(req.adminScope, validateId(req.params.id), req.ip)),

  listCourses: handle((req) => courseService.listCourses(req.adminScope, validate(courseFilterSchema, req.query))),
  getCourse: handle((req) => courseService.getCourse(req.adminScope, validateId(req.params.id))),
  createCourse: handle((req) => courseService.createCourse(req.adminScope, validate(courseBodySchema, req.body), req.ip), 201),
  updateCourse: handle((req) => {
    const id = validateId(req.params.id);
    return courseService.updateCourse(req.adminScope, id, validate(courseBodySchema, req.body), req.ip);
  }),
  deleteCourse: handle((req) => courseService.deleteCourse(req.adminScope, validateId(req.params.id), req.ip)),
};
