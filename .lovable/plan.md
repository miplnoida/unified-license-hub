# Controlled QA cleanup (E3) — scope confirmation and execution plan

Verdict stays NO-GO. Nothing has been changed yet. All figures below were read from the live database at 10:04–10:06 UTC, 1 Dec 2026.

## 0. Your approval of 10:09 UTC — safeguards folded in

Your written approval is recorded. Execution starts as soon as this plan is approved on the card below (I cannot change data while in planning mode).

1. Full ids: every id shown shortened here is already read in full from the live records and will be written in full in the change script; ownership and test origin are re-read immediately before execution.
2. Change script, before-snapshot and undo script are saved first. They contain no password values, session or renewal tokens, sign-up codes or credentials.
3. Worker safety: the targeted rows are locked for the length of the change, and each update only applies if the row is still in the state confirmed here; a row a worker has taken makes the count check fail and cancels everything. No scheduler setting is changed.
4. One all-or-nothing change with exact counts: 4, 13, 4, 18, 2, 6 accounts, 289 sessions (the session count is re-read first; a different number is reported, not forced).
5. Kept: 5 older-style role rows, 2 QA document role definitions, 15 permission entries, all QA business records.
6. Outbox row 39d9be4a is not touched.
7. After the change: test-account sign-in must be refused, session renewal must be refused, and a protected read with any still-valid test token is checked where one exists; any remaining window is reported with its expiry time.
8. The undo script never restores cancelled notices, passwords, account access or code capture; it only re-creates the removed role and supervisory assignment rows, and only if separately approved.
9. Notification safeguards and the test-identity registry are unchanged.
10. Existing users, role assignments, supervisory assignments and notifications are compared before and after.

SEC-E3-01 and all other holds unchanged.

## 1. Scope check against the cleanup checklist

| Item | Approved | Found | Match |
|---|---|---|---|
| QA accounts | 6 | 6, all active, none blocked | Yes |
| Role assignments on QA accounts | 18 | 18 | Yes |
| Temporary supervisory assignments | 2 | 2 | Yes |
| Sign-up code capture | on | on; 3 captured codes, all expired; 0 live test codes | Yes |
| Held payment emails | 4 | 4 | Yes |
| Failed in-app rows | 13 | 13 (4 payment + 9 renewal) | Yes |
| In-app outbox rows | 4 | 4 test rows (plus 1 older non-test row, see 2c) | Yes, with note |

### Exact records

Accounts (6): qa-e1-officer `c4164d3b…9f6`, qa-e1-approver `6350bd7b…9e3`, qa-e1-analyst `632f3404…ac0`, qa-e1-supervisor `82665743…b55`, qa-e3-applicant `3222e52d…655`, qa-e3-reg1 `d608b1e1…9c9`. Open sign-in sessions: 145, 63, 36, 1, 8, 36 (289 total).

Role assignments (18), by row id:
- Officer: licensing_officer `55d7673e`, fit_proper_officer `b764d3ef`, enforcement_officer `9debb9ea`, qa_document_maker `61058815`, inspector `d1001363`
- Approver: approver_decision_maker `6f819e74`, prudential_supervisor `ff42307a`, returns_supervisor `1cb5bab4`, fit_proper_supervisor `4cf5dc43`, qa_document_checker `8ca35f20`, enforcement_supervisor `ca2ddbfc`
- Analyst: licensing_analyst `72b1c3ed`, regulatory_analyst `765bc34d`, conduct_analyst `560a8646`, returns_officer `bea57d7d`, correspondence_officer `7183dd20`
- Supervisor: executive_supervisor `ac5c40d2`
- Applicant: applicant `d54917ff`

Supervisory assignments (2): `e3b20000-…-000000000001` (QA Approver) and `e3b20000-…-000000000002` (QA Officer), both on the QA institution `c25f633d…402` only.

Held payment emails (4): `b8a462ab`, `f1c49a6b`, `183160d1`, `85207cb8` (payment.received, 30 Nov 14:03).

Failed in-app rows (13): payment `7bbeca0d`, `277057e9`, `d0242fed`, `52695cf5`; renewal `197abe26`, `1360c8ed`, `7245b6c3`, `d2fcadc9`, `970ee741`, `eaafeb1b`, `ed41a49c`, `df14a54b`, `a12bbc8f` (1 Dec 05:44).

In-app outbox rows (4): `3b75227c`, `035e66c4`, `c696536b`, `1f8836aa` (test complaints CMP-2026-000131 to 000134).

## 2. Points that need your attention before I run anything

a. The 18 role rows include the 5 original roles each test account was created with, as well as the 13 added later. This matches the checklist list of 18, so all 18 will be removed.

b. Left in place because they are outside the approved scope:
- 5 older-style role rows on the test accounts (licensing officer, analyst, applicant x2, pre-licensee). They become unusable once the accounts are blocked.
- The two temporary document role definitions (QA Document Maker / Checker) and their 15 permission entries. Only their two assignments are removed; the definitions remain with no holders.
- QA regulator, form, workflows, the QA-only Fit & Proper "Not applicable" row and all QA business records.

