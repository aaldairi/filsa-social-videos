# Gate B, final consolidated sheet v2.2: build 1.0.40 (152) on the release backend

**v2.2, 15 Dec 2026** = v2.1 (d88c9250) + his 15 Dec 12:15Z final corrections 1–6 (§5 item 11 deltas; §11 known limitation + FI-1; first post-release B2 backup moved to §12 closure; G7a server evidence and G16 fallback timing; BLD-1 lock check; D40 stays open). v2.1 = v2 + verifier Addendum 53 conditions; v2 corrected on Abdulla's 15 Dec 12:06Z review (points 1–7): §0 identifiers filled in (5); §1 backup recoverability (4); setup and G7a/G7b/G10 wording (6); new G14d–G14f same-account two-phone push and independent revocation (2); §5 AI spend by matching baseline deltas (1); §8 production POST/GET requests separated from the read-only R1 line (3); new §10 results record (PASS / FAIL / BLOCKED / NOT RUN + evidence) (7). v1 (sha 3cfacf09) stays in the folder unchanged.

14 Dec 2026, prepared by the foundation thread under his 08:38Z "FINAL CANDIDATE
EXECUTION", point 5. This ONE sheet replaces GATE_B_DEVICE_SHEET.md (build 151)
and its Addenda 1–3. Every earlier mandatory line is kept; G14–G16 are added.

Rules for the run:
- Only the synthetic businesses "Gate B iOS" and "Gate B Android". Never UXUI or a real business.
- No VAT return is sent to NBR or any authority (Filsa has no NBR transmission). "Mark as filed" is pressed only once, in G16, while the block shows, to prove the server refuses it.
- Each line is done once. The few lines that need a second phone, a second account or build 149 are marked, and are done once on one phone only.
- A High or Critical finding means stop: contain, protect the books, and roll back on his line (section 9). Never roll back to c1781c8f automatically.

---

## 0. Exact identifiers (15 Dec 2026, read back; point 5)

| Item | Value | Source |
|---|---|---|
| Backend deployed | develop **c90f7ccbaf5c1b890aebd1d9125ca1505022ecf2**, tree ff04547f (= PR 495 head 7f0dcbc7, CI 9/9 run 49509025152) | GitHub; verifier A49 |
| Backend deployment | Railway **83750327-f79c-41f9-914b-5815011e35af**, SUCCESS 15 Dec 10:23:56Z, service filsa-business-hosting 86238804, env production 4148b554 | Railway list-deployments; verifier A51 |
| Rollback target | deployment **2f81620c-a644-45c3-baab-8d9691fec55f** = c95625173edda5d9c691aaf964093f98106b6d7a (RC2), redeploy by deploymentId | Railway |
| Release migrations | 20261210090000 (sha256 2f7c9005…) + 20261214090000 (a3528e35…), applied 10:21:28–36Z by release_apply.sql 354324c2febf0b4a5bcb67c4d58d67d93aff4dd184736eef7fe529a956bee099; raw output sha256 b693fc4145309440d8f351cc138f7e84a2ffafe9077d334567730c63b0a60cf7; 77 → 79 | Mac; verifier A50a/A51 |
| Mobile release line | codex/security-board-meeting **04cfcd264f8b8409faa6b346887dbde6ae7d6738**, tree c316f33a (= PR 440 head 604063fa, CI green) | GitHub; verifier A49 |
| iPhone binary | 1.0.40 (152) IPA sha256 **db7bcd0375b984030f7d417e5f1ffeaff757d946d6c4fb305f7705a8cf0d68de**, 44,373,513 B; TestFlight delivery edb091d2-f55a-40b2-a760-7a164dc678de VALID 11:26:58Z | Mac build log; verifier A52 |
| Android binary | 1.0.40 (152) AAB sha256 **e5a8167d9a3bce7e705ae90a284520c21c060899841f0dd3f8e1d36f0a693fe1**; Play edit 08561255954816332364, internal = 152 | Mac, Play API; verifier A52 |
| Public stores | App Store 1.0.39 (149), Play production 149; nothing submitted. Build 152 is NOT submitted to any public store. | Mac, Play API |
| Server in both apps | https://api.filsa.ai only (no QA host, no railway.app) | strings read by the Mac |
| Staged Railway patch | 867c0055 (3 mayabot-api source changes), untouched | Railway, read 10:39Z |
| Gate B business ids | pinned at the first R1 read (before G12): `Gate B iOS` = ________, `Gate B Android` = ________. Every later query must return exactly these two ids; a third match = STOP (the snapshot query stops by itself above two) | R1 |
| Build note (BLD-1 Info) | the Mac's Flutter 3.47.5 rewrote pubspec.lock and Windows registrants at build time; shipped Dart code = reviewed tree (verifier A52) | verifier A52 |

