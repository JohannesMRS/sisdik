const summaryService = require('./summary.service');
const studyProgramService = require('./studyPrograms.service');
const courseService = require('./courses.service');
const accountService = require('./accounts.service');
const enrollmentService = require('./enrollments.service');
const {
  validate, validateId, studyProgramBodySchema, courseBodySchema, courseFilterSchema, lecturerLinkSchema,
  studentCreateSchema, studentUpdateSchema, lecturerCreateSchema, lecturerUpdateSchema, searchSchema,
  semesterParamSchema, semesterCoursesSchema,
} = require('./schema');

/** Bungkus handler async: hasil → { data }, error → next(). */
const handle = (fn, status = 200) => async (req, res, next) => {
  try { res.status(status).json({ data: await fn(req) }); }
  catch (error) { next(error); }
};

module.exports = {
  getSummary: handle(() => summaryService.getSummary()),
  listResetRequests: handle(() => summaryService.listResetRequests()),

  listStudents: handle((req) => accountService.listStudents(validate(searchSchema, req.query).q)),
  getStudent: handle((req) => accountService.getStudent(validateId(req.params.id))),
  createStudent: handle((req) => accountService.createStudent(req.user.id, validate(studentCreateSchema, req.body), req.ip), 201),
  updateStudent: handle((req) => {
    const id = validateId(req.params.id);
    return accountService.updateStudent(req.user.id, id, validate(studentUpdateSchema, req.body), req.ip);
  }),
  listLecturers: handle((req) => accountService.listLecturers(validate(searchSchema, req.query).q)),
  getLecturer: handle((req) => accountService.getLecturer(validateId(req.params.id))),
  createLecturer: handle((req) => accountService.createLecturer(req.user.id, validate(lecturerCreateSchema, req.body), req.ip), 201),
  updateLecturer: handle((req) => {
    const id = validateId(req.params.id);
    return accountService.updateLecturer(req.user.id, id, validate(lecturerUpdateSchema, req.body), req.ip);
  }),
  getCourseOptions: handle((req) => {
    const { semester } = validate(semesterParamSchema, req.params);
    return enrollmentService.getCourseOptions(validateId(req.params.id), semester);
  }),
  setSemesterCourses: handle((req) => {
    const { semester } = validate(semesterParamSchema, req.params);
    const id = validateId(req.params.id);
    return enrollmentService.setSemesterCourses(req.user.id, id, semester, validate(semesterCoursesSchema, req.body), req.ip);
  }),
  deactivateUser: handle((req) => accountService.setActive(req.user.id, validateId(req.params.id), false, req.ip)),
  activateUser: handle((req) => accountService.setActive(req.user.id, validateId(req.params.id), true, req.ip)),
  resetPassword: handle((req) => accountService.resetPassword(req.user.id, validateId(req.params.id), req.ip)),

  listStudyPrograms: handle(() => studyProgramService.listStudyPrograms()),
  createStudyProgram: handle((req) => studyProgramService.createStudyProgram(
    req.user.id, validate(studyProgramBodySchema, req.body), req.ip,
  ), 201),
  updateStudyProgram: handle((req) => {
    const id = validateId(req.params.id);
    return studyProgramService.updateStudyProgram(req.user.id, id, validate(studyProgramBodySchema, req.body), req.ip);
  }),
  deleteStudyProgram: handle((req) => studyProgramService.deleteStudyProgram(req.user.id, validateId(req.params.id), req.ip)),

  listCourses: handle((req) => courseService.listCourses(validate(courseFilterSchema, req.query))),
  getCourse: handle((req) => courseService.getCourse(validateId(req.params.id))),
  createCourse: handle((req) => courseService.createCourse(req.user.id, validate(courseBodySchema, req.body), req.ip), 201),
  updateCourse: handle((req) => {
    const id = validateId(req.params.id);
    return courseService.updateCourse(req.user.id, id, validate(courseBodySchema, req.body), req.ip);
  }),
  deleteCourse: handle((req) => courseService.deleteCourse(req.user.id, validateId(req.params.id), req.ip)),
  assignLecturer: handle((req) => {
    const id = validateId(req.params.id);
    const { lecturerId } = validate(lecturerLinkSchema, req.body);
    return courseService.assignLecturer(req.user.id, id, lecturerId, req.ip);
  }, 201),
  unassignLecturer: handle((req) => courseService.unassignLecturer(
    req.user.id, validateId(req.params.id), validateId(req.params.lecturerId), req.ip,
  )),
};
