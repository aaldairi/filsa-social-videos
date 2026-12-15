-- Phase 5 final release: apply the two release migrations to production by
-- hand, exactly as Prisma would, and record them in _prisma_migrations with
-- the same checksums (sha256 of migration.sql), so a later
-- `prisma migrate deploy` skips them.
--
-- Source: aaldairi/filsa-business-backend develop c90f7ccbaf5c1b890aebd1d9125ca1505022ecf2
-- (tree ff04547f). The two blocks below are the migration.sql files verbatim.
--
-- Run: inside the DB service filsa-business-pg17 (railway ssh, NOT the API
-- container), psql as postgres over the local unix socket, file on stdin:
--   psql "postgresql:///filsa_business?user=postgres" -X -v ON_ERROR_STOP=1 < release_apply.sql
-- One transaction. Any STOP or error = ROLLBACK, nothing changed.
-- Adds one table and one nullable column; no existing row is read or changed.

\set ON_ERROR_STOP on
\pset pager off
SET TimeZone = 'UTC';

-- PRE (read-only): where we are and what is there.
SELECT 'PRE' AS step, current_database() AS db, current_user AS usr,
       coalesce(host(inet_server_addr()), 'local-socket') AS transport,
       current_setting('server_version') AS pg,
       (SELECT count(*) FROM _prisma_migrations) AS migrations,
       (SELECT count(*) FROM _prisma_migrations WHERE finished_at IS NULL AND rolled_back_at IS NULL) AS unfinished,
       (SELECT max(migration_name) FROM _prisma_migrations) AS latest,
       (SELECT count(*) FROM users) AS users_rows;

BEGIN;
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

DO $guard$
DECLARE n int;
BEGIN
  IF current_database() <> 'filsa_business' THEN
    RAISE EXCEPTION 'STOP: database is %, expected filsa_business', current_database();
  END IF;
  IF inet_server_addr() IS NOT NULL AND NOT coalesce((SELECT ssl FROM pg_stat_ssl WHERE pid = pg_backend_pid()), false) THEN
    RAISE EXCEPTION 'STOP: plain network connection (use the local socket or TLS)';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'filsa_owner')
     OR NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'filsa_app')
     OR NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'filsa_backup') THEN
    RAISE EXCEPTION 'STOP: role filsa_owner, filsa_app or filsa_backup missing';
  END IF;
  IF (SELECT pg_get_userbyid(relowner) FROM pg_class WHERE oid = 'public.users'::regclass) <> 'filsa_owner' THEN
    RAISE EXCEPTION 'STOP: users is not owned by filsa_owner';
  END IF;
  SELECT count(*) INTO n FROM _prisma_migrations;
  IF n <> 77 THEN
    RAISE EXCEPTION 'STOP: _prisma_migrations has % rows, expected 77', n;
  END IF;
  IF EXISTS (SELECT 1 FROM _prisma_migrations WHERE finished_at IS NULL AND rolled_back_at IS NULL) THEN
    RAISE EXCEPTION 'STOP: a failed or unfinished migration is recorded';
  END IF;
  IF (SELECT max(migration_name) FROM _prisma_migrations) <> '20261203110000_ai_spend_platform_daily' THEN
    RAISE EXCEPTION 'STOP: latest recorded migration is %, expected 20261203110000_ai_spend_platform_daily',
      (SELECT max(migration_name) FROM _prisma_migrations);
  END IF;
  IF EXISTS (SELECT 1 FROM _prisma_migrations WHERE migration_name IN
       ('20261210090000_ai_spend_global_daily', '20261214090000_users_fcm_token_device_id')) THEN
    RAISE EXCEPTION 'STOP: a release migration is already recorded';
  END IF;
  IF to_regclass('public.ai_spend_global_daily') IS NOT NULL THEN
    RAISE EXCEPTION 'STOP: ai_spend_global_daily already exists';
  END IF;
  IF EXISTS (SELECT 1 FROM information_schema.columns
              WHERE table_schema = 'public' AND table_name = 'users' AND column_name = 'fcm_token_device_id') THEN
    RAISE EXCEPTION 'STOP: users.fcm_token_device_id already exists';
  END IF;
