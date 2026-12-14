const { academicRecord } = require('./academic-record');

/** Transkrip milik mahasiswa yang login (identitas dari JWT, tanpa parameter ID). */
const getTranscript = (studentId) => academicRecord(studentId);

module.exports = { getTranscript };
