#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "Pemakaian: $0 /path/ke/sisdik.dump" >&2
  exit 1
fi

BACKUP_FILE="$1"
RESTORE_DATABASE_URL="${RESTORE_DATABASE_URL:?RESTORE_DATABASE_URL wajib diatur untuk sisdik_restore_test}"

if [[ ! -f "$BACKUP_FILE" ]]; then
  echo "File backup tidak ditemukan: $BACKUP_FILE" >&2
  exit 1
fi

pg_restore --clean --if-exists --no-owner --no-privileges --dbname="$RESTORE_DATABASE_URL" "$BACKUP_FILE"
psql "$RESTORE_DATABASE_URL" -Atc "SELECT 'users=' || count(*) FROM users UNION ALL SELECT 'courses=' || count(*) FROM courses UNION ALL SELECT 'assignments=' || count(*) FROM assignments UNION ALL SELECT 'submissions=' || count(*) FROM submissions UNION ALL SELECT 'biometric_credentials=' || count(*) FROM biometric_credentials;"