END
$guard$;

SET LOCAL ROLE filsa_owner;

-- ===== 20261210090000_ai_spend_global_daily (sha256 2f7c9005057005d3cb7fa39ed95c2b3ab4e0ba7ae7c7caee72215d225e1219aa) =====
-- Aggregate daily AI spend ceiling (Phase 5 finding V3-10, src/common/ai/ai-spend-global.ts).
--
--   ai_spend_global_daily  one row per Bahrain calendar day for EVERY metered
--                          model call: each business's calls, the calls with
--                          no business, and every CFO Voice turn and dictation
--                          call. The calls made, the calls refused at the
--                          global ceiling, the tokens and the provider cost in
--                          micro-USD (USD 1 = 1 000 000). Reserved in the same
--                          transaction as the call's own allowance, settled to
--                          the reported cost. Counts and money only: no
--                          prompt, no answer, no business, no financial figure.
--
-- New table only; nothing existing changes. The API never deletes rows.
-- MUST be applied before code that reads it is deployed: without it every AI
-- call is refused (503, fail closed).

CREATE TABLE ai_spend_global_daily (
  day              date NOT NULL,
  calls            integer NOT NULL DEFAULT 0,
  refused          integer NOT NULL DEFAULT 0,
  input_tokens     bigint NOT NULL DEFAULT 0,
  output_tokens    bigint NOT NULL DEFAULT 0,
  spent_micro_usd  bigint NOT NULL DEFAULT 0,
  updated_at       timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT ai_spend_global_daily_pkey PRIMARY KEY (day),
  CONSTRAINT ai_spend_global_daily_counts_valid
    CHECK (calls >= 0 AND refused >= 0 AND input_tokens >= 0
           AND output_tokens >= 0 AND spent_micro_usd >= 0)
);

GRANT SELECT,INSERT,UPDATE ON ai_spend_global_daily TO filsa_app;

-- ===== 20261214090000_users_fcm_token_device_id (sha256 a3528e35a2699bc512e406579030c3112b2b8a034494f33d2208b5412ecdc5fc) =====
-- Audit D55: which device registered the account's push token
-- (src/modules/users/postgres/pg-users.repository.ts, auth.service logout).
--
-- One nullable column; nothing existing changes, no row is rewritten, no
-- data is copied. Signing out of one phone then clears the push token only
-- when that phone registered it. NULL (every token stored before this
-- migration, owner unknown) is cleared only when the device signing out is
-- the account's last signed-in device, until a phone registers again.
-- Code before D55 (RC2) never reads it. Code with D55 tolerates its absence.

ALTER TABLE users ADD COLUMN fcm_token_device_id text;

RESET ROLE;

INSERT INTO _prisma_migrations
  (id, checksum, finished_at, migration_name, logs, rolled_back_at, started_at, applied_steps_count)
VALUES
  (gen_random_uuid()::text, '2f7c9005057005d3cb7fa39ed95c2b3ab4e0ba7ae7c7caee72215d225e1219aa', now(), '20261210090000_ai_spend_global_daily', NULL, NULL, now(), 1),
  (gen_random_uuid()::text, 'a3528e35a2699bc512e406579030c3112b2b8a034494f33d2208b5412ecdc5fc', now(), '20261214090000_users_fcm_token_device_id', NULL, NULL, now(), 1);

