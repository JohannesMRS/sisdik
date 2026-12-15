/**
 * Kalender akademik tingkat jurusan (Fase 4A). Semua peran membaca; hanya admin jurusan yang menulis.
 * Tanggal dikirim sebagai teks YYYY-MM-DD agar tidak bergeser zona waktu.
 */
const { query } = require('../../config/db');
const { withTransaction, adminAudit, notFound } = require('../admin/helpers');

const TODAY = "(now() AT TIME ZONE 'Asia/Jakarta')::date";
const SELECT = `
  SELECT id, academic_period_id, title, kind, description,
         to_char(starts_on, 'YYYY-MM-DD') AS starts_on, to_char(ends_on, 'YYYY-MM-DD') AS ends_on
  FROM academic_events`;

const toEvent = (row) => ({
  id: row.id, periodId: row.academic_period_id, title: row.title, kind: row.kind,
  startsOn: row.starts_on, endsOn: row.ends_on, description: row.description,
});

/** Agenda satu periode (default: periode aktif), urut tanggal mulai. */
async function listEvents({ periodId = null } = {}) {
  const result = await query(
    `${SELECT} WHERE academic_period_id = COALESCE($1::uuid, (SELECT id FROM academic_periods WHERE is_active LIMIT 1))
     ORDER BY starts_on, ends_on, title`, [periodId],
  );
  return result.rows.map(toEvent);
}

/** Agenda yang sedang berlangsung atau akan datang (WIB). */
async function upcomingEvents(limit = 4) {
  const result = await query(`${SELECT} WHERE ends_on >= ${TODAY} ORDER BY starts_on, ends_on, title LIMIT $1`, [limit]);
  return result.rows.map(toEvent);
}

async function getOne(run, id) {
  const row = (await run(`${SELECT} WHERE id = $1`, [id])).rows[0];
  if (!row) throw notFound();
  return toEvent(row);
}

async function assertPeriod(client, periodId) {
  if (!(await client.query('SELECT 1 FROM academic_periods WHERE id = $1', [periodId])).rows[0]) throw notFound();
}

const VALUES = (body) => [body.periodId, body.title, body.kind, body.startsOn, body.endsOn, body.description];

async function createEvent(scope, body, ipAddress) {
  return withTransaction(async (client) => {
    await assertPeriod(client, body.periodId);
    const id = (await client.query(
      `INSERT INTO academic_events (academic_period_id, title, kind, starts_on, ends_on, description, created_by)
       VALUES ($1, $2, $3, $4, $5, $6, $7) RETURNING id`, [...VALUES(body), scope.adminId],
    )).rows[0].id;
    await adminAudit(client, { adminId: scope.adminId, action: 'ACADEMIC_EVENT_CREATED', entityType: 'academic_event', entityId: id, ipAddress });
    return getOne((sql, params) => client.query(sql, params), id);
  });
}

async function updateEvent(scope, id, body, ipAddress) {
  return withTransaction(async (client) => {
    await assertPeriod(client, body.periodId);
    const result = await client.query(
      `UPDATE academic_events SET academic_period_id = $1, title = $2, kind = $3, starts_on = $4, ends_on = $5, description = $6,
         updated_at = now() WHERE id = $7`, [...VALUES(body), id],
    );
    if (!result.rowCount) throw notFound();
    await adminAudit(client, { adminId: scope.adminId, action: 'ACADEMIC_EVENT_UPDATED', entityType: 'academic_event', entityId: id, ipAddress });
    return getOne((sql, params) => client.query(sql, params), id);
  });
}

async function deleteEvent(scope, id, ipAddress) {
  return withTransaction(async (client) => {
    const result = await client.query('DELETE FROM academic_events WHERE id = $1', [id]);
    if (!result.rowCount) throw notFound();
    await adminAudit(client, { adminId: scope.adminId, action: 'ACADEMIC_EVENT_DELETED', entityType: 'academic_event', entityId: id, ipAddress });
    return { id };
  });
}

module.exports = { listEvents, upcomingEvents, createEvent, updateEvent, deleteEvent };
