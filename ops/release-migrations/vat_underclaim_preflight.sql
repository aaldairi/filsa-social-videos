-- Deploy preflight: open-quarter purchase VAT under-claim CANDIDATES per business.
-- His approval 14 Dec 06:05Z: read-only, aggregate counts only (no amounts, no names).
-- APPROXIMATION of the release rule (vat-filing.checks.ts, PR 494): BHD rows of
-- calendar Q4 2026, standard-rated (or untreated with VAT), purchase side, VAT
-- more than 0.005 short of 10% of the base, not 5%, not an unclaimed-VAT row.
-- The exact figure per business is the release's own filing check after deploy.
\set ON_ERROR_STOP on
\pset pager off
BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ READ ONLY;
SET LOCAL statement_timeout = '60s';
WITH q AS (SELECT timestamptz '2026-10-01 00:00 Asia/Bahrain' AS s, timestamptz '2027-01-01 00:00 Asia/Bahrain' AS e),
c AS (
  SELECT t.business_id, t.id, t.currency
    FROM transactions t JOIN businesses b ON b.id = t.business_id, q
   WHERE b.tax_vat_registered IS TRUE
     AND (b.vat_return_filed_through IS NULL OR b.vat_return_filed_through < q.s)
     AND t.transaction_date >= q.s AND t.transaction_date < q.e
     AND NOT coalesce(t.is_deleted,false) AND NOT coalesce(t.is_settlement,false)
     AND t.direction = 'debit'
     AND coalesce(t.vat_rate,10) <> 5
     AND coalesce(t.unclaimed_vat,0) = 0
     AND (t.vat_treatment = 'standard' OR (t.vat_treatment IS NULL AND coalesce(t.vat_receivable,0) > 0))
     AND ((t.amount - coalesce(t.vat_receivable,0)) * 0.10 - coalesce(t.vat_receivable,0)) > 0.005)
SELECT c.business_id,
       count(*) FILTER (WHERE c.currency = 'BHD') AS candidates_bhd,
       count(*) FILTER (WHERE c.currency <> 'BHD') AS candidates_other_currency_check_in_app,
       count(*) FILTER (WHERE EXISTS (SELECT 1 FROM sync_issues s WHERE s.business_id = c.business_id
              AND s.source='system' AND s.resolved AND s.message_id = 'vat-partial:'||c.id)) AS already_reviewed
  FROM c GROUP BY 1 ORDER BY 1;
ROLLBACK;
