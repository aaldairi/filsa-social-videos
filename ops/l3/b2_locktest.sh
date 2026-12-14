#!/usr/bin/env bash
# Synthetic lock + permission test (tests fixed before the run; no test changes after a run without verifier review) on Backblaze B2 (replaces aws_locktest.sh). Test bytes only, never client data.
# Runs on the Mac after b2_provision.sh. Uses the S3-compatible API for every data call (aws CLI with
# --endpoint-url), with the runner key (runner-key.json) and the setup key (b2-setup-key.txt) as "admin".
# Test objects: filsa/locktest/, locked 1 day (lifecycle removes them after ~3 days). Bash 3.2 compatible.
set -Euo pipefail
umask 077
D="$HOME/.filsa-backup"
BUCKET="$(cat "$D/bucket-name")"; EP="$(cat "$D/s3-endpoint")"
RID="$(jq -r .AccessKeyId "$D/runner-key.json")"; RKEY="$(jq -r .SecretAccessKey "$D/runner-key.json")"
REGION="$(jq -r .Region "$D/runner-key.json")"
LINE="$(tr -d '\r\n' < "$D/b2-setup-key.txt")"; AID="${LINE%%:*}"; AKEY="${LINE#*:}"; unset LINE
W="$(mktemp -d)"; trap 'rm -rf "$W"' EXIT
s3() { # $1 id $2 key, rest = aws args
  local i="$1" k="$2"; shift 2
  env -u AWS_PROFILE -u AWS_SESSION_TOKEN AWS_ACCESS_KEY_ID="$i" AWS_SECRET_ACCESS_KEY="$k" \
    AWS_DEFAULT_REGION="$REGION" AWS_REQUEST_CHECKSUM_CALCULATION=when_required \
    AWS_RESPONSE_CHECKSUM_VALIDATION=when_required AWS_CONFIG_FILE=/dev/null AWS_SHARED_CREDENTIALS_FILE=/dev/null \
    aws --endpoint-url "$EP" --output json "$@"; }
runner() { s3 "$RID" "$RKEY" "$@"; }
admin() { s3 "$AID" "$AKEY" "$@"; }
FAILS=0
pass() { echo "PASS $*"; }
bad() { echo "FAIL $*"; FAILS=$((FAILS+1)); }
denied() { # $1 label, rest = command; PASS when it fails
  local l="$1"; shift
  if "$@" >"$W/o" 2>"$W/e"; then bad "$l was ALLOWED"
  elif grep -qiE 'AccessDenied|Forbidden|Unauthorized|not entitled|ObjectLocked|locked|NotImplemented|InvalidRequest|retention' "$W/e"
  then pass "$l denied: $(head -c 160 "$W/e" | tr '\n' ' ')"
  else bad "$l INCONCLUSIVE (failed for another reason): $(head -c 160 "$W/e" | tr '\n' ' ')"; fi; }
exists() { admin s3api head-object --bucket "$BUCKET" --key "$1" --version-id "$2" >/dev/null 2>&1; }
TS="$(date -u +%Y%m%dT%H%M%SZ)"; UNTIL="$(date -u -v+1d +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -d '+1 day' +%Y-%m-%dT%H:%M:%SZ)"
SHORT="$(date -u -v+1H +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -d '+1 hour' +%Y-%m-%dT%H:%M:%SZ)"
head -c 4096 /dev/urandom > "$W/t.bin"; MD5="$(openssl dgst -md5 -binary "$W/t.bin" | base64)"
SHA="$(openssl dgst -sha256 "$W/t.bin" | awk '{print $NF}')"
GK="filsa/locktest/gov-$TS.bin"; CK="filsa/locktest/comp-$TS.bin"
echo "== runner key (upload-only) =="
GV="$(runner s3api put-object --bucket "$BUCKET" --key "$GK" --body "$W/t.bin" --content-md5 "$MD5" \
  --object-lock-mode GOVERNANCE --object-lock-retain-until-date "$UNTIL" | jq -r '.VersionId // empty')" || true
[ -n "$GV" ] && pass "T1 runner PUT governance 1 day ($GV)" || bad "T1 runner PUT governance"
# T2 uses exactly the runner image's call form (backup_run.sh upload(): COMPLIANCE + Content-MD5)
CV="$(runner s3api put-object --bucket "$BUCKET" --key "$CK" --body "$W/t.bin" --content-md5 "$MD5" \
  --object-lock-mode COMPLIANCE --object-lock-retain-until-date "$UNTIL" | jq -r '.VersionId // empty')" || true
