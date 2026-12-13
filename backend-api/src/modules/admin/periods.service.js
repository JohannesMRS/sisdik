/**
 * Periode akademik (mis. 2026/2027 Ganjil). Hanya satu yang aktif; semester mahasiswa dihitung dari periode aktif.
 */
const { query } = require('../../config/db');
const { publicError } = require('../../middlewares/authenticate');
const { withTransaction, mapUniqueViolation, adminAudit, notFound } = require('./helpers');
const { periodLabel } = require('../../utils/semester');

// Tanggal sebagai teks YYYY-MM-DD agar tidak bergeser zona waktu.
const PERIOD_COLUMNS = `id, start_year, term, is_active,
  to_char(starts_on, 'YYYY-MM-DD') AS starts_on, to_char(ends_on, 'YYYY-MM-DD') AS ends_on`;
const EXISTS = ['PERIOD_EXISTS', 'Periode akademik ini sudah ada.'];
const activeLocked = () => publicError(409, 'PERIOD_ACTIVE_LOCKED', 'Periode yang sedang aktif tidak bisa dihapus atau diubah tahun/semesternya.');

function toPeriod(row) {
  const period = { id: row.id, startYear: row.start_year, term: row.term };
  return { ...period, label: periodLabel(period), startsOn: row.starts_on, endsOn: row.ends_on, isActive: row.is_active };
}

async function listPeriods() {
  const result = await query(`SELECT ${PERIOD_COLUMNS} FROM academic_periods ORDER BY start_year DESC, term DESC`);
  return result.rows.map(toPeriod);
}

async function createPeriod({ adminId }, { startYear, term, startsOn, endsOn }, ipAddress) {
  return withTransaction(async (client) => {
    const result = await client.query(
      `INSERT INTO academic_periods (start_year, term, starts_on, ends_on) VALUES ($1, $2, $3, $4) RETURNING ${PERIOD_COLUMNS}`,
      [startYear, term, startsOn, endsOn],
    ).catch((error) => mapUniqueViolation(error, ...EXISTS));
    const period = toPeriod(result.rows[0]);
    await adminAudit(client, { adminId, action: 'ADMIN_PERIOD_CREATED', entityType: 'academic_period', entityId: period.id, ipAddress, metadata: { label: period.label } });
    return period;
  });
}

async function lockPeriod(client, id) {
  const result = await client.query('SELECT start_year, term, is_active FROM academic_periods WHERE id = $1 FOR UPDATE', [id]);
  if (!result.rows[0]) throw notFound();
  return result.rows[0];
}

async function updatePeriod({ adminId }, id, { startYear, term, startsOn, endsOn }, ipAddress) {
  return withTransaction(async (client) => {
    const current = await lockPeriod(client, id);
    if (current.is_active && (current.start_year !== startYear || current.term !== term)) throw activeLocked();
    const result = await client.query(
      `UPDATE academic_periods SET start_year = $2, term = $3, starts_on = $4, ends_on = $5 WHERE id = $1 RETURNING ${PERIOD_COLUMNS}`,
      [id, startYear, term, startsOn, endsOn],
    ).catch((error) => mapUniqueViolation(error, ...EXISTS));
    const period = toPeriod(result.rows[0]);
    await adminAudit(client, { adminId, action: 'ADMIN_PERIOD_UPDATED', entityType: 'academic_period', entityId: id, ipAddress, metadata: { label: period.label } });
    return period;
  });
}

async function activatePeriod({ adminId }, id, ipAddress) {
  return withTransaction(async (client) => {
    // Kunci semua baris agar dua aktivasi bersamaan tidak menghasilkan nol/dua periode aktif.
    await client.query('SELECT id FROM academic_periods FOR UPDATE');
    await lockPeriod(client, id);
    await client.query('UPDATE academic_periods SET is_active = false WHERE is_active AND id <> $1', [id]);
    const result = await client.query(`UPDATE academic_periods SET is_active = true WHERE id = $1 RETURNING ${PERIOD_COLUMNS}`, [id]);
    const period = toPeriod(result.rows[0]);
    await adminAudit(client, { adminId, action: 'ADMIN_PERIOD_ACTIVATED', entityType: 'academic_period', entityId: id, ipAddress, metadata: { label: period.label } });
    return period;
  });
}

async function deletePeriod({ adminId }, id, ipAddress) {
  return withTransaction(async (client) => {
    const current = await lockPeriod(client, id);
    if (current.is_active) throw activeLocked();
    await client.query('DELETE FROM academic_periods WHERE id = $1', [id]);
    await adminAudit(client, {
      adminId, action: 'ADMIN_PERIOD_DELETED', entityType: 'academic_period', entityId: id, ipAddress,
      metadata: { label: periodLabel({ startYear: current.start_year, term: current.term }) },
    });
    return null;
  });
}

module.exports = { listPeriods, createPeriod, updatePeriod, activatePeriod, deletePeriod };
