#!/usr/bin/env bash
# L3a synthetic Object Lock + key-scope test (Mac). Uses ONLY a synthetic file, never client data.
# Admin calls use his profile (AWS_PROFILE); runner calls use the runner key from
# ~/.filsa-backup/runner-key.json through a separate, temporary profile env (never printed).
set -Euo pipefail; umask 077
REGION=me-south-1; ACCT="$(aws sts get-caller-identity --query Account --output text)"; B="$(cat ~/.filsa-backup/bucket-name)"
K=~/.filsa-backup/runner-key.json
runner() { env -u AWS_PROFILE -u AWS_SESSION_TOKEN AWS_ACCESS_KEY_ID="$(jq -r .AccessKey.AccessKeyId $K)" AWS_SECRET_ACCESS_KEY="$(jq -r .AccessKey.SecretAccessKey $K)" aws --region $REGION "$@"; }
denied() { local n="$1"; shift; if "$@" >/dev/null 2>"$T/err"; then echo "FAIL $n (allowed)"; RC=1; elif grep -q "AccessDenied" "$T/err"; then echo "PASS $n"; else echo "FAIL $n ($(head -c 120 "$T/err"))"; RC=1; fi; }
res() { if [ "$2" = "$3" ]; then echo "PASS $1"; else echo "FAIL $1 (got $2)"; RC=1; fi; }
RC=0; T=$(mktemp -d); trap 'rm -rf "$T"' EXIT   # synthetic temp files and the throwaway age key never persist
head -c 4096 /dev/urandom | age -r "$(age-keygen 2>/dev/null | grep -o 'age1[0-9a-z]*')" > "$T/synthetic.age"   # throwaway key, synthetic bytes
sleep 10   # new IAM keys take a few seconds to work
KEY="filsa/locktest/synthetic-$(date -u +%Y%m%dT%H%M%SZ).age"
runner s3api put-object --bucket "$B" --key "$KEY" --body "$T/synthetic.age" --checksum-algorithm SHA256 >/dev/null 2>&1; res "runner PUT allowed" $? 0
denied "runner GET refused" runner s3api get-object --bucket "$B" --key "$KEY" "$T/out"
denied "runner LIST refused" runner s3api list-objects-v2 --bucket "$B"
denied "runner DELETE refused" runner s3api delete-object --bucket "$B" --key "$KEY"
denied "runner PUT outside prefix refused" runner s3api put-object --bucket "$B" --key "other/x" --body "$T/synthetic.age" --checksum-algorithm SHA256
VID="$(aws s3api head-object --bucket "$B" --key "$KEY" --region $REGION --query VersionId --output text)"
LOCK="$(aws s3api get-object-retention --bucket "$B" --key "$KEY" --version-id "$VID" --region $REGION --query Retention.Mode --output text)"; res "object has GOVERNANCE retention" "$LOCK" GOVERNANCE
denied "admin delete of locked version refused (no bypass)" aws s3api delete-object --bucket "$B" --key "$KEY" --version-id "$VID" --region $REGION
denied "retention shortening refused (no bypass)" aws s3api put-object-retention --bucket "$B" --key "$KEY" --version-id "$VID" --region $REGION \
  --retention "{\"Mode\":\"GOVERNANCE\",\"RetainUntilDate\":\"$(date -u -v+1H +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -d '+1 hour' +%Y-%m-%dT%H:%M:%SZ)\"}"
aws s3api get-object --bucket "$B" --key "$KEY" --region $REGION "$T/back" >/dev/null 2>&1 && cmp -s "$T/back" "$T/synthetic.age"; res "admin read-back byte-equal" $? 0
# COMPLIANCE on synthetic data (his 09:49Z ask, verifier A40 item 1): 4 KB, 1-day COMPLIANCE.
CKEY="filsa/locktest/synthetic-compliance-$(date -u +%Y%m%dT%H%M%SZ).age"
UNTIL="$(date -u -v+1d +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -d '+1 day' +%Y-%m-%dT%H:%M:%SZ)"
SOON="$(date -u -v+2H +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -d '+2 hours' +%Y-%m-%dT%H:%M:%SZ)"
aws s3api put-object --bucket "$B" --key "$CKEY" --body "$T/synthetic.age" --checksum-algorithm SHA256 --region $REGION \
  --object-lock-mode COMPLIANCE --object-lock-retain-until-date "$UNTIL" >/dev/null 2>&1; res "compliance object PUT" $? 0
