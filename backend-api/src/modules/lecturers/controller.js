const { publicError } = require('../../middlewares/authenticate');
const { contentDisposition, decodeUploadFilename } = require('../../utils/filename');
const service = require('./service');
const { studentParamsSchema, gradeBodySchema, meetingUrlSchema, classParamsSchema, assignmentParamsSchema, submissionParamsSchema, assignmentBodySchema } = require('./schema');

function validate(schema, value) {
  const parsed = schema.safeParse(value);
  if (!parsed.success) {
    throw publicError(400, 'VALIDATION_ERROR', 'Data permintaan tidak valid.', parsed.error.issues.map((issue) => ({ field: issue.path.join('.'), message: issue.message })));
  }
  return parsed.data;
}

/** Bungkus handler async: hasil → { data } dengan status, error → next(). */
const handle = (fn, status = 200) => async (req, res, next) => {
  try { res.status(status).json({ data: await fn(req) }); }
  catch (error) { next(error); }
};

function sendFile(res, file) {
  res.setHeader('Content-Type', file.mimeType);
  res.setHeader('Content-Disposition', contentDisposition(file.originalFilename));
  res.send(file.buffer);
}

const assignmentId = (req) => validate(assignmentParamsSchema, req.params).assignmentId;

module.exports = {
  getHomeAssignments: handle((req) => service.getHomeAssignments(req.user.id)),
  getClasses: handle((req) => service.getClasses(req.user.id)),
  getStudentSubmission: handle((req) => {
    const { assignmentId: aId, studentId } = validate(studentParamsSchema, req.params);
    return service.getStudentSubmission(req.user.id, aId, studentId, req.ip);
  }),
  saveGrade: handle((req) => {
    const { assignmentId: aId, studentId } = validate(studentParamsSchema, req.params);
    return service.saveGrade(req.user.id, aId, studentId, validate(gradeBodySchema, req.body), req.ip);
  }),
  setMeetingUrl: handle((req) => {
    const { classId } = validate(classParamsSchema, req.params);
    return service.setMeetingUrl(req.user.id, classId, validate(meetingUrlSchema, req.body).meetingUrl, req.ip);
  }),
  getClass: handle((req) => service.getClass(req.user.id, validate(classParamsSchema, req.params).classId, req.ip)),
  createAssignment: handle((req) => {
    const { classId } = validate(classParamsSchema, req.params);
    return service.createAssignment(req.user.id, classId, validate(assignmentBodySchema, req.body), req.ip);
  }, 201),
  updateAssignment: handle((req) => {
    const id = assignmentId(req);
    return service.updateAssignment(req.user.id, id, validate(assignmentBodySchema, req.body), req.ip);
  }),
  deleteAssignment: handle((req) => service.deleteAssignment(req.user.id, assignmentId(req), req.ip)),
  /** Upload lampiran lewat multer; batas ukuran → 413. */
  uploadAttachment: (upload) => (req, res, next) => upload(req, res, async (uploadError) => {
    try {
      if (uploadError?.code === 'LIMIT_FILE_SIZE') throw publicError(413, 'FILE_TOO_LARGE', 'Ukuran file maksimal 10 MB.');
      if (uploadError) throw uploadError;
      // Nama file UTF-8 dari multipart dibaca multer sebagai latin1; kembalikan ke UTF-8.
      if (req.file) req.file.originalname = decodeUploadFilename(req.file.originalname);
      res.json({ data: await service.uploadAttachment(req.user.id, assignmentId(req), req.file, req.ip) });
    } catch (error) { next(error); }
  }),
  removeAttachment: async (req, res, next) => {
    try {
      await service.removeAttachment(req.user.id, assignmentId(req), req.ip);
      res.status(204).end();
    } catch (error) { next(error); }
  },
  downloadAttachment: async (req, res, next) => {
    try { sendFile(res, await service.downloadAttachment(req.user.id, assignmentId(req), req.ip)); }
    catch (error) { next(error); }
  },
  getSubmissions: handle((req) => service.getSubmissions(req.user.id, assignmentId(req), req.ip)),
  downloadSubmission: async (req, res, next) => {
    try {
      const { submissionId } = validate(submissionParamsSchema, req.params);
      sendFile(res, await service.downloadSubmission(req.user.id, submissionId, req.ip));
    } catch (error) { next(error); }
  },
  getAdvisees: handle((req) => service.getAdvisees(req.user.id)),
};
