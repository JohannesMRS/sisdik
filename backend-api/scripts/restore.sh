#!/usr/bin/env bash
# Uji restore backup ke database KHUSUS UJI (default sisdik_restore_test), lalu bandingkan jumlah baris
# dengan database sumber. Database utama tidak pernah ditimpa.
# Pemakaian: scripts/restore.sh /path/ke/sisdik-YYYYMMDD-HHMMSS.dump
set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "Pemakaian: $0 /path/ke/sisdik.dump" >&2
  exit 1
fi
BACKUP_FILE="$1"
if [[ ! -f "$BACKUP_FILE" ]]; then
  echo "File backup tidak ditemukan: $BACKUP_FILE" >&2
  exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
BACKEND_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
if [[ -z "${DATABASE_URL:-}" && -f "$BACKEND_DIR/.env" ]]; then
  set -a; . "$BACKEND_DIR/.env"; set +a
fi
# Default: server yang sama dengan DATABASE_URL, nama database diganti sisdik_restore_test.
RESTORE_DATABASE_URL="${RESTORE_DATABASE_URL:-${DATABASE_URL%/*}/sisdik_restore_test}"
RESTORE_DB_NAME="${RESTORE_DATABASE_URL##*/}"
RESTORE_DB_NAME="${RESTORE_DB_NAME%%\?*}"

# Pengaman: pg_restore --clean menghapus objek lama, jadi hanya boleh ke database *_restore_test.
if [[ "$RESTORE_DB_NAME" != *_restore_test ]]; then
  echo "Ditolak: restore hanya boleh ke database berakhiran _restore_test (sekarang: $RESTORE_DB_NAME)." >&2
  exit 1
fi

pg_restore --clean --if-exists --no-owner --no-privileges --dbname="$RESTORE_DATABASE_URL" "$BACKUP_FILE"

COUNT_SQL="SELECT 'users', count(*) FROM users
UNION ALL SELECT 'courses', count(*) FROM courses
UNION ALL SELECT 'classes', count(*) FROM classes
UNION ALL SELECT 'class_lecturers', count(*) FROM class_lecturers
UNION ALL SELECT 'class_members', count(*) FROM class_members
UNION ALL SELECT 'assignments', count(*) FROM assignments
UNION ALL SELECT 'assignment_grades', count(*) FROM assignment_grades
UNION ALL SELECT 'assignment_submissions', count(*) FROM assignment_submissions
UNION ALL SELECT 'attendance_sessions', count(*) FROM attendance_sessions
UNION ALL SELECT 'attendance_records', count(*) FROM attendance_records
UNION ALL SELECT 'grade_batches', count(*) FROM grade_batches
UNION ALL SELECT 'course_grades', count(*) FROM course_grades
UNION ALL SELECT 'grade_revisions', count(*) FROM grade_revisions
UNION ALL SELECT 'class_schedules', count(*) FROM class_schedules
UNION ALL SELECT 'announcements', count(*) FROM announcements
UNION ALL SELECT 'academic_events', count(*) FROM academic_events
UNION ALL SELECT 'biometric_credentials', count(*) FROM biometric_credentials
UNION ALL SELECT 'face_credentials', count(*) FROM face_credentials
UNION ALL SELECT 'audit_logs', count(*) FROM audit_logs"

printf '%-24s %10s\n' "tabel" "restore"
psql "$RESTORE_DATABASE_URL" -AtF ' ' -c "$COUNT_SQL" | while read -r table count; do
  printf '%-24s %10s\n' "$table" "$count"
done
echo "Restore ke $RESTORE_DB_NAME selesai. Bandingkan dengan sumber (bisa berbeda bila ada aktivitas setelah backup):"
psql "$DATABASE_URL" -AtF ' ' -c "$COUNT_SQL" | while read -r table count; do
  printf '%-24s %10s\n' "$table" "$count"
done
