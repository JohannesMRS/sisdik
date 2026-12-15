/**
 * Beranda ringkas (Fase 4A): satu permintaan untuk jadwal hari ini, pengumuman terbaru, dan agenda terdekat.
 * Daftar tugas dan IPK di Beranda tetap memakai endpoint lamanya.
 */
const { query } = require('../../config/db');
const { todaySchedule } = require('../schedules/service');
const { visibleAnnouncements, myAnnouncements } = require('../announcements/service');
const { upcomingEvents } = require('../calendar/service');

async function getHome(user) {
  const schedule = user.role === 'student' ? todaySchedule({ studentId: user.id })
    : user.role === 'lecturer' ? todaySchedule({ lecturerId: user.id }) : Promise.resolve([]);
  const announcements = user.role === 'admin' ? myAnnouncements(user, { limit: 5 }) : visibleAnnouncements(user, { limit: 5 });
  const [today, todayItems, latest, events] = await Promise.all([
    query("SELECT to_char(now() AT TIME ZONE 'Asia/Jakarta', 'YYYY-MM-DD') AS today"),
    schedule,
    announcements,
    upcomingEvents(4),
  ]);
  return { today: today.rows[0].today, todaySchedule: todayItems, announcements: latest.items, events };
}

module.exports = { getHome };
