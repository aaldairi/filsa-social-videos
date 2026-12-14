# L3a / L3b package (prepared 14 Dec 2026 ~11:40Z on his 11:29Z message; NOTHING provisioned)
Context: L2 done 11:18Z (verifier Addendum 39). Design = BACKUP_LOGIN_PLAN.md v3 §2–9 + Step 3/4.
Files here (SHA256SUMS): Dockerfile, pg17_root_ca.crt (the database's public root CA, no key;
SHA-256 16:B4:CF:8F…B8:46, valid to 29 Dec 2028; read on the Mac), entrypoint.sh (RUN_MODE off | probe | failtest | backup),
probe.sql, backup_run.sh (runner copy: per-object COMPLIANCE lock + SHA-256 checksum),
fingerprint.sql, aws_provision.sh, aws_locktest.sh. Restore: ../backup-l3/restore_verify.sh +
mac_encrypted_workdir.sh (unchanged).

## Merged with the Mac's read-only findings (one plan, not two)
- Server identity: the runner uses `sslmode=verify-full` against the pinned database root CA
  (certificate names filsa-business-pg17.railway.internal) + SCRAM channel binding + pinned sysid.
  Tested: right CA + right name → PASS; wrong name → refused; wrong CA → refused (ca_pin_test.out).
- AWS account 545408112625 is the one Benyany also uses. Only new, separately named resources
  are created (bucket, IAM user, budget); nothing of Benyany is read or changed. He signs in with
  an SSO/IAM admin profile, not the root user.
- DB 31 MB; no TCP proxy on the database; the Mac has FileVault on and PostgreSQL 17.
- Scheduling is split out: L3b runs ONE backup with the schedule still off; the daily schedule
  is its own line L3c after L3b passes. (Supersedes the Mac's earlier draft on branch
  ops/l3-prep-20261214, which is kept only as reference and is not used.)

## Tested in the cloud (PG16, synthetic rows only; test-evidence/)
- probe as the real filsa_backup login over TLS 1.3 + SCRAM channel binding: 139/139 readable;
  with read-only default switched OFF, CREATE/INSERT/UPDATE/DELETE/lo_create/CREATE ROLE/SET ROLE
  filsa_owner/pg_read_file all refused by privilege; third connection refused (limit 2) → exit 0.
  Wrong sysid → STOP exit 3; wrong password → exit 2; no password → STOP exit 2; RUN_MODE=off →
  nothing done.
- backup mode → 2 objects via s3api put-object, COMPLIANCE, retain +35 days, SHA-256 checksum;
  restore_verify on that pair → RESULT PASS (all fingerprints, migrations, ledger, trial balance).
- AWS scripts: syntax only (no AWS here). The lock test is the live proof at L3a.

## Owner actions (his, before or during L3a; Claude never types or sees secrets)
1. **AWS**: an AWS account he controls; Bahrain region me-south-1 enabled (free, console:
   Account → AWS Regions); he signs in on the Mac (`aws configure sso` or `aws login`). AWS CLI v2
   on the Mac (Homebrew install if missing, part of the L3a line).
2. **age key** (Mac, he runs it): `age-keygen -o ~/.filsa-backup/age-key.txt` → keeps the secret
   key passphrase-encrypted (`age -p`), on the external SSD and on paper; the public key
   (age1…, not secret) goes to the runner. Independent of Railway and AWS.
3. **filsa_backup password** (after L3a provisioning, before the probe): he runs
   `openssl rand -base64 32 | pbcopy` (never shown), then in his own Terminal:
   `railway ssh --service filsa-business-pg17` → `psql -U postgres -d filsa_business` →
   `\password filsa_backup` and pastes twice (psql hashes it client-side; never in server logs or
   history). Then says "copied" and the Mac loads it into the runner's PGPASSWORD (below) and
   clears the clipboard. He also stores it in his keychain.
4. **GitHub/Railway access**: the Railway GitHub app must see the new private repo
   aaldairi/filsa-backup-runner (Railway asks once if the app is limited to selected repos).

