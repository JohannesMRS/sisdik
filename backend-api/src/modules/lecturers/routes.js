const express = require('express');
const multer = require('multer');
const { authenticate, requireRole, requirePasswordChanged } = require('../../middlewares/authenticate');
const { MAX_FILE_BYTES } = require('../../utils/fileValidation');
const controller = require('./controller');

const router = express.Router();
const lecturerGuard = [authenticate, requireRole('lecturer'), requirePasswordChanged];
const upload = multer({ storage: multer.memoryStorage(), limits: { fileSize: MAX_FILE_BYTES } });

router.get('/lecturer/home/assignments', ...lecturerGuard, controller.getHomeAssignments);
router.get('/lecturer/classes', ...lecturerGuard, controller.getClasses);
router.get('/lecturer/classes/:classId', ...lecturerGuard, controller.getClass);
router.put('/lecturer/classes/:classId/meeting-url', ...lecturerGuard, controller.setMeetingUrl);
router.post('/lecturer/classes/:classId/assignments', ...lecturerGuard, controller.createAssignment);
router.put('/lecturer/assignments/:assignmentId', ...lecturerGuard, controller.updateAssignment);
router.delete('/lecturer/assignments/:assignmentId', ...lecturerGuard, controller.deleteAssignment);
router.put('/lecturer/assignments/:assignmentId/attachment', ...lecturerGuard, controller.uploadAttachment(upload.single('file')));
router.delete('/lecturer/assignments/:assignmentId/attachment', ...lecturerGuard, controller.removeAttachment);
router.get('/lecturer/assignments/:assignmentId/attachment', ...lecturerGuard, controller.downloadAttachment);
router.get('/lecturer/assignments/:assignmentId/submissions', ...lecturerGuard, controller.getSubmissions);
router.get('/lecturer/assignments/:assignmentId/students/:studentId', ...lecturerGuard, controller.getStudentSubmission);
router.put('/lecturer/assignments/:assignmentId/students/:studentId/grade', ...lecturerGuard, controller.saveGrade);
router.get('/lecturer/submissions/:submissionId/file', ...lecturerGuard, controller.downloadSubmission);
router.get('/lecturer/advisees', ...lecturerGuard, controller.getAdvisees);

module.exports = router;
