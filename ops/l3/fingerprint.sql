-- Backup fingerprint: names, counts and hashes only (no client figures leave).
-- Run inside the dump's snapshot (backup side) and on the restored copy.
\set QUIET on
\set ON_ERROR_STOP on
\pset format unaligned
\pset tuples_only on
\pset fieldsep '\t'
-- v2 (verifier A45e): fixed TimeZone so timestamptz defaults render alike; bytewise ORDER BY so the hash does not follow the database collation.
SET TimeZone='UTC';
SELECT 'table', table_schema||'.'||table_name,
  (xpath('/row/c/text()', query_to_xml(format('select count(*) as c from %I.%I', table_schema, table_name), false, true, '')))[1]::text
  FROM information_schema.tables
 WHERE table_type='BASE TABLE' AND table_schema NOT IN ('pg_catalog','information_schema')
 ORDER BY (table_schema||'.'||table_name) COLLATE "C";
SELECT 'constraints', contype::text, count(*)::text FROM pg_constraint c JOIN pg_namespace n ON n.oid=c.connamespace
 WHERE n.nspname NOT IN ('pg_catalog','information_schema') GROUP BY contype ORDER BY 2;
SELECT 'schema_columns', count(*)::text, encode(sha256(convert_to(string_agg(table_schema||'.'||table_name||'.'||column_name||':'||data_type||':'||coalesce(udt_name,'')||':'||is_nullable||':'||coalesce(column_default,''), ',' ORDER BY table_schema COLLATE "C", table_name COLLATE "C", column_name COLLATE "C"),'UTF8')),'hex')
  FROM information_schema.columns WHERE table_schema NOT IN ('pg_catalog','information_schema');
SELECT 'schema_constraints', count(*)::text, encode(sha256(convert_to(string_agg(x, ',' ORDER BY x COLLATE "C"),'UTF8')),'hex') FROM (
  SELECT c.conrelid::regclass::text||'.'||c.conname||':'||c.contype::text||':'||coalesce(c.confrelid::regclass::text,'')||':'||
         coalesce((SELECT string_agg(a.attname, '+' ORDER BY a.attnum) FROM pg_attribute a WHERE a.attrelid=c.conrelid AND a.attnum = ANY(c.conkey)),'')||':'||
         c.convalidated::text||':'||c.confdeltype::text||c.confupdtype::text AS x
    FROM pg_constraint c JOIN pg_namespace n ON n.oid=c.connamespace WHERE n.nspname NOT IN ('pg_catalog','information_schema')) q;
SELECT 'schema_indexes', count(*)::text, encode(sha256(convert_to(string_agg(indexdef, ',' ORDER BY schemaname COLLATE "C", indexname COLLATE "C"),'UTF8')),'hex')
  FROM pg_indexes WHERE schemaname NOT IN ('pg_catalog','information_schema');
SELECT 'schema_functions', count(*)::text, encode(sha256(convert_to(string_agg(p.oid::regprocedure::text||':'||md5(p.prosrc)||':'||p.prosecdef::text, ',' ORDER BY p.oid::regprocedure::text COLLATE "C"),'UTF8')),'hex')
  FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname NOT IN ('pg_catalog','information_schema') AND p.prokind IN ('f','p');
SELECT 'schema_triggers', count(*)::text, encode(sha256(convert_to(coalesce(string_agg(tgrelid::regclass::text||'.'||tgname||':'||tgfoid::regprocedure::text||':'||tgtype::text||':'||tgenabled::text, ',' ORDER BY tgrelid::regclass::text COLLATE "C", tgname COLLATE "C"),''),'UTF8')),'hex')
  FROM pg_trigger WHERE NOT tgisinternal;
SELECT 'schema_sequences', count(*)::text, encode(sha256(convert_to(coalesce(string_agg(schemaname||'.'||sequencename||':'||data_type::text||':'||increment_by, ',' ORDER BY schemaname COLLATE "C", sequencename COLLATE "C"),''),'UTF8')),'hex')
  FROM pg_sequences WHERE schemaname NOT IN ('pg_catalog','information_schema');
SELECT 'constraints_not_valid', '-', count(*)::text FROM pg_constraint c JOIN pg_namespace n ON n.oid=c.connamespace
 WHERE n.nspname NOT IN ('pg_catalog','information_schema') AND NOT c.convalidated;
SELECT 'indexes', '-', count(*)::text FROM pg_index i JOIN pg_class c ON c.oid=i.indexrelid JOIN pg_namespace n ON n.oid=c.relnamespace
 WHERE n.nspname NOT IN ('pg_catalog','information_schema') AND n.nspname NOT LIKE 'pg\_toast%';
SELECT 'migrations', count(*)::text, encode(sha256(convert_to(string_agg(migration_name||'/'||checksum, ',' ORDER BY migration_name COLLATE "C"),'UTF8')),'hex')
  FROM _prisma_migrations WHERE finished_at IS NOT NULL AND rolled_back_at IS NULL;
SELECT 'migrations_unfinished', '-', count(*)::text FROM _prisma_migrations WHERE finished_at IS NULL AND rolled_back_at IS NULL;
SELECT 'ledger_unbalanced_entries', '-', count(*)::text FROM (
  SELECT entry_id FROM journal_lines GROUP BY entry_id
  HAVING sum(CASE WHEN side='Dr' THEN amount ELSE 0 END) <> sum(CASE WHEN side='Cr' THEN amount ELSE 0 END)) u;
SELECT 'trial_balance_hash', '-', encode(sha256(convert_to(coalesce(string_agg(business_id||':'||coalesce(account_code,'')||':'||net::text, ',' ORDER BY business_id COLLATE "C", account_code COLLATE "C"),''),'UTF8')),'hex')
  FROM (SELECT e.business_id, l.account_code, sum(CASE WHEN l.side='Dr' THEN l.amount ELSE -l.amount END) AS net
          FROM journal_entries e JOIN journal_lines l ON l.entry_id=e.id GROUP BY 1,2) x;
SELECT 'fingerprint_end', '-', 'ok';
