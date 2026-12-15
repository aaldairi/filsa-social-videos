#!/usr/bin/env bash
# Release migrations, run on the Mac only after Abdulla's own migration line.
# Transport: the SAME route as the approved L1/L2/H3 runs: railway ssh into the
# DB service filsa-business-pg17 (439bbcff), never the API container; psql as
# postgres; the SQL goes in on stdin; output stays on the Mac.
# PGURL = the same connection string the L2 run used (never echo it).
# Usage: PGURL=... bash run_on_mac.sh "<railway ssh prefix used for L2>"
set -euo pipefail
: "${PGURL:?PGURL not set}"
SSH="${1:?give the railway ssh prefix used for L2}"
cd "$(dirname "$0")"
shasum -a 256 -c SHA256SUMS.files
OUT="release_migrations_$(date -u +%Y%m%dT%H%M%SZ).out"
set +e
{
  echo "== 1 preflight: VAT under-claim candidates (read-only, aggregate counts)"
  $SSH psql "$PGURL" -X -v ON_ERROR_STOP=1 < vat_underclaim_preflight.sql
  echo "== preflight exit=$?"
  echo "== 2 apply release migrations (one transaction, guarded)"
  $SSH psql "$PGURL" -X -v ON_ERROR_STOP=1 < release_apply.sql
  rc=$?
  echo "== apply exit=$rc"
} > "$OUT" 2>&1
echo "wrote $OUT"; tail -30 "$OUT"; exit ${rc:-1}