CVID="$(aws s3api head-object --bucket "$B" --key "$CKEY" --region $REGION --query VersionId --output text)"
CMODE="$(aws s3api get-object-retention --bucket "$B" --key "$CKEY" --version-id "$CVID" --region $REGION --query Retention.Mode --output text)"; res "object has COMPLIANCE retention" "$CMODE" COMPLIANCE
denied "COMPLIANCE: admin delete of the version refused" aws s3api delete-object --bucket "$B" --key "$CKEY" --version-id "$CVID" --region $REGION
denied "COMPLIANCE: retention shortening refused" aws s3api put-object-retention --bucket "$B" --key "$CKEY" --version-id "$CVID" --region $REGION --retention "{\"Mode\":\"COMPLIANCE\",\"RetainUntilDate\":\"$SOON\"}"
denied "COMPLIANCE: delete with bypass-governance header refused" aws s3api delete-object --bucket "$B" --key "$CKEY" --version-id "$CVID" --bypass-governance-retention --region $REGION
# runner cannot extend retention beyond the approved policy (395 d + 1): GOVERNANCE so a wrong allow stays removable
FAR="$(date -u -v+500d +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -d '+500 days' +%Y-%m-%dT%H:%M:%SZ)"
denied "runner PUT with retention beyond policy (500 d) refused" runner s3api put-object --bucket "$B" --key "filsa/locktest/too-long-$(date +%s).age" --body "$T/synthetic.age" --checksum-algorithm SHA256 --object-lock-mode GOVERNANCE --object-lock-retain-until-date "$FAR"
denied "runner extend retention of existing object refused" runner s3api put-object-retention --bucket "$B" --key "$KEY" --version-id "$VID" --retention "{\"Mode\":\"GOVERNANCE\",\"RetainUntilDate\":\"$FAR\"}"
denied "runner change bucket lock config refused" runner s3api put-object-lock-configuration --bucket "$B" --object-lock-configuration '{"ObjectLockEnabled":"Enabled"}'
denied "runner change lifecycle refused" runner s3api put-bucket-lifecycle-configuration --bucket "$B" --lifecycle-configuration '{"Rules":[]}'
denied "runner delete with bypass header refused" runner s3api delete-object --bucket "$B" --key "$KEY" --version-id "$VID" --bypass-governance-retention
echo "== recorded retention dates"
aws s3api get-object-retention --bucket "$B" --key "$KEY" --version-id "$VID" --region $REGION --output text
aws s3api get-object-retention --bucket "$B" --key "$CKEY" --version-id "$CVID" --region $REGION --output text
echo "== runner effective policy (IAM simulator, no data touched)"
for a in s3:PutObject s3:GetObject s3:ListBucket s3:DeleteObject s3:DeleteObjectVersion s3:BypassGovernanceRetention s3:PutBucketPolicy s3:PutLifecycleConfiguration s3:PutBucketObjectLockConfiguration; do
  printf '%s ' "$a"; aws iam simulate-principal-policy --policy-source-arn "arn:aws:iam::$ACCT:user/filsa-backup-runner" --action-names "$a" \
    --resource-arns "arn:aws:s3:::$B/filsa/daily/x" --query 'EvaluationResults[0].EvalDecision' --output text; done
echo "== bucket lifecycle (current, noncurrent, delete markers)"
aws s3api get-bucket-lifecycle-configuration --bucket "$B" --region $REGION --output json
echo "synthetic objects expire via lifecycle (locktest-2d) after their 1-day locks"
echo "LOCKTEST END rc=$RC"; exit $RC
