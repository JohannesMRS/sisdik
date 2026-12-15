const express = require('express');
const multer = require('multer');
const { authenticate, requireRole, requirePasswordChanged } = require('../../middlewares/authenticate');
const controller = require('./controller');
const { loadAdminScope, requireDepartmentAdmin } = require('./scope');

const router = express.Router();
// CSV import mahasiswa: satu file maksimal 1 MB, disimpan di memori saja.
const csvUpload = multer({ storage: multer.memoryStorage(), limits: { fileSize: 1024 * 1024, files: 1 } });
// Semua rute admin: wajib login, role admin, dan sudah mengganti password awal.
// loadAdminScope memasang req.adminScope (jurusan / prodi) untuk penyaringan di setiap service.
const adminGuard = [authenticate, requireRole('admin'), requirePasswordChanged, loadAdminScope];
// Aksi khusus admin jurusan: admin prodi → 403.
const deptGuard = [...adminGuard, requireDepartmentAdmin];

router.get('/admin/summary', ...adminGuard, controller.getSummary);
router.get('/admin/security-alerts', ...adminGuard, controller.listSecurityAlerts);
router.get('/admin/password-reset-requests', ...adminGuard, controller.listResetRequests);

router.get('/admin/students', ...adminGuard, controller.listStudents);
router.post('/admin/students', ...adminGuard, controller.createStudent);
router.post('/admin/students/import', ...adminGuard, controller.importStudents(csvUpload.single('file')));
router.get('/admin/students/:id', ...adminGuard, controller.getStudent);
router.put('/admin/students/:id', ...adminGuard, controller.updateStudent);
router.get('/admin/lecturers', ...adminGuard, controller.listLecturers);
router.post('/admin/lecturers', ...deptGuard, controller.createLecturer);
router.get('/admin/lecturers/:id', ...adminGuard, controller.getLecturer);
router.put('/admin/lecturers/:id', ...deptGuard, controller.updateLecturer);
router.post('/admin/users/:id/deactivate', ...adminGuard, controller.deactivateUser);
router.post('/admin/users/:id/activate', ...adminGuard, controller.activateUser);
router.post('/admin/users/:id/reset-password', ...adminGuard, controller.resetPassword);

router.get('/admin/academic-periods', ...adminGuard, controller.listPeriods);
router.post('/admin/academic-periods', ...deptGuard, controller.createPeriod);
router.put('/admin/academic-periods/:id', ...deptGuard, controller.updatePeriod);
router.post('/admin/academic-periods/:id/activate', ...deptGuard, controller.activatePeriod);
router.delete('/admin/academic-periods/:id', ...deptGuard, controller.deletePeriod);

router.get('/admin/class-groups', ...adminGuard, controller.listClassGroups);
router.post('/admin/class-groups', ...adminGuard, controller.createClassGroup);
router.get('/admin/class-groups/:id', ...adminGuard, controller.getClassGroup);
router.put('/admin/class-groups/:id', ...adminGuard, controller.updateClassGroup);
router.delete('/admin/class-groups/:id', ...adminGuard, controller.deleteClassGroup);
router.get('/admin/class-groups/:id/classes', ...adminGuard, controller.listGroupClasses);
router.post('/admin/class-groups/:id/classes', ...adminGuard, controller.openGroupClasses);
router.get('/admin/classes/:id', ...adminGuard, controller.getClass);
router.put('/admin/classes/:id/lecturers', ...adminGuard, controller.setClassLecturers);
router.post('/admin/classes/:id/members', ...adminGuard, controller.addClassMember);
router.delete('/admin/classes/:id/members/:studentId', ...adminGuard, controller.removeClassMember);
router.delete('/admin/classes/:id', ...adminGuard, controller.deleteClass);
router.post('/admin/class-groups/:id/status', ...adminGuard, controller.setClassGroupStatus);

router.get('/admin/admins', ...deptGuard, controller.listAdmins);
router.post('/admin/admins', ...deptGuard, controller.createAdmin);
router.put('/admin/admins/:id', ...deptGuard, controller.updateAdmin);
router.post('/admin/admins/:id/deactivate', ...deptGuard, controller.deactivateAdmin);
router.post('/admin/admins/:id/activate', ...deptGuard, controller.activateAdmin);
router.post('/admin/admins/:id/reset-password', ...deptGuard, controller.resetAdminPassword);

router.get('/admin/positions', ...adminGuard, controller.listPositions);
router.post('/admin/positions', ...deptGuard, controller.assignPosition);
router.post('/admin/positions/:id/end', ...deptGuard, controller.endPosition);

router.get('/admin/study-programs', ...adminGuard, controller.listStudyPrograms);
router.post('/admin/study-programs', ...deptGuard, controller.createStudyProgram);
router.put('/admin/study-programs/:id', ...deptGuard, controller.updateStudyProgram);
router.delete('/admin/study-programs/:id', ...deptGuard, controller.deleteStudyProgram);

router.get('/admin/courses', ...adminGuard, controller.listCourses);
router.post('/admin/courses', ...adminGuard, controller.createCourse);
router.get('/admin/courses/:id', ...adminGuard, controller.getCourse);
router.put('/admin/courses/:id', ...adminGuard, controller.updateCourse);
router.delete('/admin/courses/:id', ...adminGuard, controller.deleteCourse);

module.exports = router;
