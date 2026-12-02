const express = require('express');
const { authenticate, requireRole, requirePasswordChanged } = require('../../middlewares/authenticate');
const controller = require('./controller');

const router = express.Router();
// Semua rute admin: wajib login, role admin, dan sudah mengganti password awal.
const adminGuard = [authenticate, requireRole('admin'), requirePasswordChanged];

router.get('/admin/summary', ...adminGuard, controller.getSummary);
router.get('/admin/password-reset-requests', ...adminGuard, controller.listResetRequests);

router.get('/admin/students', ...adminGuard, controller.listStudents);
router.post('/admin/students', ...adminGuard, controller.createStudent);
router.get('/admin/students/:id', ...adminGuard, controller.getStudent);
router.put('/admin/students/:id', ...adminGuard, controller.updateStudent);
router.get('/admin/students/:id/semesters/:semester/course-options', ...adminGuard, controller.getCourseOptions);
router.put('/admin/students/:id/semesters/:semester/courses', ...adminGuard, controller.setSemesterCourses);
router.get('/admin/lecturers', ...adminGuard, controller.listLecturers);
router.post('/admin/lecturers', ...adminGuard, controller.createLecturer);
router.get('/admin/lecturers/:id', ...adminGuard, controller.getLecturer);
router.put('/admin/lecturers/:id', ...adminGuard, controller.updateLecturer);
router.post('/admin/users/:id/deactivate', ...adminGuard, controller.deactivateUser);
router.post('/admin/users/:id/activate', ...adminGuard, controller.activateUser);
router.post('/admin/users/:id/reset-password', ...adminGuard, controller.resetPassword);

router.get('/admin/study-programs', ...adminGuard, controller.listStudyPrograms);
router.post('/admin/study-programs', ...adminGuard, controller.createStudyProgram);
router.put('/admin/study-programs/:id', ...adminGuard, controller.updateStudyProgram);
router.delete('/admin/study-programs/:id', ...adminGuard, controller.deleteStudyProgram);

router.get('/admin/courses', ...adminGuard, controller.listCourses);
router.post('/admin/courses', ...adminGuard, controller.createCourse);
router.get('/admin/courses/:id', ...adminGuard, controller.getCourse);
router.put('/admin/courses/:id', ...adminGuard, controller.updateCourse);
router.delete('/admin/courses/:id', ...adminGuard, controller.deleteCourse);
router.post('/admin/courses/:id/lecturers', ...adminGuard, controller.assignLecturer);
router.delete('/admin/courses/:id/lecturers/:lecturerId', ...adminGuard, controller.unassignLecturer);

module.exports = router;
