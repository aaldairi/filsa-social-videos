# Gate B evidence register, build 152 on release c90f7ccb (state at 15 Dec 2026 ~12:30Z)

Sheet: GATE_B_BUILD_152_FINAL_v2.md v2.2. Results allowed: PASS, FAIL, BLOCKED, NOT RUN. A line without evidence is NOT RUN. Updated after every step; the verifier owns the findings register (FINDINGS_STATUS_REGISTER.csv) and the final verdict.

## A. Release state (done before Gate B)

| Item | Result | Evidence |
|---|---|---|
| Merge PR 495 / PR 440 at the CI-green heads | PASS | develop c90f7ccb tree ff04547f; release line 04cfcd26 tree c316f33a; verifier A49 |
| Release migrations 77 → 79 | PASS | Mac output sha256 b693fc4145309440d8f351cc138f7e84a2ffafe9077d334567730c63b0a60cf7; R1 pre-read 12:14Z 79/0/0; verifier A51, A54 |
| Deploy c90f7ccb, 15-minute watch | PASS | deployment 83750327 SUCCESS 10:23:56Z; 0 errors, 0 5xx; verifier A51 |
| AI limit configuration (names only) | PASS | API_VARIABLE_NAMES_15DEC.txt 884296b7; verifier A51a |
| First live ai_spend_global_daily row = businesses (1 call / 2,576 µUSD) | PASS (identity seen live once) | Mac ai_pre_20261215T121355Z.out a67a26ab…; verifier A54. V3-10 still needs the Gate B deltas |
| Builds 152 iOS + Android, internal only, api.filsa.ai only | PASS | IPA db7bcd03…, AAB e5a8167d…; public stores 149; verifier A52 |
| BLD-1 build-time lock | PASS (Info) | execution-15dec/bld1/BLD1_RESULT.md 3caefc32…: shipped runtime packages = committed lock |
| BLD-2 CI lock resolution (new) | proposed Low, for the verifier | same file: CI 3.44.6 resolves older runtime packages; shipped set tested by the Mac 5,754/0 |
| Gate B sheet v2.2 | accepted v2.1 (A53); v2.2 sent for review | sha in SHA256SUMS |

## B. Preconditions (§1)

| Item | Result | Evidence |
|---|---|---|
| Backend c90f7ccb live | PASS | deployment 83750327 (read 12:14Z) |
| Migrations 79, none failed | PASS | R1 pre-read 12:14Z |
| Backups (a) Railway daily < 24 h | PASS | da378a61 14 Dec 19:01Z (re-read before the run) |
| Backups (b) c493232d exists + locked | PASS | expiresAt null (12:06Z) |
| Backups (c) B2 nightly BACKUP OK < 24 h | PASS | filsa-20261214T233139Z |
| Backups (e) c493232d recoverable | NOT RUN | never restored; optional B-DRILL line |
| Gate B businesses exist, ids pinned | BLOCKED | not created yet (12:14Z): his setup step 2 |
| Monitoring (for GA only) | BLOCKED | M1 line not given |

## C. Device and server lines (§3, §5, §6, §7)

All NOT RUN at 12:30Z: G1–G11b, G12/G12a/G12b, G7a (app and server), G7b, G16, D17a–c, G15a–c, G14, G14a–f, G14b, GS, R1a, GW, §5 items 2–11, AI deltas S0…Sn, GA, GV/GL/GT/GRT, GB, Web §7.

## D. Owner items (§11, §12)

| Item | Result | Evidence |
|---|---|---|
| L-PUSH-1 single-device push, his written acceptance | NOT RUN (waiting for his words) | §11 |
| FI-1 per-device push tokens | recorded, not started (freeze) | audit/phase5/final/FUTURE_IMPROVEMENTS.md acda0466… |
| D40 Critical historical correction + independent reconciliation | OPEN / BLOCKED BY OWNER ACTION | stays open until done and reconciled |
| A11-B, A11-C, A11-H6b, A11-H6c, V3-14 (H6), H3 | OPEN / BLOCKED BY OWNER ACTION | his answers and in-app lines |
| OP-2 alert delivery | OPEN | M1 + GA, or his written acceptance |
| First post-release B2 backup (closure) | NOT RUN | due 15 Dec 23:30Z |

## Verdict now

NOT COMPLETE / NO-GO (verifier). 26 rows stand between the release and GO (22 release blockers + 4 closed by Gate B itself).
