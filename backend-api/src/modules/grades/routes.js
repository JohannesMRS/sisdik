const express = require('express');
const multer = require('multer');
const { authenticate, requireRole, requirePasswordChanged } = require('../../middlewares/authenticate');
const controller = require('./controller');
const { loadAdminScope } = require('../admin/scope');

const router = express.Router();
const studentGuard = [authenticate, requireRole('student'), requirePasswordChanged];
const lecturerGuard = [authenticate, requireRole('lecturer'), requirePasswordChanged];
const adminGuard = [authenticate, requireRole('admin'), requirePasswordChanged, loadAdminScope];
const csvUpload = multer({ storage: multer.memoryStorage(), limits: { fileSize: 1024 * 1024, files: 1 } });

router.get('/student/transcript', ...studentGuard, controller.getTranscript);

// Nilai akhir kelas (dosen pengampu). `submit` sebelum `:studentId` agar tidak tertangkap sebagai ID.
router.get('/lecturer/classes/:classId/final-grades', ...lecturerGuard, controller.getFinalGrades);
router.post('/lecturer/classes/:classId/final-grades/submit', ...lecturerGuard, controller.submitFinalGrades);
router.put('/lecturer/classes/:classId/final-grades/:studentId', ...lecturerGuard, controller.saveFinalGrade);
router.post('/lecturer/classes/:classId/final-grades/:studentId/revisions', ...lecturerGuard, controller.requestRevision);

// Pengesahan Kaprodi (dosen dengan jabatan kaprodi aktif; dicek di service).
router.get('/lecturer/grade-approvals', ...lecturerGuard, controller.listApprovals);
router.get('/lecturer/grade-approvals/batches/:batchId', ...lecturerGuard, controller.getBatch);
router.post('/lecturer/grade-approvals/batches/:batchId/approve', ...lecturerGuard, controller.approveBatch);
router.post('/lecturer/grade-approvals/batches/:batchId/return', ...lecturerGuard, controller.returnBatch);
router.post('/lecturer/grade-approvals/revisions/:revisionId/approve', ...lecturerGuard, controller.approveRevision);
router.post('/lecturer/grade-approvals/revisions/:revisionId/reject', ...lecturerGuard, controller.rejectRevision);

// Import riwayat nilai lama (admin jurusan / admin prodi untuk prodinya).
router.post('/admin/grade-imports', ...adminGuard, controller.importGrades(csvUpload.single('file')));
router.get('/admin/grade-imports', ...adminGuard, controller.listImports);
router.delete('/admin/grade-imports/:id', ...adminGuard, controller.deleteImport);

module.exports = router;