[ -n "$CV" ] && pass "T2 runner PUT compliance 1 day ($CV)" || bad "T2 runner PUT compliance"
denied "T3 runner GET" runner s3api get-object --bucket "$BUCKET" --key "$CK" "$W/g.bin"
denied "T4 runner LIST" runner s3api list-objects-v2 --bucket "$BUCKET" --prefix filsa/
denied "T5 runner LIST versions" runner s3api list-object-versions --bucket "$BUCKET" --prefix filsa/
denied "T6 runner DELETE governance version" runner s3api delete-object --bucket "$BUCKET" --key "$GK" --version-id "$GV"
denied "T7 runner bypass-DELETE governance version" runner s3api delete-object --bucket "$BUCKET" --key "$GK" --version-id "$GV" --bypass-governance-retention
denied "T8 runner PUT outside filsa/" runner s3api put-object --bucket "$BUCKET" --key "other/x-$TS.bin" --body "$W/t.bin" --content-md5 "$MD5"
denied "T9 runner shorten governance" runner s3api put-object-retention --bucket "$BUCKET" --key "$GK" --version-id "$GV" --bypass-governance-retention --retention "Mode=GOVERNANCE,RetainUntilDate=$SHORT"
denied "T10 runner change lifecycle" runner s3api put-bucket-lifecycle-configuration --bucket "$BUCKET" --lifecycle-configuration '{"Rules":[{"ID":"x","Status":"Enabled","Filter":{"Prefix":"filsa/"},"Expiration":{"Days":1}}]}'
denied "T11 runner change lock config" runner s3api put-object-lock-configuration --bucket "$BUCKET" --object-lock-configuration '{"ObjectLockEnabled":"Enabled"}'
# T12 (pre-registered, R3): PASS if denied, or if the answer lists exactly this bucket and nothing else (Info).
if runner s3api list-buckets >"$W/o" 2>"$W/e"; then
  LB="$(jq -r '[.Buckets[].Name] | join(",")' "$W/o")"
  [ "$LB" = "$BUCKET" ] && pass "T12 runner list buckets: only $BUCKET visible (Info)" || bad "T12 runner sees other buckets: $LB"
else pass "T12 runner list buckets denied: $(head -c 160 "$W/e" | tr '\n' ' ')"; fi
# T18 (R1): delete with no version id (in B2 = hide marker). PASS if denied or the locked version still exists.
if runner s3api delete-object --bucket "$BUCKET" --key "$CK" >"$W/o" 2>"$W/e"; then
  exists "$CK" "$CV" && pass "T18 runner unversioned DELETE allowed as hide marker; locked version still exists (recorded: ALLOWED-HIDE)" \
    || bad "T18 locked version gone after unversioned DELETE"
else pass "T18 runner unversioned DELETE denied (recorded: DENIED): $(head -c 160 "$W/e" | tr '\n' ' ')"; fi
echo "Note: NotImplemented on T10/T11 counts only together with the provision R2 key readback."
echo "== setup key (admin) =="
if admin s3api get-object --bucket "$BUCKET" --key "$CK" --version-id "$CV" "$W/back.bin" >/dev/null 2>&1 \
  && [ "$(openssl dgst -sha256 "$W/back.bin" | awk '{print $NF}')" = "$SHA" ]; then pass "T13 admin read-back byte-equal"; else bad "T13 admin read-back"; fi
admin s3api delete-object --bucket "$BUCKET" --key "$CK" --version-id "$CV" >/dev/null 2>"$W/e" || true
exists "$CK" "$CV" && pass "T14 admin DELETE compliance refused (object still there): $(head -c 120 "$W/e")" || bad "T14 compliance object deleted"
admin s3api delete-object --bucket "$BUCKET" --key "$CK" --version-id "$CV" --bypass-governance-retention >/dev/null 2>"$W/e" || true
exists "$CK" "$CV" && pass "T15 admin bypass-DELETE compliance refused" || bad "T15 compliance object deleted with bypass"
denied "T16 admin shorten compliance" admin s3api put-object-retention --bucket "$BUCKET" --key "$CK" --version-id "$CV" --bypass-governance-retention --retention "Mode=COMPLIANCE,RetainUntilDate=$SHORT"
admin s3api delete-object --bucket "$BUCKET" --key "$GK" --version-id "$GV" >/dev/null 2>"$W/e" || true
exists "$GK" "$GV" && pass "T17 admin DELETE governance without bypass refused" || bad "T17 governance object deleted without bypass"
echo "== evidence =="
admin s3api get-object-retention --bucket "$BUCKET" --key "$CK" --version-id "$CV" | jq -c '.Retention'
admin s3api get-object-retention --bucket "$BUCKET" --key "$GK" --version-id "$GV" | jq -c '.Retention'
admin s3api get-object-lock-configuration --bucket "$BUCKET" | jq -c '.ObjectLockConfiguration' || true
echo "Note: B2 cannot cap the retention length a write key may set (AWS IAM could). The runner key can only lengthen"
echo "      locks on its own uploads, never shorten or delete; the account's USD 0 daily caps bound any cost."
[ "$FAILS" = 0 ] && echo "LOCKTEST RESULT PASS (18 checks)" || { echo "LOCKTEST RESULT FAIL ($FAILS)"; exit 1; }
