#!/usr/bin/env bash
# L3a on Backblaze B2 (replaces aws_provision.sh). Runs on the Mac mini, never in a Railway container.
# Needs: b2 CLI >= 4 (brew install b2-tools), jq, openssl. Bash 3.2 compatible.
# Input : ~/.filsa-backup/b2-setup-key.txt = one line "keyID:applicationKey" (owner-made, 1-day expiry).
# Output: ~/.filsa-backup/bucket-name, s3-endpoint, runner-key.json (mode 600). Secrets are never printed.
# Creates: one private bucket with Object Lock (fileLockEnabled), SSE-B2, governance 1-day default
# retention (L3a test state; per-object COMPLIANCE is set by the runner from L3b), lifecycle per prefix,
# and one runner key: bucket-only, prefix filsa/, capabilities writeFiles,writeFileRetentions only.
set -Eeuo pipefail
umask 077
MONTHLY_LOCK_DAYS="${MONTHLY_LOCK_DAYS:-395}"
D="$HOME/.filsa-backup"; KEYF="$D/b2-setup-key.txt"
stop() { echo "STOP: $*" >&2; exit 2; }
command -v b2 >/dev/null || stop "b2 CLI missing"
command -v jq >/dev/null || stop "jq missing"
[ -s "$KEYF" ] || stop "setup key file missing"
[ ! -e "$D/bucket-name" ] && [ ! -e "$D/runner-key.json" ] || stop "earlier provisioning output exists"
W="$(mktemp -d)"; trap 'rm -rf "$W"' EXIT
export B2_ACCOUNT_INFO="$W/acct.sqlite"     # no credential cache left behind
LINE="$(tr -d '\r\n' < "$KEYF")"
B2_APPLICATION_KEY_ID="${LINE%%:*}"; B2_APPLICATION_KEY="${LINE#*:}"; unset LINE
[ -n "$B2_APPLICATION_KEY_ID" ] && [ -n "$B2_APPLICATION_KEY" ] && [ "$B2_APPLICATION_KEY_ID" != "$B2_APPLICATION_KEY" ] || stop "setup key line not keyID:applicationKey"
export B2_APPLICATION_KEY_ID B2_APPLICATION_KEY
# b2 CLI with both env vars set uses in-memory account info: no key on argv, nothing cached on disk.
b2 account get > "$W/acct.json" || stop "setup key not accepted"   # temp file holds the token; deleted on exit
EP="$(jq -r '.s3endpoint // .s3ApiUrl // empty' "$W/acct.json")"
EXPECT_REGION="${EXPECT_REGION:?set EXPECT_REGION to the owner-chosen B2 region prefix, e.g. eu-central or us-east}"
case "$EP" in *".$EXPECT_REGION-"*) ;; *) stop "account region does not match $EXPECT_REGION ($EP)";; esac
case "$EP" in https://*) ;; *) EP="https://$EP";; esac
REGION="$(printf '%s' "$EP" | sed -E 's#https://s3\.([^.]+)\..*#\1#')"
echo "1 account: id $(jq -r '.accountId' "$W/acct.json"), S3 endpoint $EP, region $REGION"
echo "  setup key capabilities: $(jq -r '(.allowed.capabilities // []) | join(",")' "$W/acct.json")"
# Isolation: the account must be new and Filsa-only (no buckets at all before this run).
NB="$(b2 bucket list --json | jq 'length')"
[ "$NB" = 0 ] || stop "account already has $NB bucket(s): not a fresh Filsa-only account"
echo "2 isolation: 0 existing buckets (fresh account)"
BUCKET="filsa-backup-$(openssl rand -hex 4)"
ML1=$((MONTHLY_LOCK_DAYS + 1))
b2 bucket create --file-lock-enabled --default-server-side-encryption SSE-B2 \
  --lifecycle-rule '{"fileNamePrefix":"filsa/daily/","daysFromUploadingToHiding":36,"daysFromHidingToDeleting":1}' \
  --lifecycle-rule "{\"fileNamePrefix\":\"filsa/monthly/\",\"daysFromUploadingToHiding\":$ML1,\"daysFromHidingToDeleting\":1}" \
  --lifecycle-rule '{"fileNamePrefix":"filsa/locktest/","daysFromUploadingToHiding":2,"daysFromHidingToDeleting":1}' \
  "$BUCKET" allPrivate >/dev/null || stop "bucket create failed"
b2 bucket update --default-retention-mode governance --default-retention-period "1 days" "$BUCKET" allPrivate >/dev/null \
  || stop "default retention failed"
printf '%s\n' "$BUCKET" > "$D/bucket-name"; printf '%s\n' "$EP" > "$D/s3-endpoint"
echo "3 bucket $BUCKET created (private, Object Lock on, SSE-B2, governance 1 day default)"
# Runner key: upload + set retention on its own uploads only. No list/read/delete/bypass/bucket/key rights.
OUT="$(b2 key create --bucket "$BUCKET" --name-prefix filsa/ filsa-backup-runner writeFiles,writeFileRetentions)" \
  || stop "runner key create failed"
RID="${OUT%% *}"; RKEY="${OUT#* }"; unset OUT
[ -n "$RID" ] && [ -n "$RKEY" ] && [ "$RID" != "$RKEY" ] || stop "unexpected key create output"
jq -n --arg id "$RID" --arg k "$RKEY" --arg ep "$EP" --arg r "$REGION" \
  '{AccessKeyId:$id, SecretAccessKey:$k, Endpoint:$ep, Region:$r}' > "$D/runner-key.json"
chmod 600 "$D/runner-key.json"; unset RKEY
echo "4 runner key id $RID saved to runner-key.json (secret not printed)"
# R2: STOP unless the runner key is exactly writeFiles,writeFileRetentions on this bucket, prefix filsa/.
BID="$(b2 bucket get "$BUCKET" | jq -r '.bucketId')"
API="$(jq -r '.apiUrl' "$W/acct.json")"; AIDN="$(jq -r '.accountId' "$W/acct.json")"
printf 'Authorization: %s\n' "$(jq -r '.accountAuthToken' "$W/acct.json")" > "$W/h"   # token via header file, not argv
curl -fsS -H @"$W/h" -d "{\"accountId\":\"$AIDN\",\"maxKeyCount\":100}" "$API/b2api/v2/b2_list_keys" > "$W/keys.json" \
  || stop "key readback failed"
KR="$(jq -c --arg id "$RID" '[.keys[] | select(.applicationKeyId==$id)] | .[0] | {keyName, capabilities:(.capabilities|sort), bucketId, namePrefix, expirationTimestamp}' "$W/keys.json")"
echo "  runner key readback: $KR"
[ "$(printf '%s' "$KR" | jq -c '.capabilities')" = '["writeFileRetentions","writeFiles"]' ] || stop "runner key capabilities not exactly writeFiles,writeFileRetentions"
[ "$(printf '%s' "$KR" | jq -r '.bucketId')" = "$BID" ] || stop "runner key not restricted to $BUCKET"
[ "$(printf '%s' "$KR" | jq -r '.namePrefix')" = "filsa/" ] || stop "runner key prefix is not filsa/"
echo "  R2 PASS: capabilities exactly writeFiles,writeFileRetentions; bucket $BUCKET ($BID); prefix filsa/"
echo "== readback =="
b2 bucket get "$BUCKET" | jq '{bucketName, bucketType, fileLockConfiguration, defaultServerSideEncryption, lifecycleRules}'
b2 key list --long | grep -E "filsa-backup-runner|filsa-setup" || true
echo "PROVISION DONE bucket=$BUCKET endpoint=$EP"
