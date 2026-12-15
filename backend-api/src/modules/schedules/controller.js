const { validate, handle } = require('../attendance/controller');
const service = require('./service');
const { classParamsSchema, scheduleParamsSchema, scheduleSchema } = require('./schema');

const classId = (req) => validate(classParamsSchema, req.params).id;
const slotParams = (req) => validate(scheduleParamsSchema, req.params);

module.exports = {
  listSchedules: handle((req) => service.listSchedules(req.adminScope, classId(req))),
  createSchedule: handle((req) => service.createSchedule(req.adminScope, classId(req), validate(scheduleSchema, req.body), req.ip), 201),
  updateSchedule: handle((req) => {
    const params = slotParams(req);
    return service.updateSchedule(req.adminScope, params.id, params.scheduleId, validate(scheduleSchema, req.body), req.ip);
  }),
  deleteSchedule: handle((req) => {
    const params = slotParams(req);
    return service.deleteSchedule(req.adminScope, params.id, params.scheduleId, req.ip);
  }),
  weeklySchedule: handle((req) => service.weeklySchedule(req.user.id)),
};
