-- L2: create the read-only backup login filsa_backup (BACKUP_LOGIN_PLAN.md v3 section 1/1a).
-- Run as the superuser/owner admin connection used for L1, in the APP database, with
-- psql -X -v ON_ERROR_STOP=1 -v expect_db=filsa_business -v expect_migrations=77
-- Output: names, ACLs, counts, booleans only (no client data).
\set QUIET on
\pset pager off
\echo == PRE 1 identity
SELECT current_database() AS db, current_user AS admin_role, split_part(version(),' ',2) AS pg_version,
       (SELECT system_identifier FROM pg_control_system()) AS sysid,
       (SELECT ssl FROM pg_stat_ssl WHERE pid = pg_backend_pid()) AS ssl_in_use,
       (SELECT version FROM pg_stat_ssl WHERE pid = pg_backend_pid()) AS tls_version;
SELECT count(*) AS migrations_applied, max(migration_name) AS latest
FROM _prisma_migrations WHERE finished_at IS NOT NULL AND rolled_back_at IS NULL;
-- Accepted transports: TLS over the network, or a local unix socket inside the database
-- container reached through an authenticated `railway ssh` session (no network hop).
SELECT coalesce((SELECT ssl FROM pg_stat_ssl WHERE pid = pg_backend_pid()), false)
       OR inet_server_addr() IS NULL AS tls_ok,
       CASE WHEN inet_server_addr() IS NULL THEN 'local unix socket (in DB container)'
            WHEN (SELECT ssl FROM pg_stat_ssl WHERE pid = pg_backend_pid()) THEN 'TLS network'
            ELSE 'PLAIN NETWORK' END AS transport \gset
\echo transport: :transport
\if :tls_ok
\else
  DO $$ BEGIN RAISE EXCEPTION 'STOP: admin connection is plain network (neither TLS nor local socket)'; END $$;
\endif
SELECT (current_database() = :'expect_db') AS db_ok,
       ((SELECT count(*) FROM _prisma_migrations WHERE finished_at IS NOT NULL AND rolled_back_at IS NULL) = :expect_migrations) AS migrations_ok \gset
\if :db_ok
\else
  DO $$ BEGIN RAISE EXCEPTION 'STOP: wrong database'; END $$;
\endif
\if :migrations_ok
\else
  DO $$ BEGIN RAISE EXCEPTION 'STOP: migration count differs from the expected value'; END $$;
\endif
\echo == PRE 2 roles (must equal L1: filsa_app, filsa_owner, postgres + NOLOGIN books/ledger/purge; no filsa_backup)
SELECT rolname, rolcanlogin, rolsuper, rolreplication, rolbypassrls, rolconnlimit
FROM pg_roles WHERE rolname !~ '^pg_' ORDER BY 1;
SELECT NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'filsa_backup') AS no_backup_role \gset
\if :no_backup_role
\else
  DO $$ BEGIN RAISE EXCEPTION 'STOP: filsa_backup already exists'; END $$;
\endif
\echo == PRE 3 databases (L2 changes only this database; roles are cluster-wide)
SELECT datname, has_database_privilege('public', datname, 'CONNECT') AS public_connect
FROM pg_database WHERE NOT datistemplate ORDER BY 1;
\echo == PRE 4 owners of tables/sequences/views in public
SELECT pg_get_userbyid(c.relowner) AS owner, c.relkind, count(*)
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'public' AND c.relkind IN ('r','p','S','v','m') GROUP BY 1,2 ORDER BY 1,2;
\echo == PRE 5 large-object function ACLs (before)
SELECT p.oid::regprocedure AS fn, coalesce(p.proacl::text,'(default: PUBLIC EXECUTE)') AS acl
FROM pg_proc p WHERE p.proname IN ('lo_create','lo_creat','lo_from_bytea','lo_put','lo_unlink','lo_import')
  AND p.pronamespace = 'pg_catalog'::regnamespace ORDER BY 1;
SELECT r.rolname, bool_or(has_function_privilege(r.oid, 'lo_create(oid)', 'EXECUTE')) AS lo_create_before
FROM pg_roles r WHERE r.rolname IN ('filsa_app','filsa_owner') GROUP BY 1 ORDER BY 1;
SELECT count(*) AS large_objects FROM pg_largeobject_metadata;
\echo == PRE 5b ACLs (before)
SELECT datname, datacl::text FROM pg_database WHERE NOT datistemplate ORDER BY 1;
SELECT nspname, nspacl::text FROM pg_namespace WHERE nspname !~ '^pg_' AND nspname <> 'information_schema' ORDER BY 1;
SELECT pg_get_userbyid(defaclrole) AS for_role, defaclobjtype, defaclacl::text FROM pg_default_acl ORDER BY 1,2;
\echo == PRE 6 sessions
SELECT usename, count(*) FROM pg_stat_activity WHERE usename IS NOT NULL GROUP BY 1 ORDER BY 1;

