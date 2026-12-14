const { handle } = require('../attendance/controller');
const studentService = require('./student.service');

module.exports = {
  getTranscript: handle((req) => studentService.getTranscript(req.user.id)),
};
