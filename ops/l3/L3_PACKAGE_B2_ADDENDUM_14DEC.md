# L3 package: Backblaze B2 addendum (14 Dec, owner choice 13:25Z "lets setup Backblaze")

This replaces the AWS parts of L3_PACKAGE_14DEC.md. Everything else stays: runner design, RUN_MODE off/probe/failtest/backup, verify-full with the pinned CA, SCRAM channel binding, sysid pin, the probe, the age encryption and the L3b/L3c split. Nothing was created in AWS, so there is nothing to undo there.

## What changes
| Item | AWS plan | Backblaze B2 |
|---|---|---|
| Storage | S3 me-south-1 (Bahrain) | B2 US East (owner choice, card 13:34Z; sign-up showed no region choice). Stored in the United States, outside Bahrain; the live DB is already in Railway US. |
| Account | Shared AWS account 545408112625 (Benyany) | A new Filsa-only B2 account. The script STOPs if any bucket already exists. |
| Scripts | aws_provision.sh / aws_locktest.sh | b2_provision.sh / b2_locktest.sh (the AWS scripts are kept but no longer used) |
| Runner key | IAM user, PutObject + PutObjectRetention on 3 prefixes, retention ≤ 396 days | B2 app key restricted to the bucket and prefix filsa/: writeFiles, writeFileRetentions only |
| Deny list | Bucket policy denies Get/List/Delete/Bypass/config | The key does not have the listFiles, readFiles, deleteFiles, bypassGovernance, listBuckets, writeBuckets, writeBucketRetentions or key capabilities |
| Lifecycle | S3 rules + delete-marker cleanup | B2 rules: daily hide 36 d, monthly hide 396 d, locktest hide 2 d, each then deleted 1 d after hiding. Locked versions can't be removed before their lock ends. |
| Cost control | AWS Budget (alert only) | Caps & Alerts at USD 0/day for storage, download and transactions: a real hard cap (owner sets it in the web UI) |
| Encryption | SSE-S3 + bucket key | SSE-B2 (AES-256) + age client-side encryption (unchanged) |
| Runner upload | s3api put-object + SHA-256 checksum | Same call with --endpoint-url and Content-MD5 (backup_run.sh upload(); Dockerfile adds openssl) |

**Known limit (state it, don't hide it):** B2 can't cap how long a write key may lock an object, as the IAM `≤ 396` condition did. The runner key can only lengthen a lock on its own uploads. It can never shorten a lock, delete an object or read anything. The worst case is storage cost, which the USD 0 cap bounds. Safeguard 2 ("cannot extend retention beyond policy") is therefore only PARTLY met. That is a residual risk for the owner to accept.

**Second residual risk:** a leaked runner key could fill the free 10 GB with Compliance-locked junk. Nothing could remove that junk before its lock ends, and the USD 0 cap would then block real backups. The backup failure ping would detect it; recovery = a new bucket or a new account.

**Run rules:**
- The locktest's 18 checks are fixed before the run (verifier Addendum 43, R1–R3). No test changes after a run without verifier review.
- If T1 or T2 fails for a missing capability, STOP and bring it to the verifier. Never add listFiles, readFiles, deleteFiles or bypassGovernance.

**Restore note:** a large emergency restore may need the USD 0 download cap lifted first (Caps & Alerts). That step is part of the restore procedure.
The runner key can hide a file (an unversioned delete; locktest T18 = ALLOWED-HIDE). A restore must therefore list VERSIONS with an admin key (list-object-versions), never the latest view, and take the locked version.
**Restore locale (verifier BK-3, 14 Dec):** a disaster restore goes to a server with the production locale (en_US.utf8, glibc) so text ordering and indexes behave as in production. The Mac rehearsal (macOS locale) is a verification restore only. fingerprint.sql v2 (SET TimeZone='UTC', COLLATE "C" on every hash ORDER BY) makes the check itself locale- and TimeZone-independent.

**Recovery coverage beyond PostgreSQL (safeguard 12, unchanged):** the backup covers the database only. Uploaded receipts and statements stay in Wasabi/Bunny, and Railway variables and secrets are not in it.

## Owner steps (web UI, about 5 minutes)
1. Sign up for B2 Cloud Storage. Done 13:32Z; the account is in US East (kept).
2. Turn on two-step sign-in.
3. Caps & Alerts: storage, download and transactions at USD 0/day; alert email.
4. Application Keys: `filsa-setup`, all buckets, read and write, 86400 seconds.
5. At the Mac: copy `keyID:applicationKey`, then `mkdir -p ~/.filsa-backup && pbpaste > ~/.filsa-backup/b2-setup-key.txt && pbcopy < /dev/null`.

## Execution (after his new L3a line)
1. Mac: `brew install b2-tools` (free). Check `b2 version` is ≥ 4.
2. Mac: `EXPECT_REGION=us-east bash b2_provision.sh` → readback (bucket JSON, key list) and an R2 STOP unless the runner key is exactly writeFiles,writeFileRetentions on this bucket with prefix filsa/. No secret is printed.
3. Mac: `bash b2_locktest.sh` → 18 checks, `LOCKTEST RESULT PASS`.
4. Runner repo: commit the changed backup_run.sh + Dockerfile. Cloud repins the Railway service to that sha (staged:false).
5. Runner variables (staged:false, skipDeploys):
   - S3_BUCKET, S3_ENDPOINT, AWS_REGION (B2 region from the endpoint, us-east-00N), AGE_RECIPIENT.
   - AWS_ACCESS_KEY_ID and AWS_SECRET_ACCESS_KEY come from runner-key.json via the Railway CLI on the Mac, with no echo. Then `rm -P` the file.
6. Owner sets the filsa_backup password as in the package (unchanged). The Mac loads it as PGPASSWORD.
7. RUN_MODE=probe, one run. Capture the probe. Then RUN_MODE=off.
8. Before and after each step: staged 867c0055, API deployment 2f81620c, c493232d.
9. Mac: `rm -P ~/.filsa-backup/b2-setup-key.txt`. The owner deletes the `filsa-setup` key in B2, or it expires after 1 day.

## Lines
**L3a (new, replaces the AWS line):**
`Go: L3a backup provisioning on Backblaze B2 (US East) instead of AWS, as in the B2 addendum to L3_PACKAGE_14DEC.md: create the private bucket with Object Lock, the upload-only runner key, the synthetic lock test, and connect the Railway backup runner with its schedule disabled. Perform one private-network database probe without exporting production data. I accept two residual risks: the runner key can lock its own uploads for longer than policy (safeguard 2 only partly met), and a leaked runner key could fill the free 10 GB with locked junk that blocks backups until a new bucket or account is made.`

**L3b (not authorized; updated):**
`Go: L3b first encrypted production backup as in L3_PACKAGE_14DEC.md and its B2 addendum: use Compliance retention per backup (daily copies locked 35 days and monthly copies locked 395 days, which nobody, including me, can shorten or delete, even for a customer deletion request), run one backup that copies all client data off Railway to my Backblaze B2 bucket in US East (stored in the United States, outside Bahrain) with the schedule still off, restore it on the Mac in an encrypted image and verify it, test the backup success, failure and recovery emails, then delete the restore.`

**L3c (unchanged):** `Go: L3c turn on the daily 02:30 Bahrain backup schedule for filsa-backup-runner.`
