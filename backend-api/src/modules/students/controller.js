const { assignmentParamsSchema, classParamsSchema, submissionBodySchema } = require('./schema');
const { decodeUploadFilename, contentDisposition } = require('../../utils/filename');
const service = require('./service');
const { publicError } = require('../../middlewares/authenticate');

function validate(schema, params) {
  const parsed = schema.safeParse(params);
  if (!parsed.success) {
    throw publicError(400, 'VALIDATION_ERROR', 'ID tidak valid.', parsed.error.issues.map((issue) => ({ field: issue.path.join('.'), message: issue.message })));
  }
}

async function getHomeAssignments(req, res, next) {
  try { res.json({ data: await service.getHomeAssignments(req.user.id, req.ip) }); }
  catch (error) { next(error); }
}
async function getClasses(req, res, next) {
  try { res.json({ data: await service.getClasses(req.user.id) }); }
  catch (error) { next(error); }
}
async function getClassDetail(req, res, next) {
  try {
    validate(classParamsSchema, req.params);
    res.json({ data: await service.getClassDetail(req.user.id, req.params.classId, req.ip) });
  } catch (error) { next(error); }
}
async function downloadAttachment(req, res, next) {
  try {
    validate(assignmentParamsSchema, req.params);
    const file = await service.downloadAttachment(req.user.id, req.params.assignmentId, req.ip);
    res.setHeader('Content-Type', file.mimeType);
    res.setHeader('Content-Disposition', contentDisposition(file.originalFilename));
    res.send(file.buffer);
  } catch (error) { next(error); }
}
async function getAssignmentDetail(req, res, next) {
  try {
    validate(assignmentParamsSchema, req.params);
    res.json({ data: await service.getAssignmentDetail(req.user.id, req.params.assignmentId, req.ip) });
  } catch (error) { next(error); }
}
async function getSubmissionHistory(req, res, next) {
  try {
    validate(assignmentParamsSchema, req.params);
    res.json({ data: await service.getSubmissionHistory(req.user.id, req.params.assignmentId, req.ip) });
  } catch (error) { next(error); }
}
async function uploadSubmission(req, res, next) {
  try {
    validate(assignmentParamsSchema, req.params);
    // Nama file UTF-8 dari multipart dibaca multer sebagai latin1; kembalikan ke UTF-8.
    if (req.file) req.file.originalname = decodeUploadFilename(req.file.originalname);
    const body = submissionBodySchema.safeParse(req.body ?? {});
    if (!body.success) {
      throw publicError(400, 'VALIDATION_ERROR', 'Data permintaan tidak valid.', body.error.issues.map((issue) => ({ field: issue.path.join('.'), message: issue.message })));
    }
    const data = await service.uploadSubmission(req.user.id, req.params.assignmentId, { answerText: body.data.answerText, file: req.file }, req.ip);
    res.status(201).json({ data });
  } catch (error) {
    if (error.code === 'LIMIT_FILE_SIZE') return next(publicError(413, 'FILE_TOO_LARGE', 'Ukuran file maksimal 10 MB.'));
    next(error);
  }
}

module.exports = {
  getHomeAssignments, getClasses, getClassDetail, getAssignmentDetail, downloadAttachment, getSubmissionHistory, uploadSubmission,
};