c. The outbox holds a fifth pending row (`39d9be4a`, complaint CMP-2026-000125, 1 Sep, real regulator). It is not a test row and will not be touched.

d. The 4 held payment emails are addressed to four existing administrator accounts, not to test accounts. They carry no email address on the row, so the automatic retry cannot pick them up today. They will be closed, not sent.

e. 12 of the 13 failed in-app rows are addressed to existing staff; 1 to the QA Approver. Closing them means those staff never receive these test notices.

f. There is no supported screen that I can use to block these accounts (the accounts screen needs an administrator sign-in, and applicant accounts are not listed there). The plan therefore applies the same result the screen's own function produces — profile set to inactive and sign-in blocked — as one recorded data change.

g. Blocking does not cancel a sign-in token that is already issued; such a token can last up to its normal short lifetime. With sessions removed and roles gone it cannot be renewed and carries no staff access.

h. The private credential file noted in the handover is no longer present in the build sandbox (temporary storage was cleared). I will re-check and report.

## 3. Execution steps (after approval, in this order)

1. Save a before-snapshot of every record in section 1, the exact change script and its undo script in the reviews folder.
2. Re-read the scope. If any count or id differs from section 1, stop and report without changing anything.
3. Notifications first:
   - 4 payment emails and 13 in-app rows: set to the existing terminal "skipped / suppressed" state with reason `qa_cleanup_cancelled`, no next attempt. Rows and their audit trail are kept.
   - 4 outbox rows: set to the existing terminal "dead" state with the same reason.
4. Sign-up code capture: switch off; expire any unverified test codes (currently none live). Captured rows are kept as evidence.
5. Remove the 18 role assignments and the 2 supervisory assignments, by id.
6. Accounts: set the 6 profiles to inactive, block sign-in, remove all open sessions, and replace each password with an unknown random value.
7. Record DEF-E3-85 in the pending development backlog (handover section 7 and tracker). It is already in the defect register as Open.
8. Verify and report (section 4).

Steps 3–6 run as one all-or-nothing change with built-in count checks; any mismatch cancels the whole change.

## 4. Verification and completion report

- Before/after counts: accounts 6 active to 0 active; sessions 289 to 0; role rows 18 to 0; supervisory assignments 2 to 0; capture on to off; pending test notices 21 to 0.
- Existing users unaffected: total accounts stay 70; non-test role rows stay 58 (76 minus 18); other supervisory assignments stay 126 (128 minus 2); no non-test notification row changed (compare counts by status before and after, excluding the 21 ids).
- No later external delivery: none of the 21 rows is in a state any worker or retry picks up; the test-identity registry (7 entries), origin stamp and all withholding checks remain in place and unchanged.
- One sign-in attempt with a test account in the browser must be refused (negative test only).
- Report: before/after table, remaining QA configuration (section 2b), notification status, unresolved issues, undo file locations.

## 5. Not done

No blanket rollback scripts, no deletion of business records or evidence, no change to standard role definitions, no functional fix rolled back, no backend redeploy, no publishing, no scheduler change, no further development. D2, SEC-01 A/B/C and AML-CLOSE-08/09 holds unchanged. Notification safeguards stay on.

## Technical details

- Tool: one transactional data change (not a schema migration); `DO` block asserts `GET DIAGNOSTICS` row counts (4, 13, 4, 18, 2, 6) and raises on mismatch.
- `notification_dispatch_log`: `status='skipped'`, `error='qa_cleanup_cancelled'`, `next_attempt_at=NULL`, `claimed_*=NULL` → `communication_state` derives to `SUPPRESSED`; `claim_email_retry_batch` only claims `status='failed'`. Immutability trigger protects subject/content/recipient; the audit trigger records each update.
- `notification_outbox`: `status='dead'`, `last_error='qa_cleanup_cancelled'`; `claim_notification_outbox` only claims `pending`. `retry_dead_notification_outbox` is a manual admin action; rows are in-app with no recipient, so no external path.
- `qa_otp_capture_settings.enabled=false`; `otp_verifications` for `%@qa.olras.invalid` with `verified_at IS NULL` get `expires_at=now()`. Function `send-registration-otp` is not redeployed.
- `sec_user_roles`: delete by the 18 ids; `entity_supervision_assignments`: delete by the 2 ids. `sec_roles` / `sec_role_permissions` untouched.
- Accounts: `profiles.status='inactive'`; `auth.users.banned_until` far future and `encrypted_password` set to a bcrypt of a random value; `DELETE FROM auth.sessions WHERE user_id IN (6)` (refresh tokens cascade). This mirrors `toggle-user-status` (profile inactive + ban). `pre_license_users` row for qa-e3-reg1 is left as evidence.
- Undo script only re-inserts the 18 role rows and 2 assignment rows from the snapshot; it does not lift the block, restore passwords, re-enable capture or reopen notices.
- Concurrency: `SELECT … FOR UPDATE NOWAIT` on the 21 notification rows, then updates guarded by `status='failed'` / `status='pending'` and `claimed_at IS NULL`.