\echo == CHANGE (one transaction; any failed check rolls everything back)
BEGIN;
SET LOCAL lock_timeout = '5s';
DO $$
DECLARE bad text;
BEGIN
  SELECT string_agg(DISTINCT pg_get_userbyid(c.relowner), ',') INTO bad
  FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
  WHERE n.nspname = 'public' AND c.relkind IN ('r','p','S','v','m')
    AND pg_get_userbyid(c.relowner) NOT IN ('filsa_owner','filsa_books','filsa_ledger','filsa_purge');
  IF bad IS NOT NULL THEN RAISE EXCEPTION 'STOP: unexpected table owner(s): %', bad; END IF;
END $$;
CREATE ROLE filsa_backup LOGIN INHERIT NOSUPERUSER NOCREATEDB NOCREATEROLE
  NOREPLICATION NOBYPASSRLS CONNECTION LIMIT 2 PASSWORD NULL;
ALTER ROLE filsa_backup SET default_transaction_read_only = on;
SELECT format('GRANT CONNECT ON DATABASE %I TO filsa_backup', current_database()) \gexec
GRANT USAGE ON SCHEMA public TO filsa_backup;
GRANT SELECT ON ALL TABLES IN SCHEMA public TO filsa_backup;
GRANT SELECT ON ALL SEQUENCES IN SCHEMA public TO filsa_backup;
-- default privileges for every role that owns objects in public (normally only filsa_owner)
SELECT format('ALTER DEFAULT PRIVILEGES FOR ROLE %I IN SCHEMA public GRANT SELECT ON TABLES TO filsa_backup', o),
       format('ALTER DEFAULT PRIVILEGES FOR ROLE %I IN SCHEMA public GRANT SELECT ON SEQUENCES TO filsa_backup', o)
FROM (SELECT DISTINCT pg_get_userbyid(c.relowner) AS o FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
      WHERE n.nspname = 'public' AND c.relkind IN ('r','p','S','v','m')
      UNION SELECT 'filsa_owner') x ORDER BY o \gexec
GRANT EXECUTE ON FUNCTION pg_control_system() TO filsa_backup;
REVOKE EXECUTE ON FUNCTION lo_create(oid), lo_creat(integer), lo_from_bytea(oid, bytea),
  lo_put(oid, bigint, bytea), lo_unlink(oid) FROM PUBLIC;

-- checks inside the transaction (as filsa_backup via SET ROLE)
DO $$
DECLARE n int; fails text := '';
BEGIN
  SELECT count(*) INTO n FROM pg_class c JOIN pg_namespace s ON s.oid = c.relnamespace
  WHERE s.nspname='public' AND c.relkind IN ('r','p','S') AND NOT has_table_privilege('filsa_backup', c.oid, 'SELECT');
  IF n <> 0 THEN fails := fails || format('missing SELECT on %s objects; ', n); END IF;
  SELECT count(*) INTO n FROM pg_class c JOIN pg_namespace s ON s.oid = c.relnamespace
  WHERE s.nspname='public' AND c.relkind IN ('r','p')
    AND (has_table_privilege('filsa_backup', c.oid, 'INSERT') OR has_table_privilege('filsa_backup', c.oid, 'UPDATE')
      OR has_table_privilege('filsa_backup', c.oid, 'DELETE') OR has_table_privilege('filsa_backup', c.oid, 'TRUNCATE'));
  IF n <> 0 THEN fails := fails || format('write privilege on %s tables; ', n); END IF;
  IF has_schema_privilege('filsa_backup','public','CREATE') THEN fails := fails || 'CREATE on public; '; END IF;
  IF has_database_privilege('filsa_backup', current_database(), 'CREATE') THEN fails := fails || 'CREATE on db; '; END IF;
  IF has_function_privilege('filsa_backup','lo_create(oid)','EXECUTE') THEN fails := fails || 'lo_create executable; '; END IF;
  IF NOT has_function_privilege('filsa_backup','pg_control_system()','EXECUTE') THEN fails := fails || 'no pg_control_system; '; END IF;
  -- SET ROLE filsa_owner: SET ROLE is checked against the session user (here the superuser), so
  -- it is tested by membership instead; a real login test as filsa_backup comes at L3a.
  SELECT count(*) INTO n FROM pg_roles r WHERE r.rolname <> 'filsa_backup'
    AND pg_has_role('filsa_backup', r.oid, 'MEMBER');
  IF n <> 0 THEN fails := fails || format('member of %s other roles (could SET ROLE); ', n); END IF;
  SELECT count(*) INTO n FROM pg_auth_members m WHERE m.member = 'filsa_backup'::regrole;
  IF n <> 0 THEN fails := fails || 'has role memberships; '; END IF;

  EXECUTE 'SET LOCAL ROLE filsa_backup';
  BEGIN PERFORM 1 FROM _prisma_migrations LIMIT 1; EXCEPTION WHEN OTHERS THEN fails := fails || 'cannot read _prisma_migrations; '; END;
  BEGIN EXECUTE 'CREATE TABLE public.l2_probe(x int)'; fails := fails || 'CREATE TABLE allowed; ';
    EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  BEGIN EXECUTE 'CREATE TEMP TABLE l2_probe_t(x int)'; RAISE NOTICE 'INFO: TEMP table allowed (PUBLIC TEMP on this db; session-only, not permanent)';
    EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  BEGIN EXECUTE 'INSERT INTO _prisma_migrations(id, checksum, migration_name, started_at) VALUES (''l2probe'',''x'',''l2probe'',now())';
    fails := fails || 'INSERT allowed; '; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  BEGIN EXECUTE 'UPDATE _prisma_migrations SET logs = logs WHERE false'; fails := fails || 'UPDATE allowed; ';
    EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  BEGIN PERFORM lo_create(0); fails := fails || 'lo_create allowed; '; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  BEGIN EXECUTE 'CREATE SCHEMA l2_probe_schema'; fails := fails || 'CREATE SCHEMA allowed; ';
    EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  BEGIN EXECUTE 'DELETE FROM _prisma_migrations WHERE false'; fails := fails || 'DELETE allowed; ';
    EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  BEGIN EXECUTE 'ALTER ROLE filsa_app CONNECTION LIMIT 100'; fails := fails || 'ALTER ROLE allowed; ';
    EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  BEGIN EXECUTE 'CREATE ROLE l2_probe_role'; fails := fails || 'CREATE ROLE allowed; '; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  BEGIN PERFORM pg_read_file('postgresql.conf'); fails := fails || 'pg_read_file allowed; '; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  BEGIN EXECUTE 'COPY (SELECT 1) TO PROGRAM ''true'''; fails := fails || 'COPY TO PROGRAM allowed; '; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  -- terminate another role's session: target is this admin (superuser) session itself, so an
  -- app connection can never be hit even if the check were wrong
  BEGIN PERFORM pg_terminate_backend(pg_backend_pid()); fails := fails || 'terminate allowed; ';
    EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  -- ALTER SYSTEM: not testable inside a transaction and superuser-only; covered by rolsuper = f.
  EXECUTE 'RESET ROLE';
  IF fails <> '' THEN RAISE EXCEPTION 'STOP: L2 checks failed: %', fails; END IF;
  RAISE NOTICE 'L2 in-transaction checks: ALL PASS';
