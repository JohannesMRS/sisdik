const { publicError } = require('../../middlewares/authenticate');
const service = require('./service');
const { uuidParamsSchema, assignmentParamsSchema, submissionParamsSchema, assignmentBodySchema } = require('./schema');

function validate(schema, value) {
  const parsed = schema.safeParse(value);
  if (!parsed.success) {
    throw publicError(400, 'VALIDATION_ERROR', 'Data permintaan tidak valid.', parsed.error.issues.map((issue) => ({ field: issue.path.join('.'), message: issue.message })));
  }
  return parsed.data;
}

async function getHomeAssignments(req, res, next) {
  try { res.json({ data: await service.getHomeAssignments(req.user.id) }); }
  catch (error) { next(error); }
}

async function getCourses(req, res, next) {
  try { res.json({ data: await service.getCourses(req.user.id) }); }
  catch (error) { next(error); }
}

async function getCourseAssignments(req, res, next) {
  try {
    const params = validate(uuidParamsSchema, req.params);
    res.json({ data: await service.getCourseAssignments(req.user.id, params.courseId, req.ip) });
  } catch (error) { next(error); }
}

async function createAssignment(req, res, next) {
  try {
    const params = validate(uuidParamsSchema, req.params);
    const body = validate(assignmentBodySchema, req.body);
    res.status(201).json({ data: await service.createAssignment(req.user.id, params.courseId, body, req.ip) });
  } catch (error) { next(error); }
}

async function updateAssignment(req, res, next) {
  try {
    const params = validate(assignmentParamsSchema, req.params);
    const body = validate(assignmentBodySchema, req.body);
    res.json({ data: await service.updateAssignment(req.user.id, params.assignmentId, body, req.ip) });
  } catch (error) { next(error); }
}

async function deleteAssignment(req, res, next) {
  try {
    const params = validate(assignmentParamsSchema, req.params);
    res.json({ data: await service.deleteAssignment(req.user.id, params.assignmentId, req.ip) });
  } catch (error) { next(error); }
}

async function getSubmissions(req, res, next) {
  try {
    const params = validate(assignmentParamsSchema, req.params);
    res.json({ data: await service.getSubmissions(req.user.id, params.assignmentId, req.ip) });
  } catch (error) { next(error); }
}

async function downloadSubmission(req, res, next) {
  try {
    const params = validate(submissionParamsSchema, req.params);
    const file = await service.downloadSubmission(req.user.id, params.submissionId, req.ip);
    const safeFilename = file.originalFilename.replace(/[\r\n"]/g, '_');
    res.setHeader('Content-Type', file.mimeType);
    res.setHeader('Content-Disposition', `attachment; filename="${safeFilename}"`);
    res.send(file.buffer);
  } catch (error) { next(error); }
}

module.exports = {
  getHomeAssignments,
  getCourses,
  getCourseAssignments,
  createAssignment,
  updateAssignment,
  deleteAssignment,
  getSubmissions,
  downloadSubmission,
};
