-- L3a probe as the REAL filsa_backup login from the runner. Output: booleans and counts only.
\pset pager off
\echo == identity
SELECT current_user AS login, session_user, current_database() AS db, inet_server_addr() AS server_addr,
       (SELECT ssl FROM pg_stat_ssl WHERE pid = pg_backend_pid()) AS ssl,
       (SELECT version FROM pg_stat_ssl WHERE pid = pg_backend_pid()) AS tls,
       (SELECT system_identifier FROM pg_control_system())::text AS sysid,
       current_setting('default_transaction_read_only') AS read_only_default;
SELECT (:'expect_sysid' = '' OR (SELECT system_identifier FROM pg_control_system())::text = :'expect_sysid') AS sysid_ok \gset
\if :sysid_ok
\else
  DO $$ BEGIN RAISE EXCEPTION 'STOP: server identity differs from the pinned value'; END $$;
\endif
\echo == effective read permissions (counts only)
SELECT count(*) FILTER (WHERE has_table_privilege(c.oid,'SELECT')) AS readable, count(*) AS total
FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='public' AND c.relkind IN ('r','p','S');
SELECT count(*) AS migrations FROM _prisma_migrations WHERE finished_at IS NOT NULL AND rolled_back_at IS NULL;
\echo == refusals (each must print PASS); read-only default switched OFF first so the PRIVILEGES are what refuses
SET default_transaction_read_only = off;
DO $$
DECLARE r text := '';
BEGIN
  BEGIN EXECUTE 'CREATE TABLE public.l3a_probe(x int)'; r := r||'FAIL create; '; EXCEPTION WHEN insufficient_privilege THEN r := r||'PASS create refused; '; END;
  BEGIN EXECUTE 'INSERT INTO _prisma_migrations(id,checksum,migration_name,started_at) VALUES (''p'',''p'',''p'',now())'; r := r||'FAIL insert; '; EXCEPTION WHEN insufficient_privilege THEN r := r||'PASS insert refused; '; END;
  BEGIN EXECUTE 'UPDATE _prisma_migrations SET logs=logs WHERE false'; r := r||'FAIL update; '; EXCEPTION WHEN insufficient_privilege THEN r := r||'PASS update refused; '; END;
  BEGIN EXECUTE 'DELETE FROM _prisma_migrations WHERE false'; r := r||'FAIL delete; '; EXCEPTION WHEN insufficient_privilege THEN r := r||'PASS delete refused; '; END;
  BEGIN PERFORM lo_create(0); r := r||'FAIL lo_create; '; EXCEPTION WHEN insufficient_privilege THEN r := r||'PASS lo_create refused; '; END;
  BEGIN EXECUTE 'CREATE ROLE l3a_probe'; r := r||'FAIL create role; '; EXCEPTION WHEN insufficient_privilege THEN r := r||'PASS create role refused; '; END;
  BEGIN EXECUTE 'SET ROLE filsa_owner'; r := r||'FAIL set role; '; EXCEPTION WHEN insufficient_privilege THEN r := r||'PASS set role refused; '; END;
  BEGIN PERFORM pg_read_file('postgresql.conf'); r := r||'FAIL read file; '; EXCEPTION WHEN insufficient_privilege THEN r := r||'PASS read file refused; '; END;
  RAISE NOTICE '%', r;
  IF r LIKE '%FAIL%' THEN RAISE EXCEPTION 'STOP: a refusal check failed'; END IF;
END $$;
\echo == probe sql end OK
