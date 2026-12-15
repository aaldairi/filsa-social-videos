-- Gate B v2, §5 item 7: AI spend snapshot for matching baseline deltas.
-- READ-ONLY (one READ ONLY transaction, one snapshot). Counts and micro-USD only:
-- no prompt, no answer, no client figure. Run under his R1 line only.
-- Take S0 right before the first AI line (G12) and S1..Sn right after each AI
-- line (G12, G12a, G12b, GW). All snapshots of one comparison must fall in the
-- same Bahrain day (before 21:00Z).
\set ON_ERROR_STOP on
\pset pager off
BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ READ ONLY;
SET LOCAL statement_timeout = '30s';
DO $c$ BEGIN
  IF (SELECT count(*) FROM businesses
       WHERE coalesce(nullif(legal_info_trade_name,''), legal_info_legal_name) IN ('Gate B iOS','Gate B Android')) > 2 THEN
    RAISE EXCEPTION 'STOP: more than two businesses named Gate B iOS / Gate B Android';
  END IF;
END $c$;
WITH d AS (SELECT (now() AT TIME ZONE 'Asia/Bahrain')::date AS day,
                  (date_trunc('day', now() AT TIME ZONE 'Asia/Bahrain') AT TIME ZONE 'Asia/Bahrain') AS day_start),
gb AS (SELECT id, coalesce(nullif(legal_info_trade_name,''), legal_info_legal_name) AS label
         FROM businesses
        WHERE coalesce(nullif(legal_info_trade_name,''), legal_info_legal_name) IN ('Gate B iOS','Gate B Android'))
SELECT 'snapshot' AS k, to_char(now() AT TIME ZONE 'UTC','YYYY-MM-DD"T"HH24:MI:SS"Z"') AS v1, (SELECT day::text FROM d) AS v2, NULL::text AS v3, NULL::text AS v4
UNION ALL
SELECT 'global calls/refused/micro', g.calls::text, g.refused::text, g.spent_micro_usd::text, g.output_tokens::text
  FROM ai_spend_global_daily g, d WHERE g.day = d.day
UNION ALL
SELECT 'all businesses calls/refused/micro', sum(a.calls)::text, sum(a.refused)::text, sum(a.spent_micro_usd)::text, count(*)::text
  FROM ai_spend_daily a, d WHERE a.day = d.day
UNION ALL
SELECT 'platform (no business) calls/refused/micro', p.calls::text, p.refused::text, p.spent_micro_usd::text, NULL
  FROM ai_spend_platform_daily p, d WHERE p.day = d.day
UNION ALL
SELECT 'voice rows/reserved micro (turns, dictation)', count(*)::text, coalesce(sum(v.reserved_micro_usd),0)::text,
       count(*) FILTER (WHERE NOT v.dictation)::text, count(*) FILTER (WHERE v.dictation)::text
  FROM cfo_voice_usage v, d WHERE v.created_at >= d.day_start
UNION ALL
SELECT 'Gate B business '||gb.label||' calls/refused/micro', coalesce(a.calls,0)::text, coalesce(a.refused,0)::text, coalesce(a.spent_micro_usd,0)::text, gb.id::text
  FROM gb CROSS JOIN d LEFT JOIN ai_spend_daily a ON a.business_id = gb.id AND a.day = d.day
UNION ALL
SELECT 'Gate B voice '||gb.label||' rows/reserved micro', count(v.id)::text, coalesce(sum(v.reserved_micro_usd),0)::text, NULL, NULL
  FROM gb CROSS JOIN d LEFT JOIN cfo_voice_usage v ON v.business_id = gb.id AND v.created_at >= d.day_start
 GROUP BY gb.label;
COMMIT;
