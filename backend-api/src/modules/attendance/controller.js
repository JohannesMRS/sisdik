const { publicError } = require('../../middlewares/authenticate');
const service = require('./service');
const {
  classParamsSchema, sessionParamsSchema, sessionStudentParamsSchema, openSessionSchema, statusSchema, checkInSchema,
} = require('./schema');

function validate(schema, value) {
  const parsed = schema.safeParse(value ?? {});
  if (!parsed.success) {
    throw publicError(400, 'VALIDATION_ERROR', 'Data permintaan tidak valid.', parsed.error.issues.map((issue) => ({ field: issue.path.join('.'), message: issue.message })));
  }
  return parsed.data;
}

const handle = (fn, status = 200) => async (req, res, next) => {
  try { res.status(status).json({ data: await fn(req) }); }
  catch (error) { next(error); }
};

const classId = (req) => validate(classParamsSchema, req.params).classId;
const sessionId = (req) => validate(sessionParamsSchema, req.params).sessionId;

module.exports = {
  validate,
  handle,
  openSession: handle((req) => service.openSession(req.user.id, classId(req), validate(openSessionSchema, req.body), req.ip), 201),
  listSessions: handle((req) => service.listSessions(req.user.id, classId(req), req.ip)),
  getSession: handle((req) => service.getSession(req.user.id, sessionId(req), req.ip)),
  closeSession: handle((req) => service.closeSession(req.user.id, sessionId(req), req.ip)),
  deleteSession: handle((req) => service.deleteSession(req.user.id, sessionId(req), req.ip)),
  setStatus: handle((req) => {
    const params = validate(sessionStudentParamsSchema, req.params);
    return service.setStatus(req.user.id, params.sessionId, params.studentId, validate(statusSchema, req.body).status, req.ip);
  }),
  getRecap: handle((req) => service.getRecap(req.user.id, classId(req), req.ip)),
  checkIn: handle((req) => {
    const body = validate(checkInSchema, req.body);
    return service.checkIn(req.user.id, sessionId(req), {
      code: body.code,
      challengeId: body.challengeId,
      selfie: req.files?.selfie?.[0]?.buffer,
      selfieTurn: req.files?.selfieTurn?.[0]?.buffer,
    }, req.ip);
  }, 201),
  getStudentAttendance: handle((req) => service.getStudentAttendance(req.user.id, classId(req), req.ip)),
};
