require('dotenv').config({ path: require('path').resolve(__dirname, '../.env') });
const fs = require('fs');
const path = require('path');
const { Pool } = require('pg');

async function main() {
  if (!process.env.DATABASE_URL) {
    throw new Error('DATABASE_URL wajib diisi pada backend-api/.env');
  }

  const seedPath = path.resolve(__dirname, '../db/seeds/demo.sql');
  const seedSql = fs.readFileSync(seedPath, 'utf8');
  const pool = new Pool({ connectionString: process.env.DATABASE_URL });

  try {
    await pool.query(seedSql);
    console.log('Seed demo berhasil dijalankan.');
  } finally {
    await pool.end();
  }
}

main().catch((error) => {
  console.error(error.message);
  process.exit(1);
});
