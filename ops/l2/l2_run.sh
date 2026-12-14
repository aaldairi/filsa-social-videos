#!/usr/bin/env bash
# L2 runner (Mac). Needs PGURL (the same admin connection as L1); never echo it.
# Usage: l2_run.sh [expect_db] [expect_migrations]   (defaults filsa_business 77)
# Inside the DB container (railway ssh, local psql as postgres) use:
#   PGURL="postgresql:///filsa_business?user=postgres" PGSSLMODE=disable bash l2_run.sh
set -euo pipefail
: "${PGURL:?PGURL not set}"
DB="${1:-filsa_business}"; MIG="${2:-77}"
OUT="l2_prod_$(date -u +%Y%m%dT%H%M%SZ).out"
DIR="$(cd "$(dirname "$0")" && pwd)"
export PGSSLMODE="${PGSSLMODE:-require}" PGAPPNAME=filsa-l2
set +e
{
  psql "$PGURL" -X -v ON_ERROR_STOP=1 -v expect_db="$DB" -v expect_migrations="$MIG" -f "$DIR/l2_backup_login.sql"
  rc=$?
  echo "== main exit=$rc"
  if [ $rc -eq 0 ]; then
    BASE="${PGURL%%\?*}"; QS=""; [[ "$PGURL" == *\?* ]] && QS="?${PGURL#*\?}"; BASE="${BASE%/*}"
    for db in $(psql "$PGURL" -X -Atc "select datname from pg_database where not datistemplate and datallowconn and datname <> current_database() order by 1"); do
      echo "== other db $db: tables readable by filsa_backup (must be 0)"
      psql "$BASE/$db$QS" -X -At -c "select count(*) from pg_class c join pg_namespace n on n.oid=c.relnamespace where n.nspname !~ '^pg_' and n.nspname <> 'information_schema' and c.relkind in ('r','p','v','m','S') and has_table_privilege('filsa_backup', c.oid, 'SELECT')"
    done
  fi
  echo "== L2 RUN END exit=$rc"
} > "$OUT" 2>&1
echo "wrote $OUT (exit $rc)"; exit $rc