-- POST, inside the transaction: anything unexpected rolls everything back.
DO $post$
BEGIN
  IF (SELECT pg_get_userbyid(relowner) FROM pg_class WHERE oid = 'public.ai_spend_global_daily'::regclass) <> 'filsa_owner' THEN
    RAISE EXCEPTION 'STOP: ai_spend_global_daily not owned by filsa_owner';
  END IF;
  IF NOT (has_table_privilege('filsa_app', 'public.ai_spend_global_daily', 'SELECT')
      AND has_table_privilege('filsa_app', 'public.ai_spend_global_daily', 'INSERT')
      AND has_table_privilege('filsa_app', 'public.ai_spend_global_daily', 'UPDATE')) THEN
    RAISE EXCEPTION 'STOP: filsa_app lacks SELECT/INSERT/UPDATE on ai_spend_global_daily';
  END IF;
  IF has_table_privilege('filsa_app', 'public.ai_spend_global_daily', 'DELETE')
     OR has_table_privilege('filsa_app', 'public.ai_spend_global_daily', 'TRUNCATE') THEN
    RAISE EXCEPTION 'STOP: filsa_app may delete from ai_spend_global_daily';
  END IF;
  -- R-MIG-1: the nightly backup (pg_dump as filsa_backup) must read the new
  -- table, through the L2 default privileges for filsa_owner, and never write it.
  IF NOT has_table_privilege('filsa_backup', 'public.ai_spend_global_daily', 'SELECT') THEN
    RAISE EXCEPTION 'STOP: filsa_backup cannot read ai_spend_global_daily (L2 default privileges missing)';
  END IF;
  IF has_table_privilege('filsa_backup', 'public.ai_spend_global_daily', 'INSERT')
     OR has_table_privilege('filsa_backup', 'public.ai_spend_global_daily', 'UPDATE')
     OR has_table_privilege('filsa_backup', 'public.ai_spend_global_daily', 'DELETE')
     OR has_table_privilege('filsa_backup', 'public.ai_spend_global_daily', 'TRUNCATE') THEN
    RAISE EXCEPTION 'STOP: filsa_backup may write ai_spend_global_daily';
  END IF;
  IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
              WHERE n.nspname = 'public' AND c.relkind IN ('r','p','S')
                AND NOT has_table_privilege('filsa_backup', c.oid, 'SELECT')) THEN
    RAISE EXCEPTION 'STOP: filsa_backup cannot read every table and sequence in public';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns
                  WHERE table_schema = 'public' AND table_name = 'users'
                    AND column_name = 'fcm_token_device_id' AND data_type = 'text' AND is_nullable = 'YES'
                    AND column_default IS NULL) THEN
    RAISE EXCEPTION 'STOP: users.fcm_token_device_id is not a nullable text column without default';
  END IF;
  IF (SELECT count(*) FROM _prisma_migrations) <> 79
     OR (SELECT count(*) FROM _prisma_migrations WHERE finished_at IS NULL AND rolled_back_at IS NULL) <> 0 THEN
    RAISE EXCEPTION 'STOP: _prisma_migrations is not 79 finished rows';
  END IF;
  IF EXISTS (SELECT 1 FROM users WHERE fcm_token_device_id IS NOT NULL) THEN
    RAISE EXCEPTION 'STOP: fcm_token_device_id has values';
  END IF;
END
$post$;

COMMIT;

-- AFTER (read-only).
SELECT 'AFTER' AS step,
       (SELECT count(*) FROM _prisma_migrations) AS migrations,
       (SELECT count(*) FROM _prisma_migrations WHERE finished_at IS NULL AND rolled_back_at IS NULL) AS unfinished,
       (SELECT string_agg(migration_name || ' ' || left(checksum, 8), ', ' ORDER BY migration_name)
          FROM _prisma_migrations WHERE migration_name >= '20261210') AS release_rows,
       to_regclass('public.ai_spend_global_daily') AS new_table,
       (SELECT count(*) FROM ai_spend_global_daily) AS new_table_rows,
       (SELECT pg_get_userbyid(relowner) FROM pg_class WHERE oid = 'public.ai_spend_global_daily'::regclass) AS owner,
       has_table_privilege('filsa_backup', 'public.ai_spend_global_daily', 'SELECT') AS backup_reads_it,
       (SELECT count(*) FROM users) AS users_rows,
       (SELECT count(*) FROM users WHERE fcm_token_device_id IS NOT NULL) AS device_owner_set;
SELECT 'RELEASE MIGRATIONS APPLIED' AS result;