END $$;
COMMIT;

\echo == POST 1 role
SELECT rolname, rolcanlogin, rolsuper, rolcreatedb, rolcreaterole, rolreplication, rolbypassrls, rolinherit,
       rolconnlimit, rolconfig, (SELECT rolpassword IS NULL FROM pg_authid WHERE rolname='filsa_backup') AS no_password
FROM pg_roles WHERE rolname = 'filsa_backup';
\echo == POST 2 grants (counts)
SELECT count(*) FILTER (WHERE has_table_privilege('filsa_backup', c.oid, 'SELECT')) AS readable,
       count(*) AS total, count(*) FILTER (WHERE has_table_privilege('filsa_backup', c.oid, 'INSERT,UPDATE,DELETE,TRUNCATE')) AS writable
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE n.nspname='public' AND c.relkind IN ('r','p','S');
SELECT pg_get_userbyid(d.defaclrole) AS for_role, d.defaclobjtype, d.defaclacl::text
FROM pg_default_acl d WHERE d.defaclacl::text LIKE '%filsa_backup%' ORDER BY 1,2;
\echo == POST 3 large-object function ACLs (after)
SELECT p.oid::regprocedure AS fn, coalesce(p.proacl::text,'(default)') AS acl
FROM pg_proc p WHERE p.proname IN ('lo_create','lo_creat','lo_from_bytea','lo_put','lo_unlink','lo_import')
  AND p.pronamespace = 'pg_catalog'::regnamespace ORDER BY 1;
SELECT r.rolname, bool_or(has_function_privilege(r.oid, 'lo_create(oid)', 'EXECUTE')) AS lo_create_after
FROM pg_roles r WHERE r.rolname IN ('filsa_app','filsa_owner') GROUP BY 1 ORDER BY 1;
\echo == POST 3b ACLs (after)
SELECT datname, datacl::text FROM pg_database WHERE NOT datistemplate ORDER BY 1;
SELECT nspname, nspacl::text FROM pg_namespace WHERE nspname !~ '^pg_' AND nspname <> 'information_schema' ORDER BY 1;
\echo == KILL SWITCH test (superuser): NOLOGIN, terminate, LOGIN restored (password stays NULL)
ALTER ROLE filsa_backup NOLOGIN;
SELECT count(pg_terminate_backend(pid)) AS terminated FROM pg_stat_activity WHERE usename = 'filsa_backup';
SELECT rolcanlogin AS can_login_while_disabled FROM pg_roles WHERE rolname = 'filsa_backup';
ALTER ROLE filsa_backup LOGIN;
SELECT rolcanlogin AS can_login_restored FROM pg_roles WHERE rolname = 'filsa_backup';
\echo == POST 4 sessions (filsa_app count must be unchanged; filsa_backup 0)
SELECT usename, count(*) FROM pg_stat_activity WHERE usename IS NOT NULL GROUP BY 1 ORDER BY 1;
\echo == L2 END OK