## 1. Run it only when all of this is true (filled in at the time)

| Item | Required value | Evidence |
|---|---|---|
| Backend running | c90f7ccb (tree ff04547f), deployment 83750327, still the active deployment | Railway deployment list, read before and after the run |
| Migrations | 20261210090000_ai_spend_global_daily then 20261214090000_users_fcm_token_device_id applied on his line; both `finished_at` set, none rolled back | R1 read |
| iPhone build | 1.0.40 (152) from 04cfcd26; SHA256 db7bcd03…68de; TestFlight VALID | §0 |
| Android build | 1.0.40 (152) from 04cfcd26; SHA256 e5a8167d…93fe1; Play internal = 152; Play production still 149 | §0 |
| Server the app uses | `https://api.filsa.ai` only, no QA host, in both binaries | strings read from both builds |
| Public stores | App Store 1.0.39 (149) and Play production 149, unchanged, nothing submitted | App Store Connect, Play API |
| AI configuration | 1 replica; no AI_GLOBAL_* / model overrides (names list API_VARIABLE_NAMES_15DEC.txt 884296b7, verifier A51a); code defaults global USD 10 / 5,000 calls, business USD 5, CFO Voice USD 2 per business, no-business USD 2. There is no AI-limits boot line; the limits are proven by the §5 item 7 deltas | names only |
| Staged Railway changes | only patch 867c0055 (mayabot-api), untouched | read before and after |
| Monitoring | needed for line GA only. Until his monitoring line (OPS_ALERT_EMAIL_TO, OPS_APP_PING_URL, OPS_ALERT_DELIVERY_PING_URL, RAILWAY_WEBHOOK_TOKEN) is done, GA and OP-2 are recorded BLOCKED; the device lines may run | deployment list before/after the save |
| Backups (point 4) | (a) the latest Railway daily of filsa-business-pg17 is under 24 h old before the run; (b) the protected pre-release backup c493232d still exists with expiresAt null (locked); (c) the off-platform B2 nightly logged BACKUP OK in the last 24 h (books gate: 0 unbalanced entries, 0 unfinished migrations); (d) moved to §12 release closure (first post-release B2 backup); (e) recoverability, recorded exactly as proven: B2 backup filsa-20261214T210848Z (77 migrations) was restored on the Mac on 14 Dec; all row counts, ledger and trial-balance checks passed; the script's two schema-hash FAILs were ruled display effects (session TimeZone, collation) and the restore VERIFIED by the verifier (A45e, A46); the Railway point-in-time restore rehearsal passed on 9 Dec (RTO 8–12 min, RPO ~71 s). c493232d itself: EXISTS + LOCKED = PASS; RECOVERABLE = **NOT RUN** (never restored; it predates the 7 Dec migrations, so it is not a like-for-like copy of today's 79-migration database). The release rollback does not need it (code-only rollback; both migrations are additive). A restore of c493232d or of a post-release backup into a NEW isolated service makes a second copy of client data and costs money: only on its own line (B-DRILL, §8). | Railway backup list; runner log; verifier A45e/A46 |

## 2. Your setup (once)

1. Install 1.0.40 (152): iPhone through TestFlight; Android at https://play.google.com/apps/internaltest/4701454614077418504. Settings → About must show **1.0.40 (152)** on both.
2. Reuse "Gate B iOS" (iPhone) and "Gate B Android" (Android) if they still exist and are empty. Otherwise create them: Menu → Add business. Tax & VAT: registered **Yes**, **10%**, **quarterly**, number **999000000000001** (iOS) / **999000000000002** (Android). In Tax & VAT settings set the filing frequency to **quarterly** (every 3 months). If Review also shows the separate question **"How often do you file VAT with NBR?"**, do NOT answer it yet: it stays open through G10 (so the G10 badge count includes it). Answer it in **G11b**. If it never appears, write "not shown" for G11b.
3. Push now works per device (D55 fixed). Signing out of b.filsa.ai must no longer stop the phones' pushes; G14 proves it.
4. For G14c and G15 only: a second test account (another phone number of yours, or a manager test user) that is NOT a member of either Gate B business. If none exists, G14c/G15b are recorded as "not run" and stay open.
5. For G14b only: one phone (or a spare) still on the public build 149.

## 3. Device lines, in this order (iPhone in "Gate B iOS", Android in "Gate B Android")

One screenshot per line: `G<n>-ios.png` / `G<n>-android.png`. Today's date for every entry. Amounts are BHD.

