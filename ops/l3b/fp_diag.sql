-- Verifier diagnostic for schema_columns / schema_triggers (Addendum 45d). Schema metadata only, no rows.
-- Same expressions as fingerprint.sql lines 15 and 26, unaggregated. Run with psql -X -At on the RESTORED copy.
\set ON_ERROR_STOP on
\pset format unaligned
\pset tuples_only on
SELECT 'col', table_schema||'.'||table_name||'.'||column_name||':'||data_type||':'||coalesce(udt_name,'')||':'||is_nullable||':'||coalesce(column_default,'')
  FROM information_schema.columns WHERE table_schema NOT IN ('pg_catalog','information_schema') ORDER BY 2;
SELECT 'trg', tgrelid::regclass::text||'.'||tgname||':'||tgfoid::regprocedure::text||':'||tgtype::text||':'||tgenabled::text
  FROM pg_trigger WHERE NOT tgisinternal ORDER BY 2;
SELECT 'path', current_setting('search_path');
