#!/usr/bin/env bash
# L3a AWS part (Mac, his own AWS sign-in; Claude never types credentials). Free/near-free resources only.
# Usage: AWS_PROFILE=<his profile> bash aws_provision.sh
# Creates in me-south-1 (Bahrain): bucket with Object Lock + versioning + SSE-S3 + public access
# block + TLS-only policy + lifecycle; IAM user filsa-backup-runner with a write-only policy; one
# access key written to ~/.filsa-backup/runner-key.json (chmod 600, never printed); an AWS Budget
# of USD 5/month with email alerts at 80% and 100%. No client data is touched.
set -Eeuo pipefail; umask 077
REGION=me-south-1
# MONTHLY_LOCK_DAYS: his choice for first-of-month copies (default 395); lifecycle deletes the day after.
: "${ALERT_EMAIL:?set ALERT_EMAIL (his alert address)}"
aws --version >/dev/null 2>&1 || { echo "STOP: AWS CLI v2 missing"; exit 2; }
ACCT="$(aws sts get-caller-identity --query Account --output text)"
echo "account=$ACCT caller=$(aws sts get-caller-identity --query Arn --output text | sed 's#.*/##')"
OPT="$(aws account get-region-opt-status --region-name $REGION --query RegionOptStatus --output text 2>/dev/null || echo UNKNOWN)"
echo "me-south-1 opt-in status: $OPT"
[ "$OPT" = ENABLED ] || [ "$OPT" = ENABLED_BY_DEFAULT ] || { echo "STOP: Bahrain region not enabled (enabling is free, his action in the console)"; exit 2; }
mkdir -p ~/.filsa-backup && chmod 700 ~/.filsa-backup
# random suffix so the name does not expose the account id (verifier A40 item 5)
B="filsa-backup-me-south-1-$(openssl rand -hex 4)"
echo "$B" > ~/.filsa-backup/bucket-name
echo "bucket=$B"
aws s3api head-bucket --bucket "$B" --region $REGION 2>/dev/null && { echo "STOP: bucket already exists"; exit 2; }
aws s3api create-bucket --bucket "$B" --region $REGION --create-bucket-configuration LocationConstraint=$REGION \
  --object-lock-enabled-for-bucket --object-ownership BucketOwnerEnforced >/dev/null
aws s3api put-bucket-tagging --bucket "$B" --region $REGION --tagging '{"TagSet":[{"Key":"purpose","Value":"filsa-backup"}]}'
aws s3api put-public-access-block --bucket "$B" --region $REGION --public-access-block-configuration \
  BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
aws s3api put-bucket-encryption --bucket "$B" --region $REGION --server-side-encryption-configuration \
  '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"},"BucketKeyEnabled":true}]}'
# L3a: bucket default retention GOVERNANCE 1 day (synthetic test only); L3b switches it to COMPLIANCE 35 days.
aws s3api put-object-lock-configuration --bucket "$B" --region $REGION --object-lock-configuration \
  '{"ObjectLockEnabled":"Enabled","Rule":{"DefaultRetention":{"Mode":"GOVERNANCE","Days":1}}}'
aws s3api put-bucket-lifecycle-configuration --bucket "$B" --region $REGION --lifecycle-configuration '{"Rules":[
 {"ID":"daily-36d","Status":"Enabled","Filter":{"Prefix":"filsa/daily/"},"Expiration":{"Days":36},"NoncurrentVersionExpiration":{"NoncurrentDays":1}},
 {"ID":"monthly","Status":"Enabled","Filter":{"Prefix":"filsa/monthly/"},"Expiration":{"Days":'"$(( ${MONTHLY_LOCK_DAYS:-395} + 1 ))"'},"NoncurrentVersionExpiration":{"NoncurrentDays":1}},
 {"ID":"locktest-2d","Status":"Enabled","Filter":{"Prefix":"filsa/locktest/"},"Expiration":{"Days":2},"NoncurrentVersionExpiration":{"NoncurrentDays":1}},
 {"ID":"abort-mpu-and-expired-delete-markers","Status":"Enabled","Filter":{"Prefix":""},"AbortIncompleteMultipartUpload":{"DaysAfterInitiation":1},"Expiration":{"ExpiredObjectDeleteMarker":true}}]}'