## L3a (his line) – provisioning + synthetic lock test + runner→DB probe, no export
Before and after (cloud reads): API deployment 2f81620c = c9562517 (or the release sha), staged
patch 867c0055 (changeCount 3, updatedAt 2026-12-04T08:08:56Z), c493232d locked. Any change → STOP.
1. Repo: create private aaldairi/filsa-backup-runner with the files above (no secrets in git).
2. AWS (Mac, his sign-in): `ALERT_EMAIL=… bash aws_provision.sh` → bucket
   filsa-backup-me-south-1-<random 8 hex> (name kept in ~/.filsa-backup/bucket-name; no account
   id in the name), tagged purpose=filsa-backup (Object Lock + versioning, SSE-S3, public access blocked,
   TLS-only policy, lifecycle daily 36 d / monthly 396 d / locktest 2 d, explicit deny of
   Get/List/Delete/bypass/bucket changes for the runner), IAM user filsa-backup-runner
   (PutObject + PutObjectRetention on filsa/daily|monthly|locktest/* only), access key into
   ~/.filsa-backup/runner-key.json (600, never printed), AWS Budget USD 5 **filtered on the tag
   purpose=filsa-backup** (the account is shared with Benyany, so an account-wide budget would
   mean nothing), email at 80 % actual / 100 % forecast. **A budget only alerts; it does not cap
   or stop spending.** The cost-allocation tag can take up to 24 h to become active in Billing.
   Default retention during L3a: GOVERNANCE 1 day.
3. `bash aws_locktest.sh` (synthetic bytes only): runner PUT ok; runner GET, LIST, DELETE and PUT
   outside the prefix → AccessDenied; object shows GOVERNANCE; admin delete of the locked version
   and retention shortening → AccessDenied; admin read-back byte-equal. Then a 4 KB synthetic
   object with **COMPLIANCE, 1 day**: admin delete of that version, retention shortening and
   delete with the bypass-governance header → all AccessDenied. Both expire via lifecycle.
4. Railway service `filsa-backup-runner` in this project/environment, created with
   **staged:false**, and every variable set with staged:false + skipDeploys; **accept-deploy is
   never used**; staged 867c0055 and the API deployment read before and after each step:
   source = the new repo (Dockerfile), no domain, no volume, no cron, restart policy NEVER,
   1 replica. Plain variables: RUN_MODE=off, PGHOST=filsa-business-pg17.railway.internal,
   PGPORT=5432, PGUSER=filsa_backup, PGDATABASE=filsa_business, EXPECT_SYSID=7691051430931501090,
   S3_BUCKET=<bucket>, AWS_REGION=me-south-1, AGE_RECIPIENT=<his public key>. First deploy prints
   "runner disabled" and exits (no connection).
5. Secrets by the Mac without display (Railway CLI, `--skip-deploys`, value from the clipboard or
   the key file, never in argv echo/logs/history): PGPASSWORD (owner action 3),
   AWS_ACCESS_KEY_ID / AWS_SECRET_ACCESS_KEY (from runner-key.json, then the file is deleted),
   OPS_BACKUP_PING_URL later at M1. After each save: staged patch read again (unchanged, and the
   variable must NOT appear as a staged change; if it does → STOP, nothing applied).
6. **Runner→DB proof**: set RUN_MODE=probe, redeploy the runner once → probe output (counts and
   booleans only) from the runner's own private-network connection: identity (login filsa_backup,
   server addr private, ssl t, TLSv1.3, sysid = pinned), 138/138 readable, every refusal PASS,
   third connection refused. Then RUN_MODE=off again. Nothing is dumped or uploaded.
7. Cost check: AWS bill/Budget page and Railway usage read after 24 h; expected < USD 1/month.

## L3b (his separate line) – first encrypted production backup + restore proof
1. Bucket default retention → COMPLIANCE 35 days. **What Compliance means:** each daily copy is
   locked for 35 days and each first-of-month copy for the monthly length he chooses (default 395
   days ≈ 13 months). During that time **nobody can shorten the lock or delete the copy: not him,
   not an AWS administrator, not the AWS root user, and not even to honour a customer's deletion
   request**; a customer's data leaves the backups only when the last locked copy holding it
   expires. Monthly length: HIS CHOICE 14 Dec 11:44Z = 395 days (MONTHLY_LOCK_DAYS=395).
2. RUN_MODE=backup with NO cron; one run started at once (one redeploy); then RUN_MODE=off.
3. Admin read-back (Mac): head-object both keys → COMPLIANCE + dates; download; restore_verify.sh
   on the Mac inside the encrypted APFS image (mac_encrypted_workdir.sh) → PASS lines only:
   ciphertext hash, decrypt, restore, table list, every row count, catalog fingerprints,
   constraints validated, migration history identical (79 after the release / 77 before) and
   none unfinished, 0 unbalanced journal entries, identical trial-balance hash. The restore is
   then detached and deleted. Verifier checks the PASS output.
4. Notifications (Healthchecks `filsa-backup`, period 1 day, grace 2 h): first success → UP
   email; RUN_MODE=failtest once → DOWN ("fail") email; next successful run → UP (recovery)
   email; missing backup proven by the synthetic check in M2. Inbox arrival times recorded.
5. Keep c493232d locked; API deployment and staged 867c0055 read before/after.

## L3c (his separate line, only after L3b passes the verifier)
RUN_MODE=backup and cron `30 23 * * *` (02:30 Bahrain) on filsa-backup-runner; the next day's run
and the Healthchecks UP email are recorded.

## Lines (typed in this thread)
- L3a: `Go: L3a backup provisioning as in L3_PACKAGE_14DEC.md: create the private repo filsa-backup-runner, the AWS Bahrain bucket, write-only key and USD 5 budget, the synthetic Object Lock test, and the filsa-backup-runner service with its schedule off, then one probe run from the runner to the database with no export. Monthly cost under USD 5.`
- L3b: `Go: L3b first encrypted production backup as in L3_PACKAGE_14DEC.md: switch the bucket to Compliance retention (daily copies locked 35 days and monthly copies locked 395 days, which nobody, including me and AWS root, can shorten or delete, even for a customer deletion request), run one backup that copies all client data off Railway to my AWS Bahrain bucket with the schedule still off, restore it on the Mac in an encrypted image and verify it, test the backup success, failure and recovery emails, then delete the restore.`
- L3c: `Go: L3c turn on the daily 02:30 Bahrain backup schedule for filsa-backup-runner.`

## His 11:48Z L3a safeguards → where each is met (added before execution)
1. Benyany isolation: only new resources named filsa-backup-*; the scripts never list, read or
   change other buckets, users or budgets; STOP if a same-named resource exists.
2. Runner storage permissions: identity policy PutObject + PutObjectRetention on the 3 prefixes
   only, with condition `s3:object-lock-remaining-retention-days ≤ 396` (IfExists: a PUT without lock headers gets the bucket default); bucket policy explicitly
   denies the runner Get/List/Delete/BypassGovernance/PutBucket*/lifecycle/lock config. Live
   tests: GET, LIST, DELETE, PUT outside prefix, retention 500 d, retention extension, lock and
   lifecycle change, bypass delete → all AccessDenied; plus an IAM policy-simulator table.
3. Lifecycle: current versions expire (daily 36 d, monthly 396 d, locktest 2 d), noncurrent
   versions 1 day after becoming noncurrent, expired delete markers removed, incomplete uploads
   aborted after 1 day; printed in full by the lock test.
4. Synthetic data only (random bytes, throwaway age key); GOVERNANCE 1 d and COMPLIANCE 1 d test
   objects only; bucket default stays GOVERNANCE 1 d; production Compliance NOT enabled.
   Retention dates printed.
5./6. Probe from the runner: verify-full + pinned CA + channel binding + EXPECT_SYSID
   7691051430931501090; readable count compared with the live schema count read in the same
   probe (138 at 77 migrations today).
7. Runner source pinned: Railway source = the new repo at the exact verified commit (commitSha
   pin, like the API), auto-deploy off; the commit sha is recorded and its tree compared with
   these files' checksums.
8. Secrets: values move clipboard/file → Railway CLI without echo, history off; runner-key.json is
   deleted (`rm -P`) after loading and after the lock test; the age secret key never leaves his
   custody; nothing in git, logs or chat.
9. c493232d locked; API deployment and staged 867c0055 read before/after every Railway step.
10. RUN_MODE=off and no cron after the probe (read back).
11. Cost: S3 ≈ USD 0.02/month (0.7 GB at USD 0.025/GB, me-south-1), requests ≈ 0, runner ≈
    USD 0.20/month at most (minutes per day, no volume) → < USD 1/month; confirmed on the AWS
    Budget page and Railway usage after 24 h. A budget alerts only, it never caps spending.
12. Recovery coverage: this backs up the PostgreSQL database only. NOT included: receipt,
    invoice, document and statement files in Bunny storage; Railway variables (APP_AES_KEY_B64,
    SNAPSHOT_SIGNING_KEY, JWT_SECRET, provider keys); Firebase, Meta/WhatsApp, Gmail Pub/Sub,
    Bunny settings; code and builds (GitHub/stores). Full application recovery also needs those;
    a media backup is a separate later decision.

## L3b recovery-notification test: no second production export
Success = the L3b backup's ping (UP). Failure = RUN_MODE=failtest (sends /fail only, touches no
database or storage) → DOWN. Recovery = a synthetic success ping sent by hand to the same check
(curl of the ping URL, no backup) → UP. So L3b needs exactly one production export.
