#!/usr/bin/env bash
# Filsa encrypted logical backup (runner copy for L3b; runs only with RUN_MODE=backup).
# Env: PGURL (filsa_backup login, private network), AGE_RECIPIENT (public key only),
#      EXPECT_SYSID (server identity pinned at L2), OUT_DIR, S3_URI (s3://bucket/prefix),
#      optional PING_URL. TLS + SCRAM channel binding are required (identity layer 1);
#      system_identifier is layer 2.
# Uploads <stamp>.dump.age + <stamp>.manifest.age (both encrypted; no plain manifest on disk) only when every stage succeeded.
set -Eeuo pipefail
umask 077
: "${PGURL:?}" "${AGE_RECIPIENT:?}" "${EXPECT_SYSID:?}" "${OUT_DIR:?}" "${S3_URI:?}"
export PGSSLMODE="${PGSSLMODE:-require}" PGCHANNELBINDING="${PGCHANNELBINDING:-require}"
DIR="$(cd "$(dirname "$0")" && pwd)"
STAMP="$(date -u +%Y%m%dT%H%M%SZ)"; BASE="$OUT_DIR/filsa-$STAMP"
export PGAPPNAME=filsa-backup
ping() { [ -n "${PING_URL:-}" ] && curl -fsS -m 10 --retry 3 "$PING_URL$1" >/dev/null || true; }
fail() { echo "BACKUP FAILED: $*" >&2; rm -f "$BASE".dump.age.partial "$BASE".manifest.partial "$BASE".manifest.age.partial; ping /fail; exit 1; }
trap 'fail "line $LINENO exit $?"' ERR

# 1 server identity (not just TLS): pinned system_identifier
SYSID="$(psql "$PGURL" -X -Atc 'select system_identifier from pg_control_system()')"
[ "$SYSID" = "$EXPECT_SYSID" ] || fail "server identity $SYSID != pinned $EXPECT_SYSID"

# 2 snapshot holder session (kept open until the dump and fingerprint finish)
coproc HOLD { psql "$PGURL" -X -q -At -v ON_ERROR_STOP=1 2>&1; }
exec 7>&"${HOLD[1]}" 8<&"${HOLD[0]}"; HW=${HOLD[1]}
echo "BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY; SELECT pg_export_snapshot();" >&7
read -r -t 30 SNAP <&8 || fail "no snapshot"
[[ "$SNAP" =~ ^[0-9A-F]+-[0-9A-F]+-[0-9]+$ ]] || fail "bad snapshot '$SNAP'"

# 3 dump -> age, nothing in plain on disk; every stage's exit code checked
set +e; trap - ERR
pg_dump --dbname="$PGURL" --snapshot="$SNAP" -Fc --no-owner --no-privileges | age -r "$AGE_RECIPIENT" > "$BASE.dump.age.partial"
ST=("${PIPESTATUS[@]}"); set -e; trap 'fail "line $LINENO exit $?"' ERR
[ "${ST[0]}" = 0 ] && [ "${ST[1]}" = 0 ] || fail "pipeline exit codes pg_dump=${ST[0]} age=${ST[1]}"
[ -s "$BASE.dump.age.partial" ] || fail "empty ciphertext"
head -c 21 "$BASE.dump.age.partial" | grep -q '^age-encryption.org/v1' || fail "not an age file"

# 4 schema hash and fingerprint from the SAME snapshot
SCHEMA_SHA="$(set -o pipefail; pg_dump --dbname="$PGURL" --snapshot="$SNAP" --schema-only --no-owner --no-privileges \
  | grep -v '^-- Dumped \|^\\restrict \|^\\unrestrict ' | sha256sum | cut -c1-64)" || fail "schema dump"
FP="$(psql "$PGURL" -X -v ON_ERROR_STOP=1 -c "BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY" \
  -c "SET TRANSACTION SNAPSHOT '$SNAP'" -f "$DIR/fingerprint.sql" -c "COMMIT" | grep -v '^BEGIN$\|^SET$\|^COMMIT$')" || fail "fingerprint"
[[ "$FP" == *fingerprint_end* ]] || fail "fingerprint incomplete"
echo "COMMIT;" >&7; exec 7>&- 8<&-; eval "exec ${HW}>&-"; wait "$HOLD_PID" || fail "holder session exit"

{ echo "stamp	$STAMP"; echo "sysid	$SYSID"; echo "snapshot	$SNAP"
  echo "pg_dump	$(pg_dump --version)"; echo "schema_sha256	$SCHEMA_SHA"
  echo "cipher_sha256	$(sha256sum "$BASE.dump.age.partial" | cut -c1-64)"
  echo "cipher_bytes	$(wc -c < "$BASE.dump.age.partial" | tr -d ' ')"
  printf '%s\n' "$FP"; } | age -r "$AGE_RECIPIENT" -o "$BASE.manifest.age.partial" || fail "manifest encryption"
mv "$BASE.dump.age.partial" "$BASE.dump.age"; mv "$BASE.manifest.age.partial" "$BASE.manifest.age"
# 6 off-site upload: ciphertext first, manifest last; each exit code checked
N="$(basename "$BASE")"
# With LOCK_DAYS set (runner image): s3api put-object with per-object COMPLIANCE retention.
# S3_ENDPOINT set (Backblaze B2 S3-compatible API): --endpoint-url, Content-MD5 integrity header.
# S3_ENDPOINT unset (AWS): SHA-256 checksum (AWS Object Lock buckets require one). Without LOCK_DAYS: plain cp (tests).
upload() { # $1 file  $2 object name
  local EP=(); [ -n "${S3_ENDPOINT:-}" ] && EP=(--endpoint-url "$S3_ENDPOINT")
  if [ -n "${LOCK_DAYS:-}" ]; then
    local B="${S3_URI#s3://}"; local BUCKET="${B%%/*}" KEY="${B#*/}/$2" SUM=()
    if [ -n "${S3_ENDPOINT:-}" ]; then SUM=(--content-md5 "$(openssl dgst -md5 -binary "$1" | base64)")
    else SUM=(--checksum-algorithm SHA256); fi
    aws "${EP[@]}" s3api put-object --bucket "$BUCKET" --key "$KEY" --body "$1" "${SUM[@]}" \
      --object-lock-mode COMPLIANCE \
      --object-lock-retain-until-date "$(date -u -d "+${LOCK_DAYS} days" +%Y-%m-%dT%H:%M:%SZ)" >/dev/null
  else
    aws "${EP[@]}" s3 cp --only-show-errors "$1" "$S3_URI/$2"
  fi
}
upload "$BASE.dump.age" "$N.dump.age" || fail "upload ciphertext exit $?"
upload "$BASE.manifest.age" "$N.manifest.age" || fail "upload manifest exit $?"
rm -f "$BASE.dump.age" "$BASE.manifest.age"
trap - ERR
UNBAL="$(printf '%s\n' "$FP" | awk -F'\t' '$1=="ledger_unbalanced_entries"{print $3}')"
UNFIN="$(printf '%s\n' "$FP" | awk -F'\t' '$1=="migrations_unfinished"{print $3}')"
if [ "$UNBAL" != 0 ] || [ "$UNFIN" != 0 ]; then
  echo "BACKUP STORED BUT BOOKS CHECK FAILED: unbalanced=$UNBAL unfinished_migrations=$UNFIN" >&2; ping /fail; exit 3; fi
ping ""
echo "BACKUP OK $S3_URI/$N"
