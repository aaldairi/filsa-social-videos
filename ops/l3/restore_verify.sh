#!/usr/bin/env bash
# Restore proof (Mac). Usage: restore_verify.sh <file.dump.age> <file.manifest> <age-identity-file> <workdir>
# workdir MUST be on an encrypted volume (macOS: an AES-256 APFS disk image or FileVault).
# Prints PASS/FAIL per check, no figures. Deletes the restored copy at the end.
set -Eeuo pipefail
umask 077
CIPH="$1"; MANAGE="$2"; KEY="$3"; WORK="$4"
DIR="$(cd "$(dirname "$0")" && pwd)"; PGBIN="${PGBIN:-$(dirname "$(command -v pg_ctl || echo /usr/lib/postgresql/17/bin/pg_ctl)")}"
PORT="${PORT:-55499}"; RC=0
check() { if [ "$2" = "$3" ]; then echo "PASS $1"; else echo "FAIL $1"; RC=1; fi; }
# Encrypted = the volume itself (FileVault/APFS encryption) OR the AES-256 disk image $IMG it is MOUNTED from
# (mac_encrypted_workdir.sh exports IMG; diskutil reports "Encrypted: No" for a volume inside an encrypted image).
# Binding: WORK's mount point must be listed under image-path == $IMG in `hdiutil info`, and that same block must say
# image-encrypted : TRUE (hdiutil isencrypted fails while an image is attached).
img_mounts() { hdiutil info | awk -v img="$1" 'function out(){ if (inb && enc) for (i=1;i<=k;i++) print M[i] } /^=+$/{out(); inb=0; enc=0; k=0; next} /^image-path/{p=$0; sub(/^image-path *: */,"",p); inb=(p==img); next} inb && /^image-encrypted *: *TRUE/{enc=1; next} inb{n=split($0,F,"\t"); if (F[n] ~ /^\//) M[++k]=F[n]} END{out()}'; }
if [ "$(uname)" = Darwin ]; then MNT="$(df "$WORK" | tail -1 | awk '{print $NF}')"
  echo "NOTE WORK=$WORK mount=$MNT IMG=${IMG:-unset}"
  { diskutil info "$(df "$WORK" | tail -1 | awk '{print $1}')" | grep -Eq 'FileVault: +Yes|Encrypted: +Yes' \
    || { [ -n "${IMG:-}" ] && img_mounts "$IMG" | grep -qxF "$MNT"; }; } \
  || { echo "FAIL workdir not on an encrypted volume (or not mounted from IMG)"; exit 2; }; else echo "NOTE non-macOS test: encryption of $WORK not checked"; fi
m() { awk -F'\t' -v k="$1" '$1==k{print $2"\t"$3}' "$MAN" | head -1; }
D="$(cd "$WORK" && pwd)/restore-$$"; mkdir -p "$D"; MAN="$D/manifest"; age -d -i "$KEY" -o "$MAN" "$MANAGE" || { echo "FAIL manifest_decrypt"; rm -rf "$D"; exit 1; }
check cipher_sha256 "$(sha256sum "$CIPH" | cut -c1-64)" "$(awk -F'\t' '$1=="cipher_sha256"{print $2}' "$MAN")"
cleanup() { "$PGBIN/pg_ctl" -D "$D/data" -m fast stop >/dev/null 2>&1 || true; rm -rf "$D"; }; trap cleanup EXIT
"$PGBIN/initdb" -D "$D/data" -U postgres -A trust >/dev/null
"$PGBIN/pg_ctl" -D "$D/data" -o "-p $PORT -k $D -c listen_addresses=" -l "$D/pg.log" start -w >/dev/null
U="postgresql://postgres@localhost:$PORT/restore?host=$D"
psql "postgresql://postgres@localhost:$PORT/postgres?host=$D" -X -q -c "create database restore"
# pg_dump empties search_path for the restore; some Filsa CHECK functions
# (money_on_grid -> minor_units) call others unqualified (finding BK-2), so the
# archive is rendered to SQL, only that header line is removed, and psql loads it
# in one transaction with the normal search_path. Every stage's exit code is checked.
set +e
age -d -i "$KEY" "$CIPH" | pg_restore --no-owner --no-privileges -f - \
  | sed "/^SELECT pg_catalog.set_config('search_path', '', false);\$/d" \
  | psql "$U" -X -q -v ON_ERROR_STOP=1 --single-transaction >/dev/null
ST=("${PIPESTATUS[@]}"); set -e
check decrypt_exit "${ST[0]}" 0; check pg_restore_exit "${ST[1]}" 0; check filter_exit "${ST[2]}" 0; check load_exit "${ST[3]}" 0
[ "$RC" = 0 ] || { echo "RESULT FAIL"; exit 1; }
RT="$(set -o pipefail; pg_dump --dbname="$U" --schema-only --no-owner --no-privileges | grep -v '^-- Dumped \|^\\restrict \|^\\unrestrict ' | sha256sum | cut -c1-64)"
# text dumps can differ only by expression normalisation (nested AND); the catalog fingerprint below is the gate
echo "INFO schema_text_identical=$([ "$RT" = "$(awk -F'\t' '$1=="schema_sha256"{print $2}' "$MAN")" ] && echo yes || echo no)"
FP="$(psql "$U" -X -v ON_ERROR_STOP=1 -c 'BEGIN READ ONLY' -f "$DIR/fingerprint.sql" -c 'COMMIT' | grep -v '^BEGIN\|^COMMIT')"
SRC="$(awk -F'\t' '$1 ~ /^(schema_columns|schema_constraints|schema_indexes|schema_functions|schema_triggers|schema_sequences|table|constraints|constraints_not_valid|indexes|migrations|migrations_unfinished|ledger_unbalanced_entries|trial_balance_hash|fingerprint_end)$/' "$MAN")"
check table_count_list "$(grep -c '^table' <<<"$FP")" "$(grep -c '^table' <<<"$SRC")"
check every_table_row_count "$(grep '^table' <<<"$FP" | sha256sum)" "$(grep '^table' <<<"$SRC" | sha256sum)"
for k in schema_columns schema_constraints schema_indexes schema_functions schema_triggers schema_sequences constraints constraints_not_valid indexes migrations migrations_unfinished ledger_unbalanced_entries trial_balance_hash; do
  check "$k" "$(grep "^$k	" <<<"$FP" | sha256sum)" "$(grep "^$k	" <<<"$SRC" | sha256sum)"; done
check source_ledger_balanced "$(awk -F'\t' '$1=="ledger_unbalanced_entries"{print $3}' "$MAN")" 0
check source_migrations_unfinished "$(awk -F'\t' '$1=="migrations_unfinished"{print $3}' "$MAN")" 0
[ "$RC" = 0 ] && echo "RESULT PASS" || echo "RESULT FAIL"; exit $RC
