\set ON_ERROR_STOP on
BEGIN;
SET session_replication_role = replica;  -- synthetic test DB only: skip ledger/FK triggers
INSERT INTO businesses(id, owner_id) VALUES ('aaaaaaaaaaaaaaaaaaaaaaa1','0000000000000000000000f1'),('0000000000000000000000b2','0000000000000000000000f1'),('ffffffffffffffffffffff03','0000000000000000000000f1');
WITH codes(i, code) AS (VALUES (1,'Cash'),(2,'cash'),(3,'CASH'),(4,'a-b'),(5,'a_b'),(6,'ab'),(7,'A-B'),(8,'A_B'),(9,'1000'),(10,'1000-1'),(11,'1000_1'),(12,'10001'),(13,NULL),(14,'zz'),(15,'Zz'),(16,'z-z')),
 biz(b) AS (VALUES ('aaaaaaaaaaaaaaaaaaaaaaa1'),('0000000000000000000000b2'),('ffffffffffffffffffffff03')),
 e AS (INSERT INTO journal_entries(id,business_id,transaction_id,posted_at)
   SELECT lpad(to_hex(row_number() over ()::int),24,'0'), b, lpad(to_hex(1000+row_number() over ()::int),24,'0'), '2026-08-24T00:00:00Z' FROM biz RETURNING id, business_id)
INSERT INTO journal_lines(entry_id,line_no,side,account,label,amount,currency,tag,account_code)
 SELECT e.id, c.i, CASE WHEN c.i%3=0 THEN 'Cr' ELSE 'Dr' END, 'acct'||c.i, 'synthetic', (c.i*1.125)::numeric(12,3), 'BHD', 'Expense', c.code FROM e CROSS JOIN codes c;
CREATE SCHEMA zz_fptest;
CREATE TABLE zz_fptest."a_b"(x int); CREATE TABLE zz_fptest."ab"(x int); CREATE TABLE zz_fptest."Ab"(x int); CREATE TABLE zz_fptest."a-b"(x int); CREATE TABLE zz_fptest."A_B"(x int); CREATE TABLE zz_fptest."a b"(x int);
INSERT INTO zz_fptest."a-b" VALUES (1),(2);
COMMIT;
