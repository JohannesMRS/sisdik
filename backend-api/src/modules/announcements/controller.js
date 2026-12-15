const { validate, handle } = require('../attendance/controller');
const service = require('./service');
const { createSchema, updateSchema, pageSchema, idParamsSchema, classParamsSchema } = require('./schema');

const page = (req) => validate(pageSchema, req.query);
const annId = (req) => validate(idParamsSchema, req.params).id;

module.exports = {
  list: handle((req) => service.visibleAnnouncements(req.user, page(req))),
  mine: handle((req) => service.myAnnouncements(req.user, page(req))),
  forClass: handle((req) => service.announcementsForClass(req.user, validate(classParamsSchema, req.params).classId)),
  create: handle((req) => service.createAnnouncement(req.user, req.adminScope, validate(createSchema, req.body), req.ip), 201),
  update: handle((req) => service.updateAnnouncement(req.user, annId(req), validate(updateSchema, req.body), req.ip)),
  remove: handle((req) => service.deleteAnnouncement(req.user, req.adminScope, annId(req), req.ip)),
};
