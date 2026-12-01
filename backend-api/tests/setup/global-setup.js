/**
 * Jalankan migrasi ke database uji sebelum seluruh test, sehingga `npm test`
 * bisa berjalan dari database kosong. Hanya untuk database *_test.
 */
const path = require('path');
const { execFileSync } = require('child_process');
const { testDatabaseUrl, assertTestDatabase } = require('../helpers/test-db');

module.exports = async () => {
  const url = testDatabaseUrl();
  const databaseName = assertTestDatabase(url);
  const backendDir = path.resolve(__dirname, '../..');
  // Variabel khusus agar node-pg-migrate tidak mungkin memakai DATABASE_URL utama dari .env.
  execFileSync(
    path.join(backendDir, 'node_modules/.bin/node-pg-migrate'),
    ['up', '--migrations-dir', 'db/migrations', '--migration-file-language', 'sql',
      '--database-url-var', 'SISDIK_TEST_MIGRATE_URL'],
    { cwd: backendDir, env: { ...process.env, SISDIK_TEST_MIGRATE_URL: url }, stdio: 'pipe' },
  );
  process.stdout.write(`\nMigrasi database uji "${databaseName}" siap.\n`);
};
