const express = require('express');
const { authenticate, requireRole, requirePasswordChanged } = require('../../middlewares/authenticate');
const controller = require('./controller');

const router = express.Router();
const lecturerGuard = [authenticate, requireRole('lecturer'), requirePasswordChanged];

router.get('/lecturer/home/assignments', ...lecturerGuard, controller.getHomeAssignments);
router.get('/lecturer/courses', ...lecturerGuard, controller.getCourses);
router.get('/lecturer/courses/:courseId/assignments', ...lecturerGuard, controller.getCourseAssignments);
router.post('/lecturer/courses/:courseId/assignments', ...lecturerGuard, controller.createAssignment);
router.put('/lecturer/assignments/:assignmentId', ...lecturerGuard, controller.updateAssignment);
router.delete('/lecturer/assignments/:assignmentId', ...lecturerGuard, controller.deleteAssignment);
router.get('/lecturer/assignments/:assignmentId/submissions', ...lecturerGuard, controller.getSubmissions);
router.get('/lecturer/submissions/:submissionId/file', ...lecturerGuard, controller.downloadSubmission);

module.exports = router;
