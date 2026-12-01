#!/usr/bin/env bash
# Backup database SISDIK (pg_dump format custom) + folder uploads (D-18).
# Pemakaian: scripts/backup.sh   (aman dipanggil dari cron; DATABASE_URL dibaca dari .env bila belum diset)
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
BACKEND_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

if [[ -z "${DATABASE_URL:-}" && -f "$BACKEND_DIR/.env" ]]; then
  set -a; . "$BACKEND_DIR/.env"; set +a
fi
DATABASE_URL="${DATABASE_URL:?DATABASE_URL wajib diatur (atau isi backend-api/.env)}"
# Default di partisi berbeda dari data PostgreSQL (/var/lib/postgresql), di luar repo.
BACKUP_DIR="${BACKUP_DIR:-/mnt/data/Polmed/mobiledev/database_backup}"
TIMESTAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP_FILE="$BACKUP_DIR/sisdik-$TIMESTAMP.dump"

mkdir -p "$BACKUP_DIR"
pg_dump --format=custom --no-owner --no-privileges --dbname="$DATABASE_URL" --file="$BACKUP_FILE"
if [[ -d "$BACKEND_DIR/uploads" ]]; then
  tar -czf "$BACKUP_DIR/uploads-$TIMESTAMP.tar.gz" -C "$BACKEND_DIR" uploads
fi
printf '[%s] Backup database: %s\n' "$(date -Iseconds)" "$BACKUP_FILE"