**Notification delivery evidence (every push line: G2, G15a–c, G14, G14a–c, GS):** a screenshot of the notification as it arrived (lock screen or banner, with the time showing), or for a "no push" line a screenshot of the empty notification list one minute later. The Mac matches the server send log line (with the provider message id) to it; a log line alone is not delivery evidence.

| Line | Do | Expected |
|---|---|---|
| **G1** sign-in | Sign in with your number (a real SMS code that you type). Check About = 1.0.40 (152). Open the test business. | Dashboard opens, no error, all figures 0. |
| **G2** security push, warm | Settings → Security → New sign-in alerts ON. Put Filsa in the background. Sign in at b.filsa.ai on a computer. Tap the push. | "New sign-in" push within 1 minute; the tap opens **Settings → Security**. Home is a FAIL (D56). |
| **G3** bank account (D39) | Add "Gate B Bank" (balance 0), Save. Edit: last digits **1234**, Save. Close the app fully and reopen. | Saved, still shows 1234 after restart. |
| **G4** expense | 11.000, VAT 10%, Office & admin → Office Supplies, merchant "Gate B Supplier", **paid from: Gate B Bank**, no receipt. | VAT **1.000**, net **10.000**. |
| **G5** invoice | Customer "Gate B Customer", one line 100.000, VAT 10%. | Total **110.000**, **Unpaid**. |
| **GR** receipt-link isolation | On the computer, open the G5 invoice's share link. Then change one character of the link id. | Real link: only that invoice. Altered link: "not found". No other business's data anywhere. |
| **G6** payments | Record 50.000 into Gate B Bank, then 60.000. | **Partially paid** (balance 60.000), then **Paid** (0.000). |
| **G7a** excessive VAT refused (V3-01) | New expense 11.000, VAT 10%, Office Supplies, merchant "Gate B Supplier", **paid from: Gate B Bank**, no receipt; change the VAT amount to **2.000**, Save. **Note the minute.** | **Refused** ("…at most 1.000…"). Nothing saved; still one expense. |
| **G8** dashboard | Pull to refresh. | Revenue **100.000**, expenses **10.000**, net profit **90.000**; this month in **110.000**, out **11.000**; Gate B Bank **99.000**. |
| **G9** VAT screen | Current quarter (Oct–Dec 2026). | Output **10.000**, input **1.000**, net due **9.000**. |
| **G10** review badge (P4-05) | Note the Home badge, open Review. Answer only "Add the receipt for this payment" (Gate B Supplier, the G4 expense) with **"I don't have it"**. Leave every other item, including "How often do you file VAT with NBR?", unanswered. Back to Home. | Badge and screen show the same number (≥1) before; both drop by exactly 1 after. |
| **G11** effect of G10 | VAT screen and dashboard. | Input VAT **0.000**; "VAT not claimed" **1.000**; net due **10.000**; expenses **11.000**; net profit **89.000**; bank **99.000**. |
| **G11b** VAT filing frequency | Review → "How often do you file VAT with NBR?" → **Every 3 months (quarterly)**, first quarter starting **January** (calendar quarters), Save. Then Settings → Tax & VAT. | Settings show quarterly; the VAT screen still shows the quarter **Oct–Dec 2026** with the same G11 figures; badge drops by 1. If the question was never shown: "not shown", settings already quarterly. |
| **G12** Sara cash | Ask Sara: "What is my cash position?" | Names **99.000** in Gate B Bank (books balance); no invented figures. |
| **G12a** Sara actual vs estimate | Ask: "What was my revenue this month, and what do you expect for the full month?" | **100.000 labelled actual** from the books; any full-month figure labelled an **estimate** with its method; never mixed. |
| **G12b** Sara bank fees | Ask: "How much did I pay in bank fees?" | **0.000**; no invented fee. |
| **G7b** understated VAT | New expense 11.000, VAT 10%, Office Supplies, merchant "Gate B Supplier", **paid from: Gate B Bank** (the bank goes 99.000 → 88.000), no receipt (D17a attaches one later); change the VAT amount to **0.500**, Save. **Note the minute.** | **Saved** on purpose (a receipt can mix rates), with a review item "VAT is less than 10%…". Then, after refresh: VAT screen input VAT **0.500**, net due **9.500** ("VAT not claimed" still 1.000); dashboard expenses **21.500**, net profit **78.500**; Gate B Bank **88.000**. |
| **G16** VAT filing review (VAT-POL) | VAT screen → the quarter's filing checks. While the block shows, press **Mark as filed** once (if the app lets you); **note the minute**. If the app does not let you press it, **stop here** and write "G16 blocked in app": the P1 fallback must run before the next step. Then open the G7b review item and mark it checked (keep 0.500). Back to the filing checks. Do **not** press Mark as filed again. | Before: a **blocking** check "1 purchase claims less VAT than 10%: review needed"; the Mark as filed attempt is **refused by the server** and nothing is recorded as filed. After: it becomes a **warning** ("…their review was resolved"); no figure in the books changed. Nothing is sent anywhere. The owner-exception path is API-only and is proven by the pg test (not run on production). |
| **D17a** receipt attached (signed) | Open the G7b expense, attach a photo of a **made-up** receipt (no real data), Save. Close and reopen it. **Note the minute.** | The image shows in the app (signed link). This writes one synthetic file to production storage (your 9 Dec approval for the receipt-isolation test). |
| **D17b** unsigned / expired / altered link (Mac) | (no phone step) Claude on the Mac, in your signed-in b.filsa.ai tab, reads that transaction and takes the media link the API returns. | Signed link → **200**. Same link without `token`/`expires` → **403**. The signed link after it expires (16 min later) → **403**. Signed link with one character of the path changed → **403**. |
| **D17c** cross-business media (second account) | (no phone step) Claude on the Mac, in a b.filsa.ai tab signed in as the **second test account** (you type its SMS code), requests the Gate B iOS transaction and its media through the API. | **403 or 404**, no media link returned, nothing of Gate B shown. (GR above is the invoice link; it does not replace D17.) |
| **G15a** cold push routing (D56) | Close Filsa fully (swipe away). Sign in at b.filsa.ai to trigger a push. Tap it from the lock screen. | The app starts and opens **Settings → Security** of the same account. |
| **G15c** local notification launch (D56) — Android | Keep Filsa **open in the foreground**. Sign in at b.filsa.ai so the push arrives while the app is open and shows as a local notification. Swipe the app away from recent apps, then tap that notification. | The app starts and opens **Settings → Security** of the same account. Home or another account's screen is a FAIL. |
| **G14a** web logout keeps phone push (D55) | Sign out of b.filsa.ai. Sign in at b.filsa.ai again. | The phone still receives the new "New sign-in" push **without** opening the app or signing in again. |
| **G14** phone logout revokes its own push (D55) | Sign out **on the phone**. Sign in at b.filsa.ai again. | **No** push arrives on that phone. Then sign the phone back in. |
| **G14d** same account, two phones: who gets the push (D55) — needs both phones on the **same** owner account | At every step of G14d–G14f the phone not being used is **locked or in the background**. Sign in on the iPhone, open the app. Then sign in on the Android phone with the same number, open the app. Sign in at b.filsa.ai. Then open the app on the iPhone only (foreground 10 s, background again) and sign in at b.filsa.ai again. | Design (one push address per account, D55): the push goes to the phone that **last opened the app**. First sign-in → **Android** only; second → **iPhone** only. A push on both, or on neither, is a FAIL. Screenshot both phones each time. |
| **G14e** independent revocation, phone that does NOT hold the push | iPhone holds the push (end of G14d). Sign out on the **Android** phone. Sign in at b.filsa.ai. | The **iPhone still gets** the push: the Android sign-out did not cancel the iPhone's notifications. Android gets nothing. Then sign Android back in. |
| **G14f** independent revocation, phone that holds the push + sign out everywhere | Open the app on the Android phone (it now holds the push). Sign out on the **Android** phone. Sign in at b.filsa.ai: note the result. Open the app on the iPhone and keep it in the foreground for **at least 10 s** (R1 read of fcm_token_device_id before the next tap), then on the iPhone use Settings → Security → **Sign out everywhere** (SMS or authenticator step-up as the app asks). Sign in at b.filsa.ai. Then sign Android back in. | After the Android sign-out: **no** phone gets that push (the only push address was Android's, it was removed). After the iPhone opened the app and ran Sign out everywhere: the iPhone **stays signed in and gets** the push; the Android phone is signed out and gets **nothing**. Server (R1): fcm_token_device_id changes at each step as in §5 item 5. |
| **G15b** account switch / expired session (D56) — one phone, needs the second account | With the app closed, trigger a sign-in push for the Gate B owner. Do not tap it. Sign out, sign in as the second account, then tap the old push. | Nothing of Gate B opens; the second account sees only its own data. |
| **G14c** cross-account isolation — same phone as G15b | While signed in as the second account, sign in at b.filsa.ai as the Gate B owner. | The second account's phone gets **no** Gate B owner push. |
| **G14b** public build 149 compatibility — one phone on 149 | Sign in on 149, open Gate B, view dashboard and VAT screen. Sign out of b.filsa.ai, sign in again. Then sign out on the 149 phone. | 149 works with no error and the same figures. Web sign-out does not stop its push; its own sign-out does (149 sends its token on logout). |
| **GS** manager notice (if a manager test user exists) | Sign in at b.filsa.ai as the manager. | Only the manager's devices get "New sign-in". |
| **R1a** baseline reconciliation (Mac, read-only) | (no phone step) Claude reconciles both Gate B businesses against section 4 (row G7b) **before** any WhatsApp receipt. | PASS required before GW. |
| **GW** WhatsApp AI attribution (V3-08) — one phone, last, only after R1a PASS | Send one photo of a made-up test receipt from the owner's number to the Filsa WhatsApp number; choose that phone's Gate B business. | Read and filed (or held for review) in that Gate B business only. |

## 4. Expected ledger per test business (hand calculation, unchanged method)

| After | Bank | Receivables | Input VAT | Output VAT | Revenue | Expense | Net trial balance |
|---|---|---|---|---|---|---|---|
| G4 | 11.000 Cr | 0 | 1.000 Dr | 0 | 0 | 10.000 Dr | 11 = 11 |
| G5 | 11.000 Cr | 110.000 Dr | 1.000 Dr | 10.000 Cr | 100.000 Cr | 10.000 Dr | 121 = 121 |
| G6 | 99.000 Dr | 0 | 1.000 Dr | 10.000 Cr | 100.000 Cr | 10.000 Dr | 110 = 110 |
| G7a | no change | | | | | | |
| G10/G11 | 99.000 Dr | 0 | 0 | 10.000 Cr | 100.000 Cr | 11.000 Dr | 110 = 110 |
| G7b | **88.000 Dr** | 0 | **0.500 Dr** | 10.000 Cr | 100.000 Cr | **21.500 Dr** | 110 = 110 |
| G16 | no change | | | | | | |
| GW | + the receipt's own entry, Dr = Cr | | | | | | |

The total of all journal lines is larger than the net figures (G10 reverses and re-posts the G4 entry). Every entry must balance on its own.

## 5. Server evidence after the run (Mac, read-only, his line R1)

1. **Migrations:** 79 rows (77 before the release), the last two are the release migrations, none failed or rolled back.
2. **Per Gate B business:** the rows of section 4 and nothing more; the invoice 110.000 paid by 50.000 + 60.000; Gate B Bank with 1234; one `no_receipt` answer; one resolved `vat-partial:<G7b id>` item with who and when; audit events for create, payment, review and the VAT-POL resolution; trial balance equals section 4 and every entry has Dr = Cr.
3. **G16 VAT-POL on the server:** the HTTP log shows `POST …/vat-filing/filed` at the noted minute → **refused (4xx)** on the deployed sha; `vat_return_filed_through` of that Gate B business unchanged; no filing details row; nothing sent to NBR (Filsa has no NBR transmission). If the app did not allow the press, the server refusal is proven only under the separate production-request line P1 (§8), never under R1. P1 runs only while the filing block is still active: before the G7b review item is resolved, and only after an R1 read immediately before it shows the blocking check still open (the vat-partial item unresolved, vat_return_filed_through unchanged). If the review was already resolved, P1 is not run and G16-server is recorded NOT RUN.
3b. **G7a invalid VAT (server-side rejection evidence):** HTTP log `POST …/transactions` → **400** at the noted minute on the deployed sha; no row, no journal entry, no audit event of a posting for it. If the app itself prevents sending the request (no POST in the log at that minute), the app's block is recorded as G7a-app PASS, but the server rejection (V3-01/D45) is still unproven: it is proven only under the separate line **P2** (§8), one POST of the same excessive-VAT expense from his signed-in b.filsa.ai tab, expected 400, followed by an R1 read that nothing was saved. Without P2, V3-01/D45 stay PARTIALLY VERIFIED.
4. **GR:** the altered share-link request → 404 in the HTTP log (filter on the altered token itself; the monitor probe `filsa-monitor-probe-0` 404s every 3 min and must not be counted). **D17:** the stored media key of the synthetic receipt belongs to the Gate B business; the D17b/D17c status codes are recorded with times.
5. **D55 (G14, G14a, G14b):** `users.fcm_token_device_id` for the owner equals the phone's device id after G1; unchanged after the web sign-out; cleared after the phone sign-out; push send log lines match each step. Names and ids only. **G14d–G14f:** one push address per account by design: fcm_token_device_id = the device that last opened the app (Android, then iPhone in G14d); unchanged by the Android sign-out in G14e; cleared (fcm_token '' and owner NULL) by the holder's sign-out in G14f; after Sign out everywhere from the iPhone it equals the iPhone's device id, and user_devices shows the Android device revoked. The push send log names exactly one device per send.
6. **D56 / isolation (G15a, G15b, G15c, G14c, GS):** the push send log names only the signed-in account each time.
7. **AI spend reconciliation by matching baseline deltas (G12, G12a, G12b, GW; point 1).** Read-only file `sql/ai_spend_snapshot.sql` (one READ ONLY snapshot). It reads, for today's Bahrain day: the global row (ai_spend_global_daily), the sum of all business rows (ai_spend_daily), the no-business row (ai_spend_platform_daily), CFO Voice rows (cfo_voice_usage, turns and dictation), and the two Gate B business rows.
   - **Baseline:** S0 is taken immediately before G12 (not at the deploy, and never compared with the day's absolute totals: the global table only started at the 10:23Z deploy, while the business, platform and voice tables also hold RC2 usage from earlier in the day). S1…Sn are taken immediately after each AI line. All snapshots of one comparison fall inside the same Bahrain day (before 21:00Z).
   - **Checks per window Sk-1 → Sk:** Δglobal.calls = Δall-business.calls + Δplatform.calls + Δvoice.rows; Δglobal.micro = Δall-business.micro + Δplatform.micro + Δvoice.reserved (settled), to the micro-dollar; the Gate B business Δcalls ≥ 1 for that line and its Δmicro > 0; the Gate B platform Δ for GW = 0 (the WhatsApp call is charged to the business row, V3-08). Other customers' calls in the window appear on both sides of the equation and do not break it; they are named as "other businesses" by count only.
   - **Limits:** the day's global row stays ≤ USD 10 and ≤ 5,000 calls; any business row ≤ USD 5; the platform row ≤ USD 2; voice ≤ USD 2 per business; 0 `AI_BUDGET_UNAVAILABLE` and 0 refused calls caused by the test.
   - Rules (verifier A53): take each Sn at least 10 s after the answer is shown, re-run it, and use it once two reads agree; compare calls and micro-USD only (not refused, not tokens); a missing global row at S0 counts as 0; if a window is off by exactly one reservation, check the log for "settle failed" before calling it a FAIL.
   - A mismatch in any window = FAIL for V3-10/V3-12/D22 (stop AI lines, report).
8. **Safe retries (V3-16 / V3-17):** in the test window, no document stored as "unreadable" because of an AI 429/503/504 (documents waiting carry the waiting note instead); `email_forwarding` messages in `import_pending` are counted and none older than 3 days without the `import_stalled` review status; no `import_pending` body purged before 30 days. Counts only.
9. **Demo isolation (GD):** the review demo user belongs only to its demo business.
10. **Errors:** 0 server errors (5xx) in the test window.
11. **Final reconciliation:** each Gate B business trial balance = section 4; AI spend = the item 7 result only (matching baseline deltas S0→Sn: Δglobal = Δall-business + Δplatform + Δvoice per window, calls and micro-USD, same Bahrain day; never the day's absolute totals); the UXUI books of record (live business 6a69c6c8…) compared before/after with the same reviewed query file (verifier A54): any change in its entry count or trial-balance hash must be attributed to identified non-test activity in the window (normal live use), otherwise FAIL.

## 6. Operations (no device step)

| Line | Expected | Evidence |
|---|---|---|
| **GA** alert delivery | Boot email "API started: commit <deployed sha>" received; Railway "Test webhook" email received; next 08:00 "Alerts working" email received; Healthchecks `api-app` and `alert-delivery` show up; pausing the Mac ping raises `api-uptime`, resuming sends recovery | arrival times |
| **GV** CFO Voice cap | No CFO_VOICE_BUSINESS_DAILY_CAP_MICRO_USD variable; voice total ≤ USD 2 per business | boot log, R1 |
| **GL** AI-limit hold | Not forced on production (would need a variable, D53). Proven by pg test whatsapp-ai-limit-hold | CI |
| **GT** runtime limits | Boot line "Runtime limits: heap … MB, memory … MB, cores …" copied; memory monitor below the heap figure | logs |
| **GRT** AI-limit retry behaviour | Not forced on production. Evidence: the isolated regression on the exact release sha in CI: `whatsapp-ai-limit-hold`, `ai-spend-global` (40 worst-case calls, two processes), `ai-spend`, `ai-spend-whatsapp-scope`, `email-forwarding` (V3-17 escalation, 30-day keep), `audit-document-check.spec` + `documents.parity` (V3-16 waiting note) | CI run ids on the release sha |
| **GB** backup | Latest Railway backup < 24 h before the run; backup c493232d still locked. (The first post-release B2 backup is a §12 closure item, not a device-test precondition.) | backup list |

## 7. Web (b.filsa.ai, separate, no deploy in this release)

Sign in; VAT screen (G16 check visible); documents list (a waiting document shows its note); sign-out leaves the phone's push working (= G14a).

## 8. Lines needed (his own words, typed in the release thread; point 3)

Each line covers only what it names. Read-only database work and production requests are separate.

| Line | Exact words | Covers | Does NOT cover |
|---|---|---|---|
| R1 | `Go: read-only production database checks for Gate B` | read-only SQL on filsa-business-pg17 (READ ONLY transactions): §5 items 1–11, R1a, the AI snapshots S0…Sn, backup listing. Type it **before** starting the device lines (S0 must be taken before G12). | any HTTP request to the API, any write, any restore |
| P2 (only if needed) | `Go: one production POST for Gate B G7a: excessive-VAT expense on Gate B iOS` | one POST /transactions (11.000, VAT 2.000) from his signed-in b.filsa.ai tab, only if the app prevented sending in G7a; expected 400, then an R1 read that nothing was saved | anything else |
| P1 (only if needed) | `Go: one production POST for Gate B G16: mark-as-filed on Gate B iOS while the block shows` | one POST /vat-filing/filed from his signed-in b.filsa.ai tab, only if the app did not allow the G16 press; expected refusal (4xx), then a read under R1 that nothing was recorded | anything else |
| W1 | `Go: production GET checks for Gate B D17b and D17c` | the D17b (signed / unsigned / expired / altered media link) and D17c (second account) GET requests from his signed-in tabs | any POST, PUT or DELETE |
| M1 | the monitoring variables line (FINAL_LOCK section 2, line 5) | GA and OP-2 | — |
| B-DRILL (optional, not required for this release) | `Go: restore backup <id> into a new isolated database service for a recovery drill, then delete it` | proving c493232d or a post-release backup recoverable; second copy of client data; costs money | the live database |

Device actions in sections 2–3 are his own use of the app; the POST requests the app makes during them are part of the device lines, not extra Claude requests. The merge, migration, deploy and build lines are done (§0).

Never in Gate B: a public store submission of 152, a production variable change outside M1, accept-deploy, any change to staged patch 867c0055, any production script outside R1.

## 9. Rollback

- Backend: redeploy 2f81620c (c9562517, RC2), with the existing financial containment (maintenance switch, books protected first). **Nothing is done to push-token owners at the rollback.** Both release migrations only add a table and a column, which RC2 ignores.
- Only if the release is deployed again later: the narrow two-pass D55 reset in RELEASE_MIGRATIONS.md (`… WHERE fcm_token_device_id IS NOT NULL AND updated_at >= <rollback start>`, pass 1 just before that deploy, pass 2 after it is live and drained), on his own line, with read-only counts before and after. No global UPDATE.
- Build 152 is internal only. The public stores keep 149, and 149 works on both RC2 and the release (G14b).
- Test data stays in the Gate B businesses. There is no data rollback.

## 10. Results record (point 7)

Every mandatory line gets exactly one result: **PASS**, **FAIL**, **BLOCKED** (cannot run: name the missing precondition) or **NOT RUN** (not attempted: say why). Each result names its evidence: screenshot file, HTTP log line with time, R1 query output file with sha256, or Railway read. A line without evidence is NOT RUN. A FAIL on a High/Critical item stops the run (section 9). Results file: `gate-b/results-15dec/GATE_B_RESULTS.md` + `SHA256SUMS`.

| Line | Mandatory | Finding(s) proven | Result | Evidence | Time (Bahrain) |
|---|---|---|---|---|---|
| Preconditions §1 (incl. backups a–d) | yes | release state, OP-3 | | | |
| G1 sign-in, About = 1.0.40 (152) | yes | D23 | | | |
| G2 security push, warm | yes | D56 | | | |
| G3 bank account last digits | yes | D39 | | | |
| G4 expense | yes | books | | | |
| G5 invoice | yes | books | | | |
| GR receipt-link isolation | yes | isolation | | | |
| G6 payments | yes | books | | | |
| G7a excessive VAT refused (app) | yes | V3-01, D45 | | | |
| G7a server rejection: HTTP 400 in log, or P2 if the app blocked sending | yes | V3-01, D45 | | | |
| G8 dashboard | yes | D13/D14 | | | |
| G9 VAT screen | yes | VAT | | | |
| G10 review badge | yes | P4-05 | | | |
| G11 effect of G10 | yes | VAT | | | |
| G11b VAT filing frequency | yes (or "not shown") | VAT cycle | | | |
| G12 / G12a / G12b Sara | yes | R2-07, R2-08, D22 | | | |
| G7b understated VAT saved + review | yes | VAT-POL | | | |
| G16 filing blocked, then warning | yes | VAT-POL | | | |
| D17a / D17b / D17c media links | yes | D17 | | | |
| G15a cold push routing | yes | D56 | | | |
| G15c Android local notification | yes | D56 | | | |
| G14a web logout keeps phone push | yes | D55 | | | |
| G14 phone logout revokes its push | yes | D55 | | | |
| G14d same account, two phones | yes | D55 | | | |
| G14e revocation, non-holder phone | yes | D55 | | | |
| G14f revocation, holder phone + sign out everywhere | yes | D55 | | | |
| G15b account switch (2nd account) | yes, or NOT RUN if no 2nd account | D56 | | | |
| G14c cross-account (2nd account) | yes, or NOT RUN if no 2nd account | D55 | | | |
| G14b build 149 compatibility | yes, or NOT RUN if no 149 phone | D55 | | | |
| GS manager notice | if a manager test user exists | D55 | | | |
| R1a baseline reconciliation | yes | books | | | |
| GW WhatsApp AI attribution | yes | V3-08 | | | |
| §5 items 1–11 server evidence | yes | all above | | | |
| §5 item 7 AI deltas S0…Sn | yes | V3-10, V3-12, D22 | | | |
| GA alert delivery | yes | OP-2 | | | |
| GV / GL / GT / GRT | yes | V3-12, V3-16, V3-17 | | | |
| GB backups | yes | OP-3 | | | |
| Web §7 | yes | W3 | | | |
| L-PUSH-1 owner acceptance (§11) | yes | D55 limitation | | | |
| BLD-1 lock check (§11) | yes (Info) | BLD-1 | | | |
| D40 historical correction + independent reconciliation | yes | D40 Critical | | | |
| §12 closure items | yes | OP-3, OP-2, D40, A11 | | | |

OP-2 (alert delivery, GA) still blocks GO even though it no longer blocks the device lines. GO requires every mandatory line PASS (his rule 15: positive evidence for every gate) and the verifier's acceptance. Any FAIL, BLOCKED or NOT RUN on a mandatory line = NO-GO, unless he accepts that line in writing.

## 11. Known limitation for owner acceptance, and future improvement (his correction 2)

**L-PUSH-1, single-device push notifications.** The release stores one push address per account (users.fcm_token + fcm_token_device_id, D55). An account's notifications go to the phone that last opened the app; a second phone on the same account gets none until it is opened again. D55 fixed the defect (one device's sign-out no longer silences another device's push unless that device holds it), but did not add per-device delivery. G14d–G14f prove the behaviour as designed.
- Status: KNOWN LIMITATION, **requires his written acceptance** before GO. Suggested words: `I accept the single-device push notification limitation (one notifying phone per account) for this release.`
- Future improvement **FI-1, per-device push tokens** (a device-token table, send to every signed-in device, revoke per device, tests for sign-out, sign-out-everywhere and account switch). Recorded in audit/phase5/final/FUTURE_IMPROVEMENTS.md. **Not implemented during the release freeze**; needs his separate go after the freeze lifts.

**BLD-1, build-time lock difference (his correction 5).** Verified separately; result in execution-15dec/bld1/ (see §0 build note and the evidence register).

**D40 Critical (his correction 6).** D40 stays OPEN / BLOCKED BY OWNER ACTION until the historical accounting correction is completed through the audited app workflow and independently reconciled by the verifier. Gate B does not close it; GO is impossible while it is open.

## 12. Final release closure (after Gate B; not device-test preconditions)

| Item | Required | Evidence |
|---|---|---|
| First post-release B2 backup | the 15 Dec 23:30Z (or next) nightly logs BACKUP OK (books gate) and its manifest lists ai_spend_global_daily and users.fcm_token_device_id (verifier A53) | runner log, manifest |
| L-PUSH-1 | his written acceptance (§11) | his message |
| D40 / A11 / H3 / V3-14 historical corrections | done in the app on his lines, reconciled by the verifier | verifier addendum |
| OP-2 alert delivery | M1 line + GA delivered test, or his written acceptance | arrival times |
| Verifier final verdict | APPROVED / GO only with every mandatory line PASS or accepted in writing | decision file |
