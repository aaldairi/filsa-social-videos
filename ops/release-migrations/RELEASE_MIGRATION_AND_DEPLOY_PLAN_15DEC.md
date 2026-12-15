# Final release: migration and deploy plan (15 Dec 2026)

Status: PREPARED. Nothing applied or deployed. Each step runs only on
Abdulla's own line, typed in the release thread. Verifier Addendum 50:
accepted with R-MIG-1 (backup-login read check, now in), R-MIG-2, R-MIG-3.

## 1. Locked candidate (verifier Addendum 49)
| | Value |
|---|---|
| Backend | develop **c90f7ccbaf5c1b890aebd1d9125ca1505022ecf2**, tree ff04547f (= PR 495 head 7f0dcbc7, CI 9/9) |
| App | release line **04cfcd264f8b8409faa6b346887dbde6ae7d6738**, tree c316f33a (1.0.40+152) |
| Production now | deployment 2f81620c = c95625173edda5d9c691aaf964093f98106b6d7a (RC2) = rollback target |
| Migrations | repo 79 at c90f7ccb; production 77 (L1 q8, 14 Dec). Release adds exactly 2 |

## 2. Preflight snapshot (cloud, read-only Railway API, 15 Dec ~10:25Z)
| Check | Required | Now |
|---|---|---|
| Running deployment | 2f81620c, c9562517, SUCCESS | yes |
| Staged changes | only 867c0055, 3 mayabot-api source changes | yes, updatedAt 2026-12-04T08:08:56Z, not destructive |
| Backup under 24 h | Railway daily AND B2 nightly | Railway da378a61 14 Dec 19:01:09Z (854 MB; under 24 h until 15 Dec 19:01Z). B2 filsa/daily/filsa-20261214T233139Z, BACKUP OK (under 24 h until 15 Dec 23:31Z). c493232d still locked (expiresAt null) |
| Re-read | immediately before the migration line runs, and again before the deploy | (PROC-1: never afterwards as a substitute) |
R-MIG-2: run the migration before 15 Dec 19:01Z, or list the 15 Dec Railway daily first.

## 3. Migration step (Mac; his line)
Line: `Go: apply production migrations 20261210090000_ai_spend_global_daily then 20261214090000_users_fcm_token_device_id.`
- Files (this folder; delivered to the Mac by git, social-videos branch claude/project-thread-e8ugak, path ops/release-migrations/):
  - release_apply.sql 0848418b… : the two migration.sql files verbatim (2f7c9005… / a3528e35…), one transaction.
  - vat_underclaim_preflight.sql 11e9cf7d… : read-only, aggregate counts (his 14 Dec 06:05Z approval). Unchanged from 14 Dec.
  - run_on_mac.sh: same transport as L1/L2/H3 (railway ssh into pg17 439bbcff, psql as postgres, stdin; never the API container).
- Guards (STOP = ROLLBACK, nothing changed): database filsa_business; local socket or TLS only; roles filsa_owner, filsa_app and filsa_backup exist; users owned by filsa_owner; _prisma_migrations = 77, 0 unfinished, latest = 20261203110000_ai_spend_platform_daily; neither release migration recorded; table and column absent. lock_timeout 5 s, statement_timeout 60 s.
- DDL runs as SET LOCAL ROLE filsa_owner (owner of every table, as the 77). Then 2 rows into _prisma_migrations with the sha256 checksums (as Prisma; a later migrate deploy skips them).
- POST inside the same transaction: table owner filsa_owner; filsa_app has SELECT/INSERT/UPDATE and not DELETE/TRUNCATE; R-MIG-1: filsa_backup can SELECT the new table (L2 default privileges for filsa_owner) and cannot INSERT/UPDATE/DELETE/TRUNCATE it, and still reads every table and sequence in public (tonight's 23:30Z pg_dump runs as filsa_backup); column text, nullable, no default, 0 values; 79 rows, 0 unfinished. Any miss = ROLLBACK.
- Tested on local PG 17.12 with the 77 migrations of c9562517 applied as filsa_owner (test-evidence/):
  - t1 positive: 77 → 79, table + column + grant, "RELEASE MIGRATIONS APPLIED";
  - t2 rerun on the migrated DB: STOP (79 rows), unchanged;
  - t3 76 recorded: STOP, nothing created;
  - t4 grant removed: POST STOP, full rollback (77, no table, no column);
  - t5 L2 default privilege revoked: POST STOP (filsa_backup cannot read), full rollback;
  - t6 no filsa_backup role: guard STOP.
  All with L2 v3 (l2_backup_login.sql as run in production) applied to the test base first (t0).
- Effect: one new empty table; one catalog-only nullable column on users (brief ACCESS EXCLUSIVE lock, no rewrite). RC2 ignores both.

## 4. Deploy step (cloud thread is the only deployer; his line)
Line: `Go: deploy c90f7ccbaf5c1b890aebd1d9125ca1505022ecf2 to production.`
- Only after step 3 printed RELEASE MIGRATIONS APPLIED (without the table every AI call is refused 503).
- Before: re-read the running deployment (2f81620c / c9562517), staged patch 867c0055 unchanged, backups.
- Action: connect-service-source on filsa-business-hosting (86238804), repo develop, commitSha c90f7ccb…, staged:false (the same call as the RC2 deploy). No variable change, no accept-deploy, nothing on any other service.
- After: the new deployment's commitHash = c90f7ccb, SUCCESS; 2f81620c REMOVED; source pinned; 867c0055 unchanged.
- R-MIG-3: before the deploy, read RC2's boot lines (scheduled-jobs state, maintenance state) from 2f81620c; after, require the same scheduled-jobs and maintenance state, and the runtime-limits line = global USD 10 / 5,000 calls, business 5, no-business 2, CFO Voice 2.
- 15-minute watch: 0 error logs; AI_BUDGET_UNAVAILABLE 0; health 200 on api.filsa.ai; 5xx 0.
- Rollback (code only; agreed): redeploy 2f81620c by its deploymentId. Migrations stay; nothing done to push-token owners at the rollback (RELEASE_MIGRATIONS.md, two-pass reset only before any later redeploy). Trigger: any High/Critical finding, boot failure, or AI 503 storm. Never c1781c8f.

## 5. After the deploy (each on its own line)
Builds 152 iOS + Android from 04cfcd26, internal only, with SHA256 of each artifact; post-deploy server checks; Gate B (GATE_B_BUILD_152_FINAL.md); H3 in-app edits after the re-check; monitoring vars in one line.
