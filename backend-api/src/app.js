const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const morgan = require('morgan');
const healthRoutes = require('../src/routes/health.routes');
const authRoutes = require('./modules/auth/routes');
const studentRoutes = require('./modules/students/routes');
const lecturerRoutes = require('./modules/lecturers/routes');
const adminRoutes = require('./modules/admin/routes');
const attendanceRoutes = require('./modules/attendance/routes');
const gradeRoutes = require('./modules/grades/routes');
const scheduleRoutes = require('./modules/schedules/routes');
const announcementRoutes = require('./modules/announcements/routes');
const calendarRoutes = require('./modules/calendar/routes');
const homeRoutes = require('./modules/home/routes');
const profileRoutes = require('./modules/profile/routes');
const { notFoundHandler, errorHandler } = require('../src/middlewares/errorHandler');

const app = express();

app.use(helmet());
// D-20: aplikasi mobile tidak butuh CORS, jadi default tertutup (tanpa header Access-Control-*).
app.use(cors({ origin: false }));
// D-20: batas body JSON/form 100 KB; upload file memakai multipart dengan batasnya sendiri.
app.use(express.json({ limit: '100kb' }));
app.use(express.urlencoded({ extended: false, limit: '100kb' }));

if (process.env.NODE_ENV !== 'test') {
  app.use(morgan('combined', {
    skip: (req) => req.path.includes('/password') || req.path.includes('/auth'),
  }));
}

app.use('/api/v1', healthRoutes);
app.use('/api/v1', authRoutes);
app.use('/api/v1', studentRoutes);
app.use('/api/v1', lecturerRoutes);
app.use('/api/v1', adminRoutes);
app.use('/api/v1', attendanceRoutes);
app.use('/api/v1', gradeRoutes);
app.use('/api/v1', scheduleRoutes);
app.use('/api/v1', announcementRoutes);
app.use('/api/v1', calendarRoutes);
app.use('/api/v1', homeRoutes);
app.use('/api/v1', profileRoutes);
app.use(notFoundHandler);
app.use(errorHandler);

module.exports = app;