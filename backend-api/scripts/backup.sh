#!/usr/bin/env bash
set -euo pipefail

DATABASE_URL="${DATABASE_URL:?DATABASE_URL wajib diatur}"
BACKUP_DIR="${BACKUP_DIR:-$HOME/sisdik-backups}"
TIMESTAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP_FILE="$BACKUP_DIR/sisdik-$TIMESTAMP.dump"

mkdir -p "$BACKUP_DIR"
pg_dump --format=custom --no-owner --no-privileges --dbname="$DATABASE_URL" --file="$BACKUP_FILE"
if [[ -d "$(dirname "$0")/../uploads" ]]; then
  tar -czf "$BACKUP_DIR/uploads-$TIMESTAMP.tar.gz" -C "$(dirname "$0")/.." uploads
fi
printf 'Backup database: %s\n' "$BACKUP_FILE"