aws iam get-user --user-name filsa-backup-runner >/dev/null 2>&1 && { echo "STOP: IAM user exists"; exit 2; }
aws iam create-user --user-name filsa-backup-runner --tags Key=purpose,Value=filsa-backup >/dev/null
UARN="arn:aws:iam::$ACCT:user/filsa-backup-runner"
aws iam put-user-policy --user-name filsa-backup-runner --policy-name filsa-backup-write-only --policy-document "{
 \"Version\":\"2012-10-17\",\"Statement\":[{\"Sid\":\"WriteOnly\",\"Effect\":\"Allow\",
 \"Action\":[\"s3:PutObject\",\"s3:PutObjectRetention\"],
 \"Resource\":[\"arn:aws:s3:::$B/filsa/daily/*\",\"arn:aws:s3:::$B/filsa/monthly/*\",\"arn:aws:s3:::$B/filsa/locktest/*\"],
 \"Condition\":{\"NumericLessThanEqualsIfExists\":{\"s3:object-lock-remaining-retention-days\":\"$(( ${MONTHLY_LOCK_DAYS:-395} + 1 ))\"}}}]}"
aws s3api put-bucket-policy --bucket "$B" --region $REGION --policy "{
 \"Version\":\"2012-10-17\",\"Statement\":[
 {\"Sid\":\"TlsOnly\",\"Effect\":\"Deny\",\"Principal\":\"*\",\"Action\":\"s3:*\",\"Resource\":[\"arn:aws:s3:::$B\",\"arn:aws:s3:::$B/*\"],\"Condition\":{\"Bool\":{\"aws:SecureTransport\":\"false\"}}},
 {\"Sid\":\"RunnerNeverReadsOrDeletes\",\"Effect\":\"Deny\",\"Principal\":{\"AWS\":\"$UARN\"},
  \"Action\":[\"s3:GetObject*\",\"s3:ListBucket*\",\"s3:DeleteObject*\",\"s3:BypassGovernanceRetention\",\"s3:PutBucket*\",\"s3:PutLifecycleConfiguration\",\"s3:PutObjectLockConfiguration\"],
  \"Resource\":[\"arn:aws:s3:::$B\",\"arn:aws:s3:::$B/*\"]}]}"
aws iam create-access-key --user-name filsa-backup-runner --output json > ~/.filsa-backup/runner-key.json
chmod 600 ~/.filsa-backup/runner-key.json
echo "access key written to ~/.filsa-backup/runner-key.json (not printed)"
# Budget scoped to Filsa (account is shared with Benyany): cost-allocation tag purpose=filsa-backup.
# A budget only ALERTS; it never caps or stops spending. The tag may need up to 24 h to appear in
# Billing before activation succeeds; if it fails now, re-run only this block the next day.
aws ce update-cost-allocation-tags-status --cost-allocation-tags-status TagKey=purpose,Status=Active --region us-east-1 \
  || echo "NOTE: tag not yet visible to Billing; activate tomorrow (budget filter still set)"
aws budgets create-budget --account-id "$ACCT" --budget '{"BudgetName":"filsa-backup-usd5","BudgetLimit":{"Amount":"5","Unit":"USD"},"TimeUnit":"MONTHLY","BudgetType":"COST","CostFilters":{"TagKeyValue":["user:purpose$filsa-backup"]}}' \
  --notifications-with-subscribers "[{\"Notification\":{\"NotificationType\":\"ACTUAL\",\"ComparisonOperator\":\"GREATER_THAN\",\"Threshold\":80},\"Subscribers\":[{\"SubscriptionType\":\"EMAIL\",\"Address\":\"$ALERT_EMAIL\"}]},
  {\"Notification\":{\"NotificationType\":\"FORECASTED\",\"ComparisonOperator\":\"GREATER_THAN\",\"Threshold\":100},\"Subscribers\":[{\"SubscriptionType\":\"EMAIL\",\"Address\":\"$ALERT_EMAIL\"}]}]"
echo "== readback"
aws s3api get-object-lock-configuration --bucket "$B" --region $REGION --output json
aws s3api get-bucket-versioning --bucket "$B" --region $REGION --output json
aws s3api get-public-access-block --bucket "$B" --region $REGION --output json
aws s3api get-bucket-encryption --bucket "$B" --region $REGION --query 'ServerSideEncryptionConfiguration.Rules[0]' --output json
aws s3api get-bucket-lifecycle-configuration --bucket "$B" --region $REGION --query 'Rules[].ID' --output text
aws s3api get-bucket-tagging --bucket "$B" --region $REGION --output json
echo "AWS PROVISION END OK bucket=$B"
