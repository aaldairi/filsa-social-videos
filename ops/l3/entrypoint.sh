#!/usr/bin/env bash
# RUN_MODE decides what one run does. Default and anything unknown = off (exit 0, no connection).
#   off      : print the mode and exit. This is the state after L3a provisioning.
#   probe    : L3a connectivity + login + permission probe. Counts/booleans only, no client data.
#   failtest : send the backup /fail ping only (no database, no storage) to prove failure alerts.
#   backup   : L3b only. Encrypted dump -> S3 (daily/ or monthly/ prefix) via backup_run.sh.
set -Eeuo pipefail
umask 077
MODE="${RUN_MODE:-off}"
echo "filsa-backup-runner mode=$MODE at $(date -u +%FT%TZ)"
setup_pg() {
  : "${PGHOST:?}" "${PGUSER:?}" "${PGDATABASE:?}"
  [ -n "${PGPASSWORD:-}" ] || { echo "no database credential set: STOP"; exit 2; }
  export PGPORT="${PGPORT:-5432}" PGCHANNELBINDING=require PGAPPNAME=filsa-backup-runner PGCONNECT_TIMEOUT=10
  # Server identity: the database's own root CA (public cert, pinned in the image; SHA-256
  # fingerprint 16:B4:CF:8F:…:B8:46) with full verification of filsa-business-pg17.railway.internal.
  export PGSSLMODE="${PGSSLMODE_OVERRIDE:-verify-full}" PGSSLROOTCERT="${PG_CA_FILE:-/app/pg17_root_ca.crt}"
  [ -s "$PGSSLROOTCERT" ] || { echo "STOP: pinned CA file missing"; exit 2; }
  export PGURL="postgresql://"   # libpq reads PG* from the environment; no secret in argv
}
case "$MODE" in
  probe)
    setup_pg
    psql "$PGURL" -X -v ON_ERROR_STOP=1 -v expect_sysid="${EXPECT_SYSID:-}" -f /app/probe.sql
    # connection limit 2: hold two sessions, a third must be refused
    psql "$PGURL" -X -qAtc "select pg_sleep(8)" & psql "$PGURL" -X -qAtc "select pg_sleep(8)" & sleep 3
    if psql "$PGURL" -X -qAtc "select 1" >/dev/null 2>&1; then echo "FAIL third connection allowed"; R=1; else echo "PASS third connection refused (limit 2)"; R=0; fi
    wait; echo "probe end exit=$R"; exit $R ;;
  failtest)
    : "${OPS_BACKUP_PING_URL:?}"; curl -fsS -m 10 --retry 3 "$OPS_BACKUP_PING_URL/fail" >/dev/null && echo "fail ping sent" ;;
  backup)
    setup_pg
    : "${S3_BUCKET:?}" "${AGE_RECIPIENT:?}" "${EXPECT_SYSID:?}"
    ML="${MONTHLY_LOCK_DAYS:-395}"
    if [ "$(TZ=Asia/Bahrain date +%d)" = 01 ] && [ "$ML" -gt 0 ]; then P=monthly; LD=$ML; else P=daily; LD=35; fi
    export OUT_DIR=/tmp S3_URI="s3://$S3_BUCKET/filsa/$P" PING_URL="${OPS_BACKUP_PING_URL:-}" LOCK_DAYS="$LD"
    exec /app/backup_run.sh ;;
  *) echo "runner disabled (RUN_MODE=$MODE): nothing done"; exit 0 ;;
esac
