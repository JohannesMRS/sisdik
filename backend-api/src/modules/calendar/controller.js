const { validate, handle } = require('../attendance/controller');
const service = require('./service');
const { eventSchema, listSchema, idParamsSchema } = require('./schema');

const eventId = (req) => validate(idParamsSchema, req.params).id;

module.exports = {
  list: handle((req) => service.listEvents(validate(listSchema, req.query))),
  create: handle((req) => service.createEvent(req.adminScope, validate(eventSchema, req.body), req.ip), 201),
  update: handle((req) => service.updateEvent(req.adminScope, eventId(req), validate(eventSchema, req.body), req.ip)),
  remove: handle((req) => service.deleteEvent(req.adminScope, eventId(req), req.ip)),
};
