# Main closure update — 2026-12-26

Latest evidence is `.lovable/reviews/final-main-closure/`; earlier tracker entries below are historical, not reopened or promoted to main E2E.
- Migration inspection: 408 applied, consistent. No migration repair or database write.
- Administrator grants/responsibilities: BLOCKED. Rohit confirmed sign-in, but available session still identifies Anisha; exact existing-screen actions supplied separately. No officer grant or portfolio save.
- Master workbook reconciliation: v26 staged, 364 PASS (254 main / 110 isolated draft), 2 Partial, 3 Blocked, 0 Not tested. T01-04-B/C restored only from saved non-AML evidence; T01-04-A Partial, missing simulation.
- Four real applications: stage-1 Officer Review and stage-2 restricted role eligibility verified read-only; no real progression. Finance, fee and Fit & Proper decisions remain pending.
- Focused tests: 28/28 PASS. Main browser: profile required-password fields validated without a credential change.
- Regulator-sector evidence remains historical 99/100. Actual scheduler runs succeed, but no QA timed deadline or subsequent deduplication proof; E-04 incomplete.
- Recovery 3 cases Blocked; load performance Partial; no isolated restore/load environment supplied, no main load or restoration performed.
- Frozen AML portfolio broad-all-grant path remains source-confirmed; no AML change or new persona reproduction. RBAC/catalogue gaps unresolved pending exact-authority diagnosis.
- Final main suite: 3,661/3,671 PASS, ten failures (two frozen AML, five action coverage, three catalogue); no skipped tests. Platform build/typecheck OK.
- Production NO-GO pending configuration, independent main QA and all mandatory gates. No publish/deploy.

# OLRAS consolidated functional tracker (updated 27 Nov 2026)

Evidence levels: **E2E** = real browser write journey · **UI** = browser read-only, writes blocked · **ISO** = isolated or mocked test · **SRC** = source only. Only E2E counts as full functional verification.

| Module | Feature / workbook | Result | Defect | Fix | Retest | Blocker | Approval |
|---|---|---|---|---|---|---|---|
| 01 Config & master data | F01-01/02/06 | E2E pass (QA records) | Excel import, regulator switch, toast | Fixed | Pass (toast SRC) | — | — |
| 01 Form Builder | F01-03 | E2E draft + ISO 11 tests | Import fields lost | Fixed | Pass | Publishing not approved | — |
| 01 Workflow Designer | F01-04/05 | BLOCKED | Create function casts to a removed type | — | — | Backend | A |
| 02 Users/Roles | F02-05, F19-02 | Roles E2E; employees BLOCKED | Employee gets licensee notice | — | — | Backend | C |
| 02 Fees | F08 config | E2E pass | Calc rule without expression | Fixed | SRC | — | — |
| 03 Registration & Entity 360 | F03-01..06 | UI pass (22 sections) | Regulatory history 400 | — | — | Backend | B |
| 03 Person 360 | F03-04 | UI pass | Raw error code | Fixed | ISO | — | — |
| 03 Public register | F07 | UI | False "no matches" | Fixed | UI pass | Signed-out search works (E2) | PASS |
| 04 Applications | F04-01..07 | UI pass (11 tabs) | Communications tab 400 | — | — | Backend | B |
| 05 Fit & Proper | F05-01..06 | UI pass (hub + 14 pages) | — | — | — | Write tests | — |
| 06 Licensing lifecycle | F06 | UI: register, statuses, next actions | — | — | — | Write tests | — |
| Returns | F09 | UI: queue + filing (9 tabs) | — | — | — | Validation-rule saves 403 | D (held) |
| Payments / penalties | F08 | UI: list, penalty → enforcement link | — | — | — | No real payments | — |
| Prudential / assessments / actions | F10/F11 | UI: assessment (5 tabs), actions | — | — | — | — | — |
| Planning / examinations | F12/F13 | UI: plans, exam detail (6 tabs) | — | — | — | — | — |
| Conduct findings / investigations | F14/F15 | UI (7 tabs) | Correspondence tab 400 | — | — | Backend | B |
| Complaints | F15 | UI: list (22) | — | — | — | — | — |
| Enforcement | F16 | UI: detail (7 tabs) | — | — | — | — | — |
| Appeals | F06-08 | UI: APL-2026-000001 shown | — | — | — | No new appeal data | — |
| Correspondence | F17 | UI: inbox + thread (4 tabs) | — | — | — | — | — |
| Documents | F18 | UI: registry + detail | — | — | — | — | — |
| Notifications | F19 | UI: events, templates, settings | — | — | — | Real sends forbidden | — |
| Reports & dashboards | F20 | UI: catalogue (6 tabs); 44/46 opened earlier | — | — | — | Register grants held | D (held) |
| Audit | F21 | UI (earlier error-state fix) | — | — | — | — | — |

Sweep 27 Nov: 132 remaining-module pages opened signed in, 0 page crashes. 8 write attempts were blocked, so nothing was saved. Legacy addresses redirect to their current pages as intended.

**Not certified.** Write journeys outside Batch 1, workflow creation, ordinary-role access and the held security packages remain open.
Approvals A–D: `consolidated-approval-request.md`.

## Batch E1 — 2026-11-30 (approved fixes A, B, C, D4, E)
| Item | Result | Evidence |
|---|---|---|
| A workflow create | **PASS (browser, persisted)** | QA super admin created `QA-E1 Workflow` (0ef0556b-e69c-48ce-be0b-cdd3a1247a5d) under QA-B1 Regulator; 1 step stored with JSON actions; added the Approve step action through Edit Steps; both still there after reload. Publish not run (notifications, see N2). |
| B volatility | Applied; **1 of 3 PASS** | `fp_regulator_positions` 200. `correspondence_thread_feed` → missing column, `entity360_timeline` → blocked DELETE (B2, approval needed). |
| C employee notice | **PASS** for the portal notice | No `entity.*_user_created` events for 4 QA employees. **Defect N1:** a separate `user.role_changed` event emailed 3 real Super Admins (12 emails). |
| D4 form preview | **PASS (unit)** | `/preview/:versionId` now validates required/conditional fields; uploads are checked but not sent; test `formPreviewValidation.test.tsx`. Not browser-checked. |
| E QA identities | Created through the UI | qa-e1-analyst (Licensing Analyst), qa-e1-officer (Licensing Officer), qa-e1-supervisor (Executive Supervisor), qa-e1-approver (Approver/Decision-Maker), all @yopmail.com; forced password change verified for analyst and supervisor. |
| Role access (all 4 QA roles) | PASS (route-level) | All 4 denied /admin/users and /admin/regulators. /workflows open only to the officer (has workflow view). Returns queue open only to the approver. Correspondence denied to all 4. Dashboard, applications, licences and complaints open to all. /admin/fee-management is not a real route (page never renders), so no result. |
| QA-B1 Regulator | Reactivated for QA testing | It now appears in the header regulator list; retire it again after testing. |

## Batch E2 — 2026-12-01 (released G01, G08/G09/G10, G12, public register, D1, D3)
| Item | Change | Verification | Result |
|---|---|---|---|
| G01 | Applicants can save while status is `returned_for_correction` (approved SQL; rollback `sql-e2-g01-*.rollback.sql`) | Live definition diffed against approved text before apply | Applied; browser journey pending (needs a returned application owned by a test applicant) |
| G08/G09/G10 | Write grants on returns tables + appeal-event insert; RLS unchanged | Browser: Manage Validations → add rule saved (POST 201), persists after reload, deleted | PASS (G08); G09/G10 journeys pending |
| G12 | Read grants on appointments/ownership/parties; RLS unchanged | Not yet exercised in browser | Applied; check pending |
| 03 Public register | anon EXECUTE on `public_entity_register_search` (fields gated by publication policy) | Browser signed-out at /registry/entities: search call 200 | PASS — F07 hold cleared |
| D1 | Active discount/exemption rules apply to new configured-fee assessments (priority order; % then fixed; floor 0; exemption stops); calculation rules not applied; no new columns; existing assessments never recalculated | Rolled-back DB test: 1000 → 850 (10% + 50), exemption → 0, floor → 0; conditions eq/gte verified | PASS (logic); only existing rule is inactive so no live charge changes |
| D3 | Disabled duplicate rules drop mapped score parts (email, institution, keyword); unmapped rules shown "Not scored" | Applied; all three mapped rules currently enabled, so output unchanged | Applied; browser check pending |

Still held: D2, SEC-01 A/B/C, AML-CLOSE-08/09. Maker-checker journeys still need two separately-roled QA users (QA Approver has legacy admin).

## Batch E3 — 2026-11-30 (functional verification, in progress)
| Item | Evidence (browser unless stated) | Result |
|---|---|---|
| QA Approver legacy admin | Read-only check: `user_roles` has no row for qa-e1-approver; only sec role Approver/Decision-Maker | Already removed — PASS |
| QA sessions | All 4 qa-e1 accounts banned (inactive) since E1 | Revoked; must be reactivated via UI before maker-checker runs |
| Public register search (signed out) | `/registry/entities` → RPC 200, 25 rows; fields only legal/trading name, sector, status, licences, slug, policy — no confidential fields | PASS |
| Public register detail (signed out) | Approved 30 Nov with conditions. Added a narrow wrapper `public_entity_register_detail_public` (SQL + rollback `sql-e3-public-register-detail*.sql`) with allow-listed keys and no licence conditions; the original function is unchanged. Browser signed out: Basseterre Building Society detail opens. API (anon): wrapper 200; original detail 401; licensees/licenses/ownership/appointments/enforcement tables 42501; unknown slug → found:false | **Fixed + retested PASS** |
| G12 Approved Persons register | Super admin: Generate → 50 rows (45 approved / 5 pending) | PASS (authorised); denial check pending QA user |
| G12 Ownership/UBO register | Super admin: Generate → 11 rows; 2 rows with blank owned-entity name | PASS with defect (name lookup) — open |
| D3 duplicate hub | Defect: stat cards showed 0 active rules / 0 linked (key mismatch). Fixed in DuplicateDetectionHub; retest shows 7 active rules, "Not scored" label on unmapped rule | Fixed + retested PASS (UI); on/off toggle journey pending |

Cumulative (E2E browser only): features 7/123 pass · test cases 15 pass / 1 fail / 0 blocked / 353 remaining of 369 · journeys 1/26 (E1 workflow). External emails this batch: 0.
Open blockers: QA identities inactive (needed for G01, maker-checker, denial tests, D1 persisted assessment).

## E3 — QA account reactivation (2026-11-30)
- 4 QA staff moved from public yopmail addresses to controlled `@qa.olras.invalid` identities (QA-only `replace_qa_email` action in manage-web-user; refuses non-QA accounts).
- Passwords rotated server-side; toggle-user-status now never emails a temporary password to QA identities. Old sessions invalid after ban + password change. force_password_change=true.
- Reactivated; all 4 sign in. QA Approver: no legacy role. Analyst/Officer/Supervisor: one legacy role + one SEC role each. Non-skipped email dispatches in window: 0.
- Pending retests 1–10 and batches A–D: not yet executed in this round. Counts unchanged: 7/123 features, 15/369 passed, 1 failed, 353 remaining, 1/26 journeys.

## E3 — retained QA function changes, verification (2026-11-30 11:3x UTC)
- replace_qa_email: QA Analyst → 403; QA Approver (after role fix) → 403; Super Admin on a business user → 400; Super Admin with non-QA target address → 400. PASS.
- Password-reset QA skip: matches only 5 QA/agent-test profiles; 0 "Password Reset" notifications; responses carry no password. PASS. Rollback: `rollback-e3-qa-functions.md`.
- **SEC-E3-01 (open finding, not fixed):** toggle-user-status emails the temporary password in plain text to non-QA users.
- **INCIDENT E3-N2:** 3 real emails (user.role_changed) went to 3 real administrators at 10:28 UTC about the deleted temporary test user 979f8281. QA suppression could not match because the user's profile no longer exists. Payloads were not inspected in mailboxes.

## QA role minimisation
- Approver: profiles.role `admin` → `supervisor` (this legacy label passed the admin check in manage-web-user). No user_roles row.
- Supervisor: legacy user_roles `analyst` removed; profiles.role → `supervisor`. Its SEC role `executive_supervisor` still grants supervisory_spine.create/edit/submit, application_management.approve and report_management.create. Those are global role definitions and were left unchanged; it must not act as maker in maker-checker tests.
- Analyst (`analyst`) and Officer (`licensing_officer`) keep their legacy role, which matches their SEC role and is read by has_role RLS paths.

## Retest results
1. Ownership/UBO blank names: cause found. Rows 5c1f0004/5c1f0005 are owned by a party (owned_party_id) with no owned_entity_id, and `_shared/report-generator.ts` enriches the owned name only from licensees. This is a relationship display issue, not missing data. The fix belongs in the backend generator, so it is BLOCKED pending approval.
2. Report access (read-only preview): Super Admin 11 / 50 rows; QA Analyst 403 on both; Officer/Supervisor/Approver 0 rows (QA regulator scope); signed-out 401. PASS (4 cases).
3–10: not executed this round.

Cumulative: 8/123 features; 19/369 passed, 1 failed, 1 blocked, 348 remaining; 1/26 journeys.

## E3 — Ownership/UBO fix + retest 3 (2026-11-30 ~11:40 UTC)
- Ownership/UBO register (approved backend fix): the report now names party-owned holding companies through `parties` (caller-scoped). All 11 rows have names; rows 0004/0005 show "Nexus Caribbean Holdings Ltd"; the other 9 are unchanged. Access unchanged: Super Admin 11, QA Analyst 403, scoped staff 0, signed out 401. PASS. Rollback: `rollback-e3-ownership-names.md`.
- Duplicate rules (browser, Super Admin): "Exact phone match" switched off → saved → off after reload, then switched on → saved → on after reload. Original state restored. The scoring function reads `enabled`. PASS (2 cases). The score effect on real candidates was not exercised: it needs QA complaints, and creating them could fire notifications (blocked by E3-N2).
- E3-N2 fix prepared, NOT applied: `sql-e3-n2-qa-origin.sql` / `.rollback.sql` (durable QA identity registry + qa_origin stamp). Awaiting approval.
- Not run: retests 4–10 and batches A–D (most need QA applicant/licensee activity that can fire notifications to real recipients until E3-N2 is deployed).

Cumulative: 9/123 features; 22/369 passed, 1 failed, 0 blocked, 346 remaining; 1/26 journeys.

## E3-N2 fix applied and verified (2026-11-30 11:49 UTC)
- Applied: migration `e3_n2_qa_origin` (exact SQL and rollback in `sql-e3-n2-qa-origin.sql` / `.rollback.sql`). Deployed only `dispatch-notification-event` (reads the stored `qa_origin` by `_queue_id`, then checks the registry).
- Registry backfilled: 5 current QA identities + deleted temporary user 979f8281.
- Trigger checks (rolled back): deleted temporary user → QA; business user → not QA; caller-supplied `qa_origin=true` on insert → stored false; update to true → kept false; QA target in payload → QA; QA regulator → QA. PASS.
- Unauthorized: QA Analyst read/insert on the registry → 403; direct queue insert → RLS refused; queue update → 0 rows. PASS.
- Live role grant and removal on the QA Approver: 2 queue rows flagged QA; after the worker ran, every email row was `skipped` and every in-app row `delivered`; 0 external emails. PASS.
- Not yet exercised live: QA user creation/deletion through the UI, QA complaint and QA application dispatch (stamp logic covered by the trigger), and a real business notification dispatch (would email real people; covered only by the trigger check).
- Legacy roles: 38 RLS policies and 11 database functions reference `analyst`/`licensing_officer`, so the Analyst and Officer keep their legacy roles (required).
- Functional retests 3 (score effect) to 10 and batches A–D: not run this round.

Cumulative: 9/123 features; 22/369 passed, 1 failed, 0 blocked, 346 remaining; 1/26 journeys.

## E3 — Retest 3 + Journey 2: complaint intake → duplicate scoring → review (2026-11-30 ~12:10 UTC)
Browser, Super Admin, no regulated entity; complainant email is a registered QA address. 3 new QA complaints only ("QA-E3 duplicate scoring check on-1/on-2/off-3").
- Exact email ON: on-1 + on-2 → pair score 78 (email exact, subject 0.89, description 1.0), recommendation link. PASS.
- Exact email OFF (UI switch, saved, reloaded): off-3 with the same email → no pair. PASS (rule switch changes the score). Switch restored ON via UI and confirmed after reload.
- Review: pair listed "pending", then Link → "linked" after reload. PASS.
- Notifications: 8 queue events, all qa_origin=true; 31 email dispatches all skipped, 0 sent; in-app delivered. PASS.
- Fixed: Dismiss/Link/Merge were icon-only buttons with no name; they now have accessible names (frontend only). PASS.
- **D3-F1 (FAIL, needs backend approval):** the "Run detection" button calls `detect_complaint_duplicates`, which uses fixed weights (email 40, complainant 30, institution 15, product 10, type 5) and ignores the rule switches and weights. Only the automatic on-create scoring honours them. Not changed.
- Journey 2 (complaint intake → automatic duplicate scoring → officer review/link): COMPLETE.
- Not run this turn: retests 4–10 and batches A–D.

Cumulative: 10/123 features; 27/369 passed, 2 failed, 0 blocked, 340 remaining; 2/26 journeys.

## E3 — D3-F1 fixed: manual "Run detection" uses the canonical scorer (2026-11-30 ~12:15 UTC)
- Change: `detect_complaint_duplicates` now calls `generate_complaint_duplicate_candidates` (the on-create scorer) for each complaint in its window. Same permission check and result shape. Pair creation is skipped when any pair for the two complaints exists, so decisions are never touched. Exact SQL `sql-e3-d3f1-detect.sql`, rollback `sql-e3-d3f1-detect.rollback.sql` (verbatim previous definition). Migration `e3_d3f1_detect_canonical`.
- Window held only the 3 QA complaints, so no business complaint was scored.
- Browser, Super Admin: Exact email OFF → Run detection → "0 new pair(s)". PASS (disabled rule contributes nothing).
- Exact email ON → Run detection → "2 new pair(s)" (off-3 with on-1 and on-2, score 76 = 40 + 20×0.78 + 20×1.0, the same formula and weights as the automatic on-1/on-2 score of 78). PASS (manual = automatic).
- Run again → "0 new pair(s)". PASS (no duplicate pairs). Linked pair on-1/on-2 still linked; all 29 earlier pairs unchanged (total 32 = 29 + 3 QA). PASS.
- Rules restored and confirmed: same_issue off, all others on, as before. External emails sent in the last hour: 0. PASS.
- Unauthorized: signed out → 401 permission denied. PASS. QA Analyst and QA Approver CAN run it: the existing rule allows anyone with complaint `view` (`has_complaint_perm` maps view_all → view). This was preserved as required. **Finding D3-F2 (needs a decision):** should running detection need triage/edit rather than view?
- **Finding D3-F3 (needs a decision):** the weight sliders on Detection Rules save but do not change the score. Real weights live in `complaint_duplicate_scoring_config` (email 40, institution 20, subject 20, description 20, min 50), which has no editing screen. The "weight change changes score" test could not be passed without a semantic change, so it is not run.
- Retest 4 (application correction): **BLOCKED.** No QA applicant exists (the registry holds 4 QA staff + 1 deleted agent identity). Self-registration needs an emailed OTP: a QA (.invalid) address cannot receive it, and a real address would send a real email. Unblocking needs an approved way to create a QA applicant without sending email.

Cumulative: 10/123 features; 33/369 passed, 1 failed (D3-F1 now passes), 1 blocked, 334 remaining; 2/26 journeys.

## E3 — QA applicant created; Retest 4 started (2026-11-30 ~12:25 UTC)
- QA applicant `qa-e3-applicant@qa.olras.invalid` (3222e52d) created through the admin `create-web-user` path with the system Applicant role and no email. It was auto-registered in `qa_identity_registry`, 2FA off, forced password change on. Emails sent: 0. PASS.
- Browser: applicant signed in → forced password change → dashboard. PASS (2 cases). New Application wizard step 1 loads; QA-B1 sector → sub-sector → category cascade works. PASS.
- **Retest 4 BLOCKED (configuration, not a defect):** the only isolated QA category (QA-B1 Category Edited) shows "No published forms found for this category", so Proceed to Forms stays disabled. Using a business sector would put a QA application into real officers' queues, so it was not done. Next step: publish a QA form for QA-B1 through Form Builder (Batch A journey), then continue the application → return for correction → save → resubmit.

Cumulative: 10/123 features; 36/369 passed, 1 failed, 1 blocked, 331 remaining; 2/26 journeys.

## E3 — 2026-11-30 (form setup, Retest 4, workbook)
- DEF-E3-01 fixed: Form Builder now loads an existing form in its own regulator's taxonomy (was blank). Retested: QA-B1 Form opens.
- QA taxonomy: QA-B1 Sub-Sector and Category activated via Master Configuration (QA-only records); persisted after reload.
- QA-B1 Form assigned to the QA category, saved and published (QA-only form); applicant wizard shows "1 mandatory form(s)".
- Retest 4 BLOCKED — DEF-E3-03: `create_application_draft` refuses with REGISTRATION_HANDOFF_REQUIRED; a handoff needs self-registration with an emailed OTP a QA address cannot receive. Proposed fix needs approval (QA-only OTP capture, no email). Retests 5–7 (licensee-side) depend on the same blocker.
- DEF-E3-04: regulator switcher component is not rendered anywhere; staff cannot change the active regulator in the UI.
- Workbook `OLRAS_Master_Certification-E3.xlsx` (Files): 19 PASS, 2 Blocked, 24 Deferred/frozen (AML), 324 Not tested; 10 defects; 9 evidence rows. Dashboard evidence-backed passes stay 0 until an independent reviewer signs each pass (workbook rule).
- Totals: 369 cases — 19 PASS (+ earlier non-workbook checks), 2 Blocked, 24 frozen, 324 not tested; journeys 0/26 fully passed (J15 partial, J04 blocked). External emails sent: 0. No app publishing.

## E3 — 2026-11-30 13:00–13:15 UTC (QA registration codes)
- Applied `e3_qa_otp_capture` (SQL + rollback: `.lovable/reviews/sql-e3-qa-otp-capture*.sql`) and deployed `send-registration-otp`: @qa.olras.invalid codes go to a service-role-only mailbox instead of email; read only via `qa_registration_otp_read` (super admin, QA address, switch on). Disable: set `qa_otp_capture_settings.enabled=false`. Expiry, single-use and rate limit unchanged; real-user path unchanged.
- Verified: send response contains no code; anon RPC 401 / table 42501; QA Analyst RPC 403 FORBIDDEN / table 403; Super Admin on real address 403 QA_IDENTITY_ONLY, on look-alike domain 403, direct table 403.
- Browser journey PASS: signed-out public registration (7 steps) for qa-e3-reg1@qa.olras.invalid → code read by test team → verified → document upload → declarations → submitted REG-2026-000206 (registration fdf80f17…, user d608b1e1…). QA-B1 Sector activated via Master Configuration (it now appears on public registration; deactivate after certification).
- INCIDENT E3-N3: the submission's events (2× user.role_changed, registration.new_submission, registration.workflow_started) were not marked QA (new registrant lives in pre_license_users, not profiles/registry). 9 emails reached 3 real staff addresses at 13:07 UTC (notices only; no code or password). The registrant's own emails were skipped. Fix deployed 13:1x: `_shared/qa-suppression.ts` also withholds when the payload carries a QA address or the ids resolve to a QA pre-licence user (dispatch-notification-event, send-notification). Not yet re-exercised by a new event. Testing paused at registration review.

### 2026-11-30 13:4x UTC — Registration approval (REG-2026-000206)
- Four QA staff accounts set permanent passwords via the normal forced-change screen (no email path).
- QA-E1 Workflow single step is assigned to Super Admin; QA Officer could view but had no action (expected). Approved in the browser as the break-glass Super Admin with remarks → toast "Registration approved.", status Approved. PASS (registration approval journey).
- DEFECT E3-REG-01: Preview & Send dialog subject/body showed an unresolved `{{step_name}}` placeholder while sending.
- INCIDENT E3-N4: the approval's `registration.step_entered` event carried only the registration id (no QA address, no QA user id), so it was not recognised as QA. 3 emails reached real staff at 13:42:07–10 UTC (super_admin@, rohit@, system_administrator@ mishainfotech.com): step-entered notices only, no code or password. registration.approved / workflow_completed emails to the QA registrant were skipped. Fix deployed ~13:42–13:43: `_shared/qa-suppression.ts` now also withholds when an id resolves to a registration with a QA email (dispatch-notification-event, send-notification redeployed). Not yet re-exercised. Testing STOPPED per instruction.

## E3 — 2026-11-30 13:55–14:10 UTC (application journey, Retest 4)
- Applicant qa-e3-reg1 (approved registration REG-2026-000206) signed in; New Application draft created for QA-B1 category — REGISTRATION_HANDOFF blocker cleared. PASS.
- Form QA-B1 Form filled across 3 sections and submitted (1/1 Completed); documents, review declaration. PASS.
- DEF-E3-05: payment step says "No fees configured… proceed without payment" but the server refuses submission ("No completed payment found"). Zero-fee categories cannot be submitted. Not changed (mandatory-payment rule). Workaround: QA-only fee "QA-B1 Application Fee" EC$10 created in Fee Management (QA regulator, QA category) via the UI; remove after certification. Payment step shows "$10.00" though fee is XCD (display defect DEF-E3-05b).
- Simulated payment PASS; submission PASS → APP-2026-002020 status Submitted 14:03:16 UTC.
- No approval workflow is configured for the QA category; the manual fallback panel offers Approve/Reject/Request Resubmission. Final approval requires the governed workflow, so approval is BLOCKED until a QA approval workflow is assigned.
- DEF-E3-06 (fixed, frontend): Request Resubmission dialog lost its rationale (stale state) and refused with "Please provide remarks". `ApplicationDetail.tsx` now passes the rationale directly. Retested: "Resubmission requested. Applicant has been notified." PASS.
- Applicant "Resubmit Application" resubmits immediately without opening the forms (resubmitted 14:07 without a correction — recorded, not a pass for correction). Returned again for correction (14:08).
- **DEF-E3-07 BLOCKER:** correcting the form in Submitted Forms → Save Draft refuses "APPLICATION_NOT_EDITABLE". `application_draft_save` allows 'resubmission_required' but the real status is 'resubmission_requested'. Proposed one-word fix saved, NOT applied: `sql-e3-g01b-resubmission-editable.proposed.sql`. Correction → resubmit → approval stop here. Application left in Resubmission Requested.
- INCIDENT RISK E3-N5 (contained, no email sent): payment.received created 4 staff email rows that failed on a missing `receipt_number` placeholder before the QA check, scheduled to retry in 15 min. send-notification now re-checks QA origin from the stored log row on every direct/retry send, and the QA check resolves payments to their application (`_shared/qa-suppression.ts`); both functions redeployed 14:06 UTC, before the retry time.
- Emails since 13:50 UTC: 0 sent. Suppressed: application.submitted.applicant, application.resubmitted.applicant (qa_suppressed). payment.received ×4 failed (placeholder), retry now QA-blocked.
- Template defect DEF-E3-08: payment.received email needs `receipt_number`, which the simulated payment leaves empty.

### E3 application journey — correction fix (2026-11-30 14:24–14:27 UTC)
- Applied migration `e3_g01b_resubmission_editable` (owner approved): `application_draft_save` allow-list gains `resubmission_requested`; nothing else changed. SQL `sql-e3-g01b-resubmission-editable.sql`, rollback (verbatim prior definition) `sql-e3-g01b-resubmission-editable.rollback.sql`. DEF-E3-07 fixed.
- PASS (browser, QA applicant): Submitted Forms → field corrected → Save Draft → "Form saved"; value persisted after reload.
- PASS (DB read-only): Resubmit Application → status `submitted`, updated 14:25:40 UTC. Minor: the page did not show "Submitted" without reload (not yet confirmed as defect).
- Resubmission email notices: reviewer row suppressed (no recipient); no email row to anyone.
- **INCIDENT E3-N6:** at 14:15 UTC the system-health alert `system_health.smtp_failure_threshold` sent 3 emails to real staff (super_admin@, system_administrator@, rohit@mishainfotech.com), triggered by the 8 failed QA payment emails (receipt_number placeholder). QA origin is not carried into system-health alerts. Testing stopped. Not fixed.
- Approval not run: no approval workflow on the QA category (still blocked) and testing stopped on E3-N6.

## E3 — 2026-12-01 04:30–05:00 UTC (approved E3-N6 + DEF-E3-08 fixes, approval workflow set-up)
- **E3-N6 fix (owner approved, deployed):** `notification-system-health-monitor` now splits the last-60-minute failures into genuine / QA-originated / unclassified (`classify.ts`); only genuine failures count toward the unchanged thresholds (3 email / 60 min) and recipients. Failures that cannot be classified are not counted and are reported separately (function log + response counts) — this record is NOT durable (no table); recorded as open point N6-a. `_shared/qa-suppression.ts` also resolves QA origin through the linked record (workflow, fee, receipt, renewal, return, licence, regulator-owned config). Evidence: unit test `classify_test.ts` 4/4 pass. NOT yet verified against live rows (the QA payment failures are older than the 60-minute window; no retry was forced). Rollback: `rollback-e3-n6-health-monitor.md` (written before the later record-lookup extension — to undo fully, redeploy the three functions from commit `b34c24108`).
- **DEF-E3-08 fix (owner approved, applied):** migration `e3_def08_payment_receipt_number` — payment notice carries the real receipt number (payment row, else latest non-voided receipt), otherwise leaves it empty and passes the transaction reference separately as `payment_reference`. Dispatcher treats a placeholder used only inside its own optional block as optional. SQL/rollback: `sql-e3-def08-receipt-number.sql` / `.rollback.sql`. No payment, receipt or historical notice changed or retried. NOT yet verified with a new payment. Open point DEF-E3-08a: the email wording does not yet show the payment reference when no receipt exists.
- **QA approval workflow (browser, Super Admin): PASS.** "QA-E3 Application Approval" created for QA-B1 regulator/sector/sub-sector/category; step 1 QA Officer Review (Licensing Officer, remarks required, Approve → next), step 2 QA Approver Decision (Approver/Decision-Maker, Approve → Mark as Approved); published v1. Server confirms the application's category now resolves to this workflow (2 steps, enabled).
- Publishing notices: 5 email rows, all skipped `qa_suppressed`; in-app delivered. Note: the queue flag for this event stayed `qa_origin=false`; the block came from the dispatcher's record lookup.
- **QA staff passwords (browser): PASS.** Reset for the four QA staff on Users screen, then each signed in and set a permanent password on the forced-change screen. No email rows created.
- **Maker-checker approval of APP-2026-002020: BLOCKED (not run).** The application was submitted before the workflow existed, so it has no workflow attached; the officer sees only the direct "no workflow" Approve/Reject/Request Resubmission panel. The workflow attaches at (re)submission, which needs the QA applicant. The applicant's sign-in details were lost in a sandbox restart; applicant accounts are not on the Users screen and "Forgot password" would send an email, so there is no email-free normal-screen way to regain access. Direct approval was NOT used (it would bypass maker-checker). Licence issue and post-licence journeys depend on this.
- Email check 04:30–05:00 UTC: 0 sent, 0 queued/retrying, 0 system-health alerts today.
- Counts unchanged from last snapshot except evidence added above; workbook not yet updated for this round.

## E3 — 2026-12-01 05:11–05:22 UTC (applicant access restored, maker-checker approval of APP-2026-002020)
- **Applicant access (owner approved "Set its password directly"):** one password set for qa-e3-reg1@qa.olras.invalid only (single guarded data update on that account; no other account, no email row). Applicant then signed in through the normal sign-in screen. PASS.
- **QA Officer / QA Approver access:** sign-in details were lost again in a sandbox restart. Reset on the Users screen (Reset password) as Super Admin, then each set a permanent password on the forced-change screen. No email rows. PASS.
- **Return for correction (browser, Super Admin):** Current Step → Request Resubmission with rationale → "Resubmission requested". PASS.
- **Applicant resubmission (browser):** Resubmit Application → server `verify-and-submit` 200 "Application resubmitted successfully", workflow attached. DB read-only: status `submitted`, workflow `QA-E3 Application Approval`, current step = step 1 (05:14:47 UTC). PASS (workflow attach on resubmission).
- **DEF-E3-09 (fixed, frontend):** after the successful resubmission the page showed "Resubmission failed: You are not entitled to act on this application" and kept the Resubmit button, because the extra activity note (`application_record_action`) is refused for the applicant. `ApplicationDetail.tsx` no longer treats that refusal as a failed resubmission. Fix NOT yet re-exercised in the browser (needs another returned application). Open point DEF-E3-09a: the applicant's "resubmitted" activity note is not recorded (server refusal unchanged).
- **Step 1 — QA Officer Review (browser, QA Officer): PASS.** Remarks entered → Approve → Preview & Send → Confirm & Send → "Application forwarded to the next review step."; step 1 shows "Approved by QA-E1 Officer", level 2 of 2 pending. DB: status `in_progress`, current step = step 2 (05:19:15 UTC).
- **Maker-checker negatives: PASS.** Before step 1 the QA Approver saw no Approve action on step 1 (note box only). After step 1 the QA Officer is refused on step 2 (`WRONG_APPROVER`).
- **Step 2 — QA Approver Decision (browser, QA Approver): FAIL / BLOCKED — DEF-E3-10.** The screen offers Approve (`user_can_act_on_workflow_step`: can_act/can_approve true) but `perform-workflow-action` answers 403 "Forbidden": the Approver/Decision-Maker role has `application_management.approve` but not `application_management.workflow_action` (officer role has both). Nothing was changed; application remains at step 2, in progress. Role change is outside the standing approvals — owner decision requested. Licence issue and post-licence journeys still depend on this.
- Minor display notes (not yet confirmed as defects): after step 1 the "Current step" header still named QA Officer Review until reload; step card showed "32% consumed · deadline 2 Dec 14:03" while the SLA evidence showed due 3 Dec 05:14.
- **Email check 05:10–05:22 UTC:** 0 sent, 0 failed/waiting, 2 blocked (`application.resubmitted.reviewer`, qa_suppressed), in-app delivered; 0 system-health alerts today. `application.approved_step` and `regulator.action_taken_on_application` produced in-app rows only.
- Workbook not yet updated for this round.

## E3 — 2026-12-01 05:22–05:30 UTC (DEF-E3-10 Approver permission — owner approved, NOT yet applied)
- Owner approved adding only `application_management.workflow_action` ("Workflow Action") to Approver/Decision-Maker through the normal Roles & Permissions screen, with conditions.
- **Pre-change checks (read-only):**
  - Holders: only qa-e1-approver@qa.olras.invalid (active, no end date) in `sec_user_roles`; the same single user in legacy `user_dynamic_roles`. No role inheritance columns exist; role templates do not assign users. Confirmed: no real user holds this role.
  - Role: system role, internal, key `approver_decision_maker_b5c0d563`, description "Final approver / decision-maker."
  - Appropriateness: role already holds `application_management.approve/reject/view` and `registration_management.workflow_action`; Licensing Officer, Analyst, Licensing Analyst and Licensing Supervisor already hold the application `workflow_action`. The permission only lets the server accept a step action; step assignment (`WRONG_APPROVER`) still decides who may act. Confirmed as a configuration defect (DEF-E3-10, OPEN).
  - **Existing permissions (rollback baseline, 30):** application_management.approve, .reject, .view; complaint_management.edit, .view; enforcement_management.refer; license_appeals.assign_panel, .create, .decide, .edit, .manage_config, .view, .view_all_entities; license_management.approve, .manage_certificates, .view; licensing.approve, .conditional_approve, .issue_digital_license, .override_ai_recommendation, .reject, .sign_enforcement_order, .view; registration_management.approve, .reject, .view, .workflow_action; report_management.view; returns_management.approve, .view.
  - Rollback: on Roles & Permissions, edit Approver/Decision-Maker and untick Application Management → Workflow Action; expected result is the 30 permissions above.
  - Notification safety: the save command (`sec_save_role`) writes audit history only; it queues no notification, and no notification trigger exists on the role tables. No notification template exists for a role-permission change.
- **BLOCKED — not applied:** the Roles & Permissions screen needs a Super Admin. The browser session available this turn is anisha.k@mishainfotech.com (licensee account, no role-management permission); signing in as a named Super Admin is refused for a non-admin workspace member, and no QA account has role-management permission. No role, permission or record was changed. APP-2026-002020 remains at step 2 (in progress).
- Not run (depend on the change): approver final approval, QA Analyst refusal (analyst sign-in also lost; reset needs Super Admin), out-of-scope workflow refusal, audit-history check, licence issue, Entity 360, licensee portal, renewal, variation.

## E3 — 2026-12-01 05:24–05:30 UTC (role change pre-checks, session rohit@ Super Admin)
- Re-confirmed (read-only): Approver/Decision-Maker (`b5c0d563…`) held only by qa-e1-approver@qa.olras.invalid (active) in `sec_user_roles` and legacy `user_dynamic_roles`; 30 canonical permissions; no application `workflow_action`. A second, unheld role "Approver / Decision-Maker" (`bef85f9b…`, 17 permissions) exists and is not touched.
- **HELD — role NOT saved. New defect DEF-E3-11 (OPEN, high):** the Roles & Permissions editor loads and saves the legacy permission list (`role_permissions`, 29 for this role), and `sec_save_role` then deletes every canonical permission without a legacy twin. For this role, saving would add `application_management.workflow_action` but remove `enforcement_management.refer` (no legacy catalogue entry, so it cannot be re-ticked). Other roles carry canonical-only permissions too (e.g. Conduct Supervisor 44, Licensee Primary User 30, Fit & Proper Supervisor 28, System Administrator 21) — any save on this screen would silently strip them. No role was saved; no fix applied (backend change needs approval).
- Other effects of a screen save (no effective access change): role category set from blank, access summary rewritten, explicit "all" scope entries added for modules that already default to "all"; `system_role` unchanged.
- Owner decision requested: add the single permission directly / save on screen anyway / leave unchanged. APP-2026-002020 remains at step 2.
- **Checks that did not depend on the role change (05:31–05:36 UTC):**
  - QA Analyst password reset by Super Admin on the Employees screen, then forced password change in the browser — PASS; no email row created (dispatch log empty since 05:22 UTC).
  - QA Analyst opens APP-2026-002020 → Current Step: sees step 2 "Pending: Approver/Decision-Maker", no Approve/Reject control, remark-only box — PASS (unauthorised user cannot approve, UI).
  - Negative authorisation (API, allowed for negative tests) on step 2 approve: Analyst 403 `WRONG_APPROVER`; Officer (step-1 maker) 403 `WRONG_APPROVER`; Applicant 403 Forbidden — PASS. Application unchanged at step 2.
  - Read-only sweep of 264 staff screens as Super Admin started (results: `/tmp/browser/sweep/results.jsonl`); first 38 screens: no crashes or failed data calls. Observations to confirm: `/admin/integration-logs` shows the text "undefined".
- Still open, waiting on the owner's choice for DEF-E3-10/DEF-E3-11: approver final approval, out-of-scope workflow refusal, permission-change and approval audit entries, licence issue, Entity 360, licensee portal, renewal, variation.

## E3 — 2026-12-01 05:32–05:40 UTC (DEF-E3-10 applied, final approval attempt)
- **DEF-E3-10 change applied (owner chose "Add it directly, nothing else"):** one canonical grant `application_management.workflow_action` on Approver/Decision-Maker (`b5c0d563…`) plus one audit row `security.role_permission_granted`. SQL `sql-e3-def10-approver-workflow-action.sql`, rollback `.rollback.sql` (saved before applying). Verified read-only: 31 permissions, `enforcement_management.refer` kept, 1 holder, 1 audit row, 0 notification rows. Legacy mirror `role_permissions` NOT written (guarded), so the Roles screen will show this box un-ticked and a screen save would remove it again (part of DEF-E3-11). Add to final configuration review and rollback checklist.
- Browser, QA Approver on APP-2026-002020 step 2: `user_can_act_on_workflow_step` → can_act true (DYNAMIC_ROLE_MATCH), Preview & Send dialog opens, permission gate passed — DEF-E3-10 permission part works. **Not yet resolved**: final approval did not complete.
- **New blocker DEF-E3-12 (OPEN, high):** final approval refused 422 `BUSINESS_CONFIGURATION_REQUIRED` — gate `fit_and_proper`: "Regulator has not declared whether fit & proper applies to this licence type". `licensing_gate_configs` holds exactly one row (regulator 8dd8ac87…, seeded); no screen in the app writes this table or `application_fp_links`, so no other regulator can reach final approval through the UI. Other gates PASS (registration handoff, workflow, forms 1/1, fees 10 verified, coordination). Refusal audited (`application_final_approval_blocked`). Proposed QA-only row saved, NOT applied: `sql-e3-def12-qa-fp-gate.proposed.sql` (+ rollback). Owner decision requested.
- Observation: the Preview & Send dialog for the final Approve uses template "Application forwarded to next level" for event `application.approved_step` on the last step (wording mismatch; to confirm after approval runs).
- Emails 05:32–05:40 UTC: 0 notification queue rows, 0 dispatch rows (nothing sent, nothing waiting). Audit: `security.role_permission_granted` 05:33:38, `application_final_approval_blocked` 05:34:03. Application still `in_progress` at step 2.
- Read-only sweep as Super Admin, 231 of 264 staff screens so far: 227 open with no crash or failed data call. **DEF-E3-13 (OPEN):** `/governance/ai/activity`, `/governance/ai/assurance`, `/governance/ai/exceptions` — data call to `ai_governance_activity_presentation_v` refused (403) even for Super Admin. **DEF-E3-14 (OPEN, low, to confirm):** `/admin/integration-logs` shows the text "undefined". Sweep is page-load evidence only (UI level), not a functional pass.
- Sweep complete (05:30–05:40 UTC): 264 staff screens opened as Super Admin, 0 crashes; 260 with no failed data call or error text. Only issues: DEF-E3-13 (3 AI governance screens, 403) and DEF-E3-14 (integration logs "undefined"). `/settings/notifications` loads normally (its "Access Denied" text is an event name, not a refusal). AML screens were excluded (frozen).

## E3 — 2026-12-01 05:37–05:40 UTC (DEF-E3-12 applied, final approval, licence issued)
- **DEF-E3-12 workaround applied (owner approved):** one row in `licensing_gate_configs` — `fit_and_proper` = `NOT_APPLICABLE` for QA-B1 Regulator (7ddec9a7…) only. SQL `sql-e3-def12-qa-fp-gate.sql`, rollback `.rollback.sql` (saved first). Pre-checks: `NOT_APPLICABLE` is one of the two values the table allows (REQUIRED / NOT_APPLICABLE); APP-2026-002020 has 0 linked F&P assessments and no entity with controlled functions. Post-checks: the only other row (regulator 8dd8ac87…) unchanged (updated 2026-09-01); the new row is regulator-scoped so it matches 0 applications of other regulators; only APP-2026-002020 exists under the QA regulator. No function, policy or other setting changed. **Finding stays OPEN:** no screen (Regulator Management, Master Configuration or any other) reads or writes `licensing_gate_configs` or `application_fp_links` — the setting cannot be configured through the UI. **Fit & Proper is NOT functionally verified by this workaround**; its assessment, recommendation and approval journeys remain to be tested separately. Cleanup checklist: remove this row after certification.
- **PASS (browser, QA Approver): final approval of APP-2026-002020** — Preview & Send → Confirm & Send → "Application approved! License: LIC-2026-000168"; workflow completed, final outcome approved. Read-only confirmation: application `approved`, licence `b69c4767…` active, valid 2026-12-01 → 2027-12-01, licensee/entity `c25f633d…` provisioned. Audit: `application_final_approved`, `workflow.step_completed`, `entity_provisioned`, `application.approved`. **DEF-E3-10 RESOLVED (retested).**
- Maker-checker: step 1 by QA Officer, step 2 by QA Approver (different users); officer and analyst refused on step 2 (earlier entry).
- Emails at 05:40 UTC: 0 dispatch rows; one queued event `application.decision_dispatched` stamped QA-origin (pending) — to re-check after dispatch.
- Observation DEF-E3-15 (low): the approver's view shows "Step 1 · Approved by Unknown user" (officer's name not resolved for another role); the officer's own view showed the name.

## E3 — 2026-12-01 05:40–05:50 UTC (post-licence checks on LIC-2026-000168)
Note: the Super Admin browser session was no longer available after 05:40 (sandbox sign-in resolved to a licensee account), so the checks below ran as the QA Officer / QA Approver / QA applicant.
- PASS (read-only, QA Approver): cannot act on a step of another regulator's workflow nor on the QA officer step — `user_can_act_on_workflow_step` → can_act false, `WRONG_APPROVER` (no approval attempted on any business record).
- PASS (browser, QA Officer): Entity 360 for "QA-E3 Registration Applicant Ltd" (Active · Authorised · Verified, taxonomy, section list, enterprise supervisory state "0 of 6 domains assessed"); licence page LIC-2026-000168 (Active, valid 12/1/2026–12/1/2027, term #1 Original issue, renewal window 90 days, linked originating application). Minor: term history "Decided by" shows "—".
- PASS (browser, QA applicant): dashboard shows "License: LIC-2026-000168 · active", Approved 1; My Licenses lists the licence with View / Certificate. As designed, the applicant account stays a pre-licence identity: `/entity/returns` and post-licence services show the "available to licensed institutions" notice; `/entity/profile` says the account is not linked to an approved institution.
- **BLOCKED — licensee portal, returns, licensee-side renewal/variation:** approval provisioned the entity and licence but no Primary User / membership exists for the entity (`entity_user_memberships`, `entity_user_access` empty), and "No post-licence services are configured for this licence scope". Needs (through the normal screens, as Super Admin): a QA Primary User for the entity and a QA post-licence service + form + workflow. Not done — no Super Admin session.
- **DEF-E3-16 (OPEN, high): "Open variation" on the licence page fails for regulator staff** — toast shows the raw database message `new row for relation "license_lifecycle_matters" violates check constraint "license_lifecycle_matters_source_kind_check"`. Cause confirmed: `license_variation_operation` writes source kind `regulator_initiated`, which the table does not allow (allowed: condition_breach, prudential_matter, examination_finding, conduct_matter, enforcement_case, complaint, licensing_review, entity_request, time_based_expiry, manual_referral). Nothing was saved (0 variation rows). Fix needs a backend change — not applied, approval required.
- **PARTIAL PASS (browser, QA Officer): Start renewal** — renewal matter opened 05:43 UTC, stage "Renewal in progress", next action "Decide renewal", persisted after reload. Minor: no confirmation toast; Action History still "No actions recorded". Renewal decision NOT run (stopped on the notice finding below).
- **NEAR MISS E3-N7 (no email sent):** starting the renewal queued `license.renewal_requested` emails to 8 real supervisor mailboxes + the QA approver (18 rows). None was sent: every row failed on a template defect before sending — **DEF-E3-17 (OPEN):** template needs `license_type`, `initiated_by_name`, `new_valid_until`, `notes`, which the event does not supply. Rows are in RETRYING (next attempt 05:59 UTC); they will fail again on the same placeholders, and retries re-check QA origin. Whether QA suppression alone would have withheld them is NOT proven for this event (queue row had no QA flag; the licence-based lookup did withhold `license.certificate_issued` at 05:38). Email-failure alert: no `system_health` event raised as of 05:50 UTC; to be re-checked after the next monitor run. Lifecycle testing that raises notices is paused.
- Emails 05:24–05:50 UTC: 0 sent. Skipped as QA: application.decision_dispatched, license.certificate_issued ×2. Failed (not sent): license.renewal_requested ×18.

### Configuration review / rollback checklist (additions this round)
1. Approver/Decision-Maker: +`application_management.workflow_action` (canonical only) — rollback `sql-e3-def10-approver-workflow-action.rollback.sql`.
2. `licensing_gate_configs`: QA-B1 Regulator fit & proper = NOT_APPLICABLE — rollback `sql-e3-def12-qa-fp-gate.rollback.sql`; remove after certification.
3. QA records created by the journey (keep until certification ends): licence LIC-2026-000168, entity c25f633d…, renewal matter (open) on that licence.
4. Open defects this round: DEF-E3-11 (role editor strips permissions), DEF-E3-12 (no screen for licensing gate settings), DEF-E3-13 (AI governance activity 403), DEF-E3-14 (integration logs "undefined"), DEF-E3-15 (approver sees "Unknown user"), DEF-E3-16 (variation fails), DEF-E3-17 (renewal notice template). Resolved: DEF-E3-10.

## E3 — 2026-12-01 06:00–06:20 UTC (approved continuation: E3-N7 secured, renewal decided, variation opened)
Owner approvals: plan 11:28 IST (changes A, B, C); DEF-E3-16b 11:39 IST.
- **E3-N7 root cause (confirmed):** the renewal event WAS recognised as QA (queue row `qa_origin=true`; licence owned by QA-B1 regulator). The dispatcher ran the template placeholder check before the QA check, so 9 email + 9 in-app rows were written "failed / RETRYING" instead of "skipped". None held a recipient address; 0 sent.
- **Change A applied (data, 9 email rows only):** `skipped / qa_suppressed / SUPPRESSED`, retry time cleared; full original status, error, error_details, delivery state and retry fields kept under `error_details.e3_n7_original`. The 9 in-app rows are untouched (still template failures, DEF-E3-17). Files: `sql-e3-n7-renewal-notices.sql` / `.rollback.sql` (undo keeps rows held: `poisoned=true`).
- **Change C deployed:** `dispatch-notification-event` decides QA origin before template validation for email; `notification-retry` (manual) and `notification-email-retry-worker` (automatic) refuse external email for a QA-originated stored row (lookup error = withhold). Undo: redeploy previous file versions.
- **Tests (mocked, no email): 9/9 PASS** — `_shared/qa-suppression_test.ts` (QA wins over template failure; genuine email unchanged: template failure / proceed; in-app unchanged; QA-regulator licence = QA, genuine licence = not QA; retry: QA withheld, genuine retried, in-app untouched, lookup error withholds) + existing health-monitor classification tests (QA failures never count; genuine still alert).
- **Read-only verification 06:10–06:20 UTC:** 9 email rows withheld with originals kept; retry candidates 0; emails sent since 05:24 UTC = 0; system-health events in last 2 h = 0; health monitor log "genuine 0, qa_excluded 18".
- **DEF-E3-17 (OPEN, not fixed by instruction):** `license.renewal_requested` templates need fields the event does not supply.
- **PASS (browser, QA Approver ≠ opening officer): renewal decision** — "Approve renewal" on LIC-2026-000168; matter closed/DECIDED, renewal `approved`, licence valid until 2028-11-30, term #2 "Renewal … QA-E1 Approver … Current", term #1 Superseded, Action History shows start + approve; audit `license.lifecycle.approve_renewal`. Notice `license.renewal_approved` stamped QA; 0 email rows, 0 sent (in-app: no recipient resolved). Observations: no confirmation toast (low); no `license_decisions` row for a renewal (to confirm intended); approver's page shows "Related regulatory records could not be loaded".
- **DEF-E3-16 fix applied (migration `e3_def16_variation_source_kind`)** — first error gone. **DEF-E3-16b found and fixed with approval (migration `e3_def16b_variation_stage`)**: function writes stage `ASSESSMENT`, not in the allowed list. Files `sql-e3-def16-*.sql`, `sql-e3-def16b-*.sql` (+ rollbacks). No existing rows changed; no function or access rule changed.
- **PASS (browser, QA Officer): open variation** — VAR-2026-00001 "under assessment", item row shown, persisted after reload; 0 notices, 0 emails.
- **PASS (browser, negative): maker-checker** — opening officer's decision refused (403 `MAKER_CHECKER`; toast shows the raw code — low, wording). QA Analyst cannot open the licence page at all.
- **DEF-E3-19 (OPEN, medium): QA Approver cannot see or decide the variation.** `license_variation_case` and the variation tables show rows only to legacy staff roles (`is_internal_staff_user`); the Approver holds the canonical Approver/Decision-Maker role and `license_management.approve` but no legacy role, so the panel reads "No variation has been requested". **Variation decision: BLOCKED** pending owner choice (asked 11:50 IST).
- **Primary User provisioning — finding:** approval does not create a Primary User/membership. The access-request route (`entity_access_request_submit`) needs an existing approved member, so it cannot create the FIRST Primary User; the first one must come from a self-service membership request (`entity_membership_request`) verified and approved at `/admin/entity-memberships`. Not yet exercised.
- **Fit & Proper configuration — finding unchanged:** no screen writes the licensing gate setting (DEF-E3-13).

### Rollback checklist (additions)
4. E3-N7 data change (9 rows) — `sql-e3-n7-renewal-notices.rollback.sql`.
5. Notice functions (3) — redeploy prior versions.
6. `license_lifecycle_matters` source-kind and stage lists — `sql-e3-def16-…rollback.sql`, `sql-e3-def16b-…rollback.sql` (only while no row uses the new values; QA variation matter 78ee1427… currently does).
7. QA records added: renewal term #2 on LIC-2026-000168, VAR-2026-00001.

## E3 — 2026-12-01 06:20–06:35 UTC (DEF-E3-19 applied with scope check; variation decided; complaint and examination starts)
Owner approval: conditional, 11:52 IST.
- **Scope analysis before applying:** the canonical licence scope rule is `can_read_license` (the rule on the licences table: scoped "view licences" permission by holder/sector, plus holder-side paths). Because `can_read_license` also admits the applicant/holder and `license_management.view` is also held by external roles (Licensee Primary/Secondary User, Entity Primary Point of Contact), the new branch requires ALL of: canonical internal audience (`sec_is_internal_user`), no external role (`has_external_role`), `license_management.view`, and `can_read_license` for that licence. Legacy branch kept verbatim.
- **Applied:** migration `e3_def19_variation_visibility` — `sql-e3-def19-variation-visibility.sql`, rollback (verbatim prior definition) `.rollback.sql`. No role, permission, RLS policy, grant or record changed.
- **Retest (browser + read-only direct calls):**
  - PASS — QA Approver sees VAR-2026-00001 and recorded the decision ("Variation decision recorded."); after reload: approved, decided 06:25, effective 01 Dec 2026, approved value shown. Decision record: maker = officer, checker = approver, appeal deadline 31 Dec 2026; matter CLOSED; audit `license_variation_open` (officer) and `license_variation_decide` (approver). Licence unchanged otherwise (active, valid until 2028-11-30, one licence for the holder — no duplicate).
  - PASS — opening officer refused again (403 MAKER_CHECKER).
  - PASS — applicant: 0 rows (function and table) although the applicant can read their own licence row; signed-out: 401.
  - PASS — legacy access preserved: officer still sees the variation.
  - **FAIL (pre-existing, not introduced) — DEF-E3-31 (High, RBAC):** QA Analyst (legacy role `analyst`, no licence view permission, cannot read the licence row) retrieves the variation by direct call (function: 1 row; `license_variations` table: 1 row). Cause: the legacy `is_internal_staff_user` rule in the function and in the two table policies has no licence scope. Not changed (RLS/legacy access out of approval).
  - **NOT DEMONSTRATED — out-of-scope direct call:** officer and approver can both read another regulator's licence row (their licence view scope is "all") and only one variation exists, so no live out-of-scope case exists; the scope check is structural only.
  - Emails: 0 QA-originated. 7 `prudential.remediation_due` emails at 06:25 UTC are the daily scheduled job (`25 6 * * *`, 7 per day for the last 10 days) on existing institutions' actions — genuine, unaffected.
- **RBAC defects recorded separately (same legacy-role check, no change made):** DEF-E3-32 `license_appealable_decisions`, DEF-E3-33 `license_decision_appeal_view`, DEF-E3-34 `license_fee_configuration_overview`, DEF-E3-35 `license_fee_ledger`, DEF-E3-36 `license_fee_simulate`, DEF-E3-37 `license_related_cases` (Approver sees "Related regulatory records could not be loaded"), DEF-E3-38 `license_verification_case_view`.
- **Complaints (browser, QA Officer): PASS — internal complaint recorded.** CMP-2026-000134 via New internal complaint (type, category, product, channel); toast "Complaint recorded"; detail page opens; audit `complaint.created`, `complaint.workflow.instance_opened`. Notices `conduct_complaint_created` and `complaint.acknowledged` stamped QA; 9 email rows all skipped `qa_suppressed`; 8 in-app delivered. Entity picker did not offer a selectable option within the wait (not linked; to recheck).
- **DEF-E3-29 (High): complaint "Current step" cannot load** — "We couldn't load the current phase" for Analyst and Super Admin. `complaint_workflow_state` fails: `column "responded_at" does not exist` (it reads `complaint_jurisdiction_info_requests.responded_at`; no complaint table has that column). No actions are offered on the jurisdiction step, so the complaint cannot be moved forward from this tab. Backend fix needed — not applied.
- **DEF-E3-30 (High): "New examination" cannot create an examination** — 403 `provenance_required: LEGACY_UNKNOWN is reserved for historical examinations; new examinations must record GOVERNED provenance`. The dialog sends no provenance. Raw message shown in the toast. Not changed.

### Rollback checklist (additions)
8. `license_variation_case` — `sql-e3-def19-variation-visibility.rollback.sql`.
9. QA records added: VAR-2026-00001 decision (67d8dfea…), complaint CMP-2026-000134.

### 06:30–06:50 UTC — appeals, prudential, complaints triage, reports, notices (browser, QA identities)
- **Appeals (F06-08): PARTIAL.** Officer lodged LAP-2026-00001 against variation decision LD-2026-000026 and acknowledged it (status `under_review`, toast "Appeal acknowledged", persisted after reload; audit `license_decision_appeal_lodge`, `_acknowledge`). Negative PASS: the lodging officer's determination refused 403 `MAKER_CHECKER` ("The officer who lodged the appeal cannot determine it"); status unchanged after reload. **Determination BLOCKED:** the QA Approver's licence page shows no appeal ("No appealable decision…") and "Related regulatory records could not be loaded" (`license_related_cases` 403) — DEF-E3-32/33/37, not changed. No other independent QA identity can determine.
- **Prudential assessment (F10-02): PARTIAL.** Officer created assessment f2714249… for the QA institution (Q3 2026), saved rating "2 - Satisfactory" with rationale/conclusion/response (persisted after reload), submitted (blocked until rationale recorded — gate works), supervisory review recorded. Negative PASS: author's approval refused 403 "the assessment author cannot approve their own assessment"; saving a submitted assessment refused "not editable in status submitted". **Approval NOT TESTED:** QA Approver has no prudential access; no second prudential QA identity. Observations: (a) DEF-E3-42 (Low/Medium, to confirm intent) the author could record the *supervisory review* of their own assessment — independence is enforced only at approval; (b) the review screen fires a draft-save that returns 500 "not editable" in the background (DEF-E3-43, Low); (c) "No assessment components are configured for this sector" / no rating methodology for the QA sector — component ratings not exercised; (d) creating the assessment shows no confirmation message.
- **Supervisory action (F10-07): PARTIAL.** PA-2026-000044 (information request, due 22 Dec 2026) issued for the QA institution and closed via Complete with a mandatory reason (Confirm disabled until reason entered); status `completed`, lifecycle log shown; audit `prudential_action_issued`. `completed_at` is empty although `closed_at` is set (DEF-E3-44, Low). No entity response/review leg tested (no portal user).
- **Complaint classification: FAIL for scoped staff on an unlinked complaint.** QA Analyst "Save classification" on CMP-2026-000134 → 403 `not_authorized: outside regulatory scope for this complaint`; nothing changed after reload (correct refusal, raw message). Cause: the staff-recorded complaint has no institution and no regulator, so no scoped officer can classify it — DEF-E3-41 (Medium): internal complaint can be saved without institution/regulator and then cannot be worked by scoped staff.
- **DEF-E3-40 (High): "Auto-triage" always fails** — 400 `complaints_triage_source_check`. `retry_complaint_triage` writes `triage_source='manual_retry'`; the constraint allows only `manual`, `auto`, `override`. Raw database message shown. Same class as DEF-E3-16. Exact fix + undo in `def-e3-40-triage-source-approval.md` — awaiting owner decision, not applied.
- **Reports: Officer "Generate" (License Issuance Report) refused** — `new row violates row-level security policy for table "reports"` (Officer lacks report create permission). Server refusal correct; History stays empty. DEF-E3-39 (Medium): the Generate button is offered to a user who cannot generate, and no message was seen within 90 s (button stayed "Generating…" then reset).
- **Notification Centre: PASS.** Officer saw 2 unread in-app notices; "Mark all read" → 2 updated; unread count gone after reload.
- **Entity 360 (Officer):** page loads and shows LIC-2026-000168; variation, appeal, action and complaint references were not found on the default view (other views not opened) — integration NOT VERIFIED.
- **Emails:** QA activity created `prudential_assessment_submitted` (9 email rows) and `prudential_assessment_reviewed` (5) — all `skipped / qa_suppressed`; in-app delivered. 0 QA-originated external emails. The `prudential_action_overdue` emails at 06:40 UTC (8 notices, 8 supervisor mailboxes) are the daily scheduled job (`40 6 * * *`, 8 per day for the last 20 days) about 8 existing actions on 2 non-QA institutions — genuine, not caused by testing.

### Rollback checklist (additions)
10. QA records added: appeal LAP-2026-00001 (under review), prudential assessment f2714249… (reviewed, awaiting approval), action PA-2026-000044 (completed).

### 06:55 UTC — access coverage of the QA identities (browser, read-only)
- Route gates PASS (negative): QA Officer, Approver and Analyst each get "Access Denied" on Document Registry, Correspondence, Enforcement, Fit & Proper initiation and Conduct findings; Officer also on Returns obligations/queue. No data shown.
- Approver: `/returns/obligations` and `/returns/queue` rendered no content within the wait (NOT VERIFIED); `/appeals` shows the "My Appeals" (own appeals) view, not a staff register.
- **BLOCKER — test identity coverage:** no QA identity holds permissions for Modules 07 (Fit & Proper), 09 (returns review), 13 (examinations create — also DEF-E3-30), 14/15 enforcement and conduct, 16 correspondence, 17 documents, 18 report generation. The Super Admin browser session is not available to the agent. These modules cannot be functionally exercised without either a Super Admin session or owner-approved QA role assignments. No role was changed.

### 06:50 UTC — DEF-E3-40 fixed and retested (owner approved)
- Migration `e3_def40_triage_source` adds `manual_retry` to the allowed triage sources (SQL/undo: `sql-e3-def40-triage-source.sql` / `.rollback.sql`). Existing values before: 21 unset, 5 `manual` — none affected.
- Retest (browser, QA Analyst, CMP-2026-000134): Auto-triage → toast "Triage requested", no error; after reload severity "medium — Configured default, no triage rule matched" (no rule matches the QA complaint, so a rule-driven severity change is NOT demonstrated). Negative: applicant gets Access Denied on the complaint page.
- Rollback checklist 11: `complaints_triage_source_check` (undo valid only while no complaint carries `manual_retry`).

### 06:52–07:10 UTC — temporary QA role assignments (owner approved) and newly reachable modules
- **Role assignments (SQL/undo: `sql-e3-qa-role-assignments.sql` / `.rollback.sql`; no role definition changed, legacy roles untouched, 0 notices created):**
  - Before: officer = Licensing Officer; approver = Approver/Decision-Maker; analyst = Licensing Analyst; qa-e1-supervisor = Executive Supervisor (untouched, no sign-in available to the agent).
  - Added: officer + Fit & Proper Officer, Enforcement Officer · approver + Prudential Supervisor, Fit & Proper Supervisor, Returns Supervisor · analyst + Conduct Analyst, Regulatory Analyst, Returns Officer, Correspondence Officer.
  - Maker/checker kept on separate identities (officer/analyst make; approver checks).
- **Access now works (browser):** analyst — Correspondence work queue, Returns Filing Queue (97 filings in view), Conduct Findings, Reports; officer — Fit & Proper initiation, Enforcement work queue (empty in scope); approver — Reporting Obligations.
- **DEF-E3-45 (High, RBAC): Document Register unusable by every standard role** — no non-admin role holds any `document_management` permission (22 permissions, 0 standard roles). Officer, approver and analyst all get Access Denied. Not granted (would need a role-definition change). Documents module NOT TESTED.
- **DEF-E3-39 root cause confirmed (High): only Super Admin can generate or see reports.** Analyst holds report create + view, yet Generate fails `new row violates row-level security policy for table "reports"` and History is empty. The read rule on saved reports checks a permission key that does not exist (`report_management.view` instead of `view`), so the saved run cannot be read back. No message is shown to the user. Fix proposed in `def-e3-39-report-read-policy-approval.md` — awaiting owner decision. Also: Reports Overview fires a failing licence-count read (500 `report_view_licenses`) for the analyst — DEF-E3-47 (Medium).
- **Correspondence (F16): PARTIAL PASS.** Analyst captured inbound correspondence for the QA institution → COR-2026-000017, auto-routed to Registry ("General enquiries to Registry" rule), SLA 10 days; classification changed to High and saved; internal note added and shown as internal after reload; audit trail shows THREAD_CREATED, routing, Classified, MESSAGE_SENT (internal note). Owner assignment not completed (officer list not exercised). **DEF-E3-46 (High): captured *incoming* correspondence is recorded as an outbound staff message** ("Staff · Outbound · Visible to entity", delivery evidence "Sent to provider") — no email was actually dispatched (no dispatch record), but the record and delivery evidence are wrong. Entity reply leg not tested (no portal user).
- **Prudential assessment approval: still NOT TESTED.** Approver (now Prudential Supervisor) sees "This assessment is not available to you": the standard role has no all-entities view and the approver has no supervisory assignment to the QA institution. Entity scope working as designed; needs a supervisory portfolio assignment, not made.
- **Returns (F09): BLOCKED by configuration.** Approver "Re-derive obligations" for the QA institution → 0 created (no return rules for the QA sector); no confirmation message shown (Low, DEF-E3-48). No portal user to file. Existing filings belong to real institutions and were not touched. Queue and obligations screens load for authorised roles only.
- **Fit & Proper (F07): initiation dialog opens for the officer; no individual exists for the QA institution** ("No individuals found"). Individual Register offers "Add Individual" — next.
- **Enforcement:** queue loads empty for the officer; cases arise only by referral (finding/process) — not yet exercised.
- **Emails:** 0 sent since 06:50 UTC. Only notice: `correspondence.response_sent` in-app, skipped (no recipient).

### Rollback checklist (additions)
12. Nine temporary QA role assignments — `sql-e3-qa-role-assignments.rollback.sql`.
13. QA records added: correspondence COR-2026-000017 (+1 internal note).
- **Fit & Proper (F05-01), 07:05 UTC: PARTIAL.** Officer registered individual "Marlon Etienne" (QA address; duplicate check ran, none) and initiated a triggered assessment (365d5d9d…, Draft; visible after fresh sign-in). The next step is "Request Declaration", which emails the individual and needs the individual's portal declaration — skipped, so declarations, due diligence, committee/decision are NOT TESTED. DEF-E3-49 (Low): the declaration dialog says national ID is missing although one was entered.
- Rollback checklist 14: QA records — F&P individual 286c8866…, assessment 365d5d9d… (draft).

### 07:10 UTC — DEF-E3-39 fixed and retested (owner chose "own reports only")
- Migration `e3_def39_report_read_own` (SQL/undo: `sql-e3-def39-report-read-own.sql` / `.rollback.sql`): staff with report view read only reports they created; Super Admin reads all. No report rows changed.
- Retest (browser): Analyst (report create + view) generated Complaint Volume Report — 26 rows shown with branding header, CSV downloaded, run listed in History as "ready". Officer (no create) still refused server-side and sees an empty History — the analyst's run is not visible to the officer. Applicant and signed-out read of saved reports: 0 rows / 401.
- Still open: no message is shown when generation is refused (Generate offered to users without create) — DEF-E3-39b (Medium).
- **Unauthorised-access sweep (direct calls, negative only):** signed-out caller refused (401) on 15 staff actions across Fit & Proper, returns, prudential, examinations, complaints, enforcement, correspondence, appeals and package settings; applicant refused (403) on 12, "not found"/empty on 2 reads, and reached input validation (400, nothing created) on `enforcement_referral_create` — DEF-E3-50 (Medium, to confirm): the referral function validates input before refusing an unauthorised caller. Applicant direct table reads returned 0 rows on 13 staff tables.
- Rollback checklist 15: saved-reports read rule — `sql-e3-def39-report-read-own.rollback.sql`. 16: QA record — report run 051f519e… (analyst).

### 07:23–07:30 UTC — approved package A1–A5 / B2 / B5 applied and retested (owner approval 12:52 IST)
- **Applied:** migration `e3_a1_a5_approved_fixes` (SQL/undo `sql-e3-a1-a5-approved-fixes.sql` / `.rollback.sql`); QA-only setup B2 + B5 (`sql-e3-b2-b5-qa-setup.sql` / `.rollback.sql`): 1 supervision assignment (QA Approver → QA institution, prudential), 2 temporary roles `qa_document_maker` (8 perms → Officer) / `qa_document_checker` (7 perms → Approver), 15 role-permission entries verified, 12 distinct keys. No standard role or existing record changed. Setup is configuration, not certification evidence.
- **A1 DEF-E3-29 — RESOLVED (browser, Analyst):** `complaint_workflow_state` now returns 200 for CMP-2026-000134 (phase Jurisdiction Assessment, on track, no blockers).
- **A2 DEF-E3-30 — RESOLVED (browser, Officer):** New examination for the QA institution created and opened at `/supervision/examinations/0d81f347…` (origin GOVERNED). No success message shown before redirect (Low).
- **A3 DEF-E3-32/33 — RESOLVED (browser, Approver):** appeal LAP-2026-00001 visible to the Approver; determination "Dismissed" with rationale recorded, toast "Appeal determined", status `determined` and outcome persisted after reload. Lodging officer's own determination was refused earlier (MAKER_CHECKER). Direct calls: signed-out 401; applicant 0 rows; staff 0 rows on a licence outside the QA scope (that licence has no currently appealable decision/appeal, so the out-of-scope negative is structural only). `license_related_cases` still 403 for the Approver (DEF-E3-37, not in scope).
- **A4 DEF-E3-31 — STILL OPEN (security):** after the fix the QA Analyst (no licence permission; older-style `analyst` role only) still reads the QA variation and appeal by direct call, because the older-style role is treated as an entitlement and the licence is inside the Analyst's scope. Legacy entitlement is ambiguous → recorded open per owner instruction. 21 of 29 older-style staff accounts hold no current licence-view permission; removing the legacy entitlement needs an owner decision.
- **A5 DEF-E3-46 — RESOLVED for new captures (browser, Analyst):** COR-2026-000018 captured; message shown as "Marlon Etienne · External sender · Inbound", persisted. COR-2026-000017 left unchanged (pre-fix). Residual (Low, DEF-E3-46b): the "Delivery evidence" side panel still words the inbound item as "Sent … delivery unconfirmed".
- **Prudential assessment independent approval (F10-02) — PASS:** QA Approver (supervision assignment B2) approved assessment f2714249… with rationale; status Approved, stage Action monitoring, persisted after reload. Author's self-approval refused earlier. Component ratings not exercised — no official component list exists for any sector (dependency; none invented).
- **Documents (B5):** QA Officer now opens the Document Register. Observation (DEF-E3-52, Medium, to confirm): the register lists documents of other applications/institutions to a holder of plain `view` with no entity scope.
- **B1/B3/B4 NOT APPLIED — blocked:** the only QA portal sign-in available (qa-e3-reg1) is a pre-licence registrant with no staff/licensee profile; "Assign Primary User" requires a profile, and licence approval did not provision one (DEF-E3-51, High: licence issue did not create a licensee portal account for the registrant). The other QA applicant account has a profile but no usable sign-in. Returns configuration without a portal user would prove nothing, so no return definition or service link was created. Portal access, user management and returns filing remain BLOCKED (dependency: admin provisioning of the QA portal account).
- Rollback checklist 17: `sql-e3-a1-a5-approved-fixes.rollback.sql`. 18: `sql-e3-b2-b5-qa-setup.rollback.sql`. 19: QA records — examination 0d81f347…, correspondence COR-2026-000018, appeal determination on LAP-2026-00001, assessment f2714249 approved.

### 07:30–08:30 UTC — examination, findings, corrective action, enforcement, Fit & Proper, documents (browser)
**Counts after this round (workbook):** tests 69 PASS · 16 Partial · 4 Blocked · 0 FAIL · 24 frozen · 256 Not tested (369). Features: 8 fully passed, 36 in progress, 8 frozen, 71 untouched (123). Journeys: 6 Partial, 2 Blocked, 1 frozen, 17 Not tested (26).

- **INCIDENT E3-N8 (real email):** at 07:35 UTC the QA Fit & Proper questionnaire was submitted from its signed-out link; `fp.pq_submitted` was not stamped as QA-originated (no signed-in user; the notice carried only a QA address and a QA individual) and **20 staff received "Questionnaire submitted: Marlon Etienne"** (19 `mishainfotech.com`, 1 `yopmail.com`). Fix applied 08:21 UTC: migration `e3_n8_qa_origin_payload_email` — a notice whose payload carries a QA address, or concerns a Fit & Proper individual with a QA address, is stamped QA-originated. SQL/undo: `sql-e3-n8-qa-origin-payload-email.sql` / `.rollback.sql`. Verified in a rolled-back transaction: QA payload → held, ordinary payload → not held. Every other QA notice in the session was skipped `qa_suppressed` (enforcement: 8 email rows skipped, 8 in-app delivered). Other emails sent today (06:25–06:45 UTC, 54) are the scheduled overdue notices about existing institutions.
- **Examination EXM-2026-00029 (M13) — taken to Closed.** DEF-E3-54 fixed (owner approved): migration `e3_def54_examination_lead_on_team`, SQL/undo `sql-e3-def54-exam-lead-on-team.sql` / `.rollback.sql`; lead examiner is on the team at creation. Scoping saved and approved by its own author (DEF-E3-55, intent to confirm). Information request RFI-001 saved, not sent. Workpaper WP-001 (population 140, sample 25, 4 exceptions) submitted; preparer's own reviewer sign-off refused; independent Reviewer signed off. Exit meeting saved. Report prepared → reviewed → approval by preparer refused → approved by Approver → issued; management response saved; final report step blocked until workpaper review, then remediation → Closed. Open: closed with hidden draft finding SF-PRU-2026-00396 (DEF-E3-60) and no final report record (DEF-E3-62); an officer outside scope can be named lead and then cannot manage the team (DEF-E3-64). Entity users can read an examination and its report once issued (by design; applicant read confirmed).
- **Finding SF-PRU-2026-00397 (M14) — Draft → Review → Issued → response → corrective action → validation → Closed.** DEF-E3-61 fixed in the screen (finding creation always failed on a disallowed confidentiality value). Future-dated receipt refused. Corrective action RA-2026-00341 progressed through six states and validated Effective; closure offered only after issue, response and validation; Approver closed. Open: author issued own finding (DEF-E3-58); the officer who progressed the action validated it (DEF-E3-59, to confirm).
- **Enforcement ENF-2026-00017 (M15) — referral → assessment → notice → representation → decision → sanction → monitoring → Closed.** Officer cannot decide (no decide authority); Approver decided "Breach Established". Monetary penalty refused (QA regulator has no monetary configuration). Undertaking imposed; closure refused while the obligation was outstanding. DEF-E3-63 fixed in the screen: "Mark complied" / "Waive" added to the obligations table calling the existing server rule (waive refused for the officer). Read-only negatives: signed-out 401; applicant and analyst get no case and an empty queue.
- **Fit & Proper (M05):** declaration link (QA-only; token never displayed) — wrong identity refused and counted, correct identity accepted, 20 sections submitted, link then single-use; screening ran 7 checks, 4 low hits closed as false positive with reasons. **Blocked at committee/determination (DEF-E3-56).** Enforcement referral from the F&P matter refused (not linked to an institution).
- **Documents (M17):** DOC-2026-000221 uploaded by the QA document maker; stays Pending scan — 23 of 23 uploads in 30 days are pending (DEF-E3-53). Verification, acceptance and download are blocked while pending. Maker/checker journey not reachable.
- **Complaint CMP-2026-000134:** Current step works (A1); "Start assessment" refused — complaint has no regulator (DEF-E3-41). Unchanged.
- **Temporary QA setup added this round (existing standard roles only, no role definition changed):** Officer + `inspector`; Approver + `enforcement_supervisor` (`sql-e3-qa-role-assignments.sql` / `.rollback.sql`); Officer assigned to the QA institution for on-site examination, row `e3b20000-…-0002` (`sql-e3-b2-b5-qa-setup.sql` / `.rollback.sql`).
- **Code changed:** `useExaminations.ts` (DEF-E3-61), `EnforcementWorkspace.tsx` + `useEnforcementProcess.ts` (DEF-E3-63), `IntakeForm.tsx` + `useCorrespondence.ts` (A5).
- Rollback checklist 20: `sql-e3-def54-exam-lead-on-team.rollback.sql` (restores `examination_create` as left by A2 and removes team row `e3d54000-…-0001`). 21: `sql-e3-n8-qa-origin-payload-email.rollback.sql` (keep until certification ends). 22: role and assignment additions above. 23: QA records — EXM-2026-00029 (+RFI-001, WP-001, exit meeting 9487f017, report 9c7f5dd9, team rows), findings SF-PRU-2026-00396 (draft, confidential) and -00397 (closed), RA-2026-00341 (+validation 609a7ced), ENF-2026-00017 (+obligation 3674da86), DOC-2026-000221, F&P invitation 42faa067 and screening 0161ace7. References SF-PRU-2026-00394/00395 were consumed by failed attempts (no records).

### 08:30–08:38 UTC — institution overview, My Work, conduct signal (browser)
- **Institution overview (F03-06): PASS.** Approver sees licence LIC-2026-000168, EXM-2026-00029, ENF-2026-00017 and the supervisory timeline for the QA institution. The Examinations list still counts "1 open finding" for the closed examination (hidden draft, DEF-E3-60).
- **My Work (F19-01): PARTIAL.** Officer has one item (the unsent information request, still open after the examination closed — DEF-E3-69). Scope counts look wider than the officer's remit (DEF-E3-68, to confirm).
- **Conduct signal (F15-04): BLOCKED.** "Raise signal" refused as out of regulatory scope; the form offers no institution or regulator (DEF-E3-67). Nothing created.
- Supervisory plans screen lists other institutions' plans, including the two frozen AML test drafts — not opened or changed.
- **Counts:** tests 71 PASS · 17 Partial · 5 Blocked · 0 FAIL · 24 frozen · 252 Not tested (369). Features: 8 fully passed, 39 in progress, 8 frozen, 68 untouched (123). Journeys: 6 Partial, 2 Blocked, 1 frozen, 17 Not tested (26).

### 08:40–08:57 UTC — licence suspension and reinstatement, further reports (browser)
- **Suspension / reinstatement (F06-06): PARTIAL.** On LIC-2026-000168 the Officer opened a suspension review (source: enforcement case), issued the notice (hand delivery), recorded a representation, closed the period, concluded the evidence review and suspended the licence (08:49 UTC); then opened reinstatement, completed verification and reinstated (08:53 UTC). Record confirmed Active. **The licence is back in its starting state.** Open: every step by one officer (DEF-E3-70, High, intent to confirm); stale "currently suspended" banner and immediate effect despite a later effective date (DEF-E3-71); no confirmation messages and a silent refusal on the thread box (DEF-E3-72). No notice was queued for the institution; 0 emails. The Approver is not offered licence lifecycle actions.
- **Reports (F18-06): PARTIAL.** Application Status (58 rows) and Pending Complaints (15 rows) generated and exported by the Analyst; provenance header and export intent recorded; counts reconcile to the records. Complainant names are in the complaints export (DEF-E3-73, to confirm).
- Rollback checklist 24: QA records — licence suspension and reinstatement matters on LIC-2026-000168 (history only; status restored), report runs bb102be6… and 797fb04d….
- **Counts:** tests 73 PASS · 19 Partial · 5 Blocked · 0 FAIL · 24 frozen · 248 Not tested (369). Features: 8 fully passed, 41 in progress, 8 frozen, 66 untouched (123). Journeys: 6 Partial, 2 Blocked, 1 frozen, 17 Not tested (26).

### 09:02 UTC — unauthorised-caller checks on today's actions (direct negative calls only)
- Seven actions (create examination, change examination stage, workpaper sign-off, finding status, corrective-action status, enforcement action, licence lifecycle step) × three callers (signed-out, applicant, analyst): **all refused**; examination, finding, enforcement case and licence re-read unchanged. Signed-out always 401. For the licence step and the corrective-action step a signed-in outsider is refused by a state check before the authority check (DEF-E3-74).
- **Final counts for this delivery:** tests 76 PASS · 20 Partial · 5 Blocked · 0 FAIL · 24 frozen · 244 Not tested (369). Features: 8 fully passed, 41 in progress, 8 frozen, 66 untouched (123). Journeys: 6 Partial, 2 Blocked, 1 frozen, 17 Not tested (26); none fully passed.

### 09:17–09:37 UTC — source-review findings, portal, fees, planning, correspondence (browser; no backend change)
- **Source-review findings registered as DEF-E3-75 to DEF-E3-79** (existing DEF-E3-01 to 74 unchanged): 75 QA-origin trigger treats unknown/failed origin as genuine (source-confirmed, `trg_notification_queue_qa_origin`, migration 0032 l.28-31); 76 `examination_create` trusts institution, regulator, stage and lead examiner from the payload (source-confirmed; runtime: QA Officer assigned only to the QA institution reads 30 other-institution examinations; out-of-scope creation not attempted because success would create a record on a real institution); 77 legacy staff-role branch on variation/appeal visibility without licence-view permission (root cause of DEF-E3-31); 78 `run-scheduled-reports` uses the service-role client with no owner permission/scope re-check (runtime not verified, scheduler not run); 79 correspondence signature change (single caller and grants verified; outgoing send and 11-argument overload not verified).
- **Portal provisioning (F07-03): BLOCKED.** Licence Holders → QA institution → Web Users → "Create Primary User" as QA Officer: `create-web-user` 403 Forbidden (requires `user_management.create`; no QA account holds it; none granted). Raw message shown. "Assign" lists no eligible user. No account or profile created (verified by read). DEF-E3-80. Returns filing (F09-03) blocked on the same dependency. Pre-licence account sees "Available to licensed institutions" on returns.
- **Fees and payments (M08): PARTIAL.** Applicant sees payment TXN-1796047347-3DD82F (EC$ 10.00, completed) with fee breakdown; invoice INV-2026-000027 downloads (receipt RCT-2026-000120). Officer, Approver and Analyst see 0 payments (DEF-E3-82); `/admin/fees` and `/admin/web-users` are closed to them. Signed-out read refused (401). Discounts, exemptions, reconciliation and refunds not tested. No payment made.
- **Supervisory planning (M12): BLOCKED.** "Generate Initial Supervisory Profile" → `bootstrap_supervisory_profile` 403 `legacy_path_retired`, no message; `supervisoryPlanCreate` has no caller (DEF-E3-81). Existing plan SP-CU-DEMO-2026-01 opened read-only; nothing changed. All three staff roles read 29 plans (DEF-E3-83). Frozen AML drafts not opened.
- **Correspondence (F16-01):** reply draft `d3dfe5d1…` saved on COR-2026-000018, persisted, audit "MESSAGE_DRAFT_SAVED · Staff · External Outbound". Not sent: `send-correspondence` has no test-origin hold (DEF-E3-84).
- **Reconciliation corrections:** T13-06-A PASS → Partial (closed with only a draft report on record); T13-04-A wording now says DRAFT report. Corrective-action validation was recorded with no linked evidence although the dialog states a minimum of one (covered under DEF-E3-59 follow-up; evidence linking blocked by DEF-E3-53).
- **Email check:** 0 notification events queued between 09:15 and 09:37 UTC.
- Rollback checklist 25: QA record — draft message d3dfe5d1 on COR-2026-000018. No roles, permissions, settings or backend objects changed this round.
- **Final counts:** tests 75 PASS · 26 Partial · 8 Blocked · 0 FAIL · 24 frozen · 236 Not tested (369). Features: 8 fully passed, 47 in progress, 8 frozen, 60 untouched (123). Journeys: 8 Partial, 5 Blocked, 1 frozen, 12 Not tested (26); none fully passed.

### 09:50–10:00 UTC — final handover (documents and offline regression only)
- Baseline accepted by owner; verdict NO-GO for production and certification. QA execution stopped. No cleanup, rollback, deactivation, database or backend change executed.
- Offline regression on `57c90859a`: 2,021 tests, 2,017 passed, 4 failed (all in `src/test/rbac/actionCoverage.test.ts`), 0 skipped. Count matches the historical four; today's enforcement obligation buttons are newly listed in that check (DEF-E3-85, open).
- Workbook defect statuses corrected: DEF-E3-03, 33, 39 resolved; DEF-E3-26 cross-referenced. Register now 93 entries. Test counts unchanged: 75 PASS · 26 Partial · 8 Blocked · 0 FAIL · 24 frozen · 236 Not tested.
- Pending test notices (held): 4 payment email rows + 4 in-app (30 Nov 14:03), 9 renewal in-app rows (1 Dec 05:44), 4 in-app outbox rows. Safeguards stay active.
- Handover: `/mnt/documents/OLRAS_E3_Final_Handover.md`.

## Controlled QA cleanup — 1 Dec 2026 10:13 UTC (owner approved 10:09 UTC)
- One transactional change with exact count checks (`.lovable/reviews/qa-cleanup/change.sql`; snapshot `before-*.jsonl`, counts `before-counts.txt` / `after-counts.txt`; controlled undo `undo.sql` restores only the 18 role rows and 2 supervisory assignments).
- Done: 6 QA accounts blocked (5 profiles inactive; qa-e3-reg1 has no profile row), 289 sessions removed, passwords replaced with unknown values; 18 role assignments and 2 supervisory assignments removed; sign-up code capture off; 4 payment emails + 13 in-app rows set skipped/SUPPRESSED `qa_cleanup_cancelled`; 4 outbox rows set dead. Outbox row 39d9be4a untouched.
- Verified: old sign-in details refused `user_banned` for officer, approver, analyst, reg1; non-QA role rows 58, other supervisory assignments 126, accounts 70, legacy role rows 71, role definitions 67, permission entries 1519, registry 7 — all unchanged; no notification row created after 10:10 UTC. Private credential file and local declaration-link file deleted from the sandbox.
- Kept: 5 legacy role rows, 2 QA document role definitions (15 permission entries), QA Fit & Proper gate row, QA configuration and all QA business records; safeguards and registry active.
- DEF-E3-85 recorded in the pending development backlog (handover section 7, item 10a). Open.
- Verdict unchanged: NO-GO. All holds unchanged.

## E4 Batch 1 — 2026-12-01 12:40–13:15 UTC (safe testing environment; in progress)
Baseline unchanged: E3 results stand (75 PASS / 26 Partial / 8 Blocked / 0 FAIL / 24 frozen / 236 Not tested). No functional case re-scored in this entry.

**Applied**
- A1 reset guard: `cert_nonproduction_guard.reset_enabled=false` (`e4-b1/a1-reset-guard.sql` / `.rollback.sql`). Counts after: applications 58, licences 121, complaints 26, examinations 31 (unchanged).
- B1 origin state: `notification_event_queue.qa_origin_state` (`genuine`/`qa`/`unknown`) + `qa_origin_reason`; classification failure is held as `unknown` (migration 0033; `e4-b1/b1-origin-state.*`). Closes the database half of DEF-E3-75.
- B2 origin stamp also recognises test registrants (`pre_license_users`) and their registrations (migration 0034; `e4-b1/b2-origin-registrant.sql` / `.rollback.sql`). Database half of incidents E3-N3 / E3-N4.
- Provider-boundary gate: `_shared/email-provider.ts` sends only when the resolved origin is `genuine`; deployed `send-notification`, `dispatch-notification-event`, `send-registration-otp`, `create-web-user`, `send-correspondence`, `test-resend-email`, `test-smtp-email` (`e4-b1/deployment-scope.md`).

**Evidence**
- Offline mocked-provider tests: 11/11 pass (`_shared/qa-suppression_test.ts`): genuine sends; qa and unknown produce 0 provider calls; lookup failure → unknown.
- Live stamp probes, all rolled back in the same statement (0 rows left, 0 notices): genuine → genuine; QA address → qa; caller-forged "genuine" on QA regulator → qa; forced classification error → unknown; role change on a registered QA account under a Super Admin actor → qa; role change for a test registrant → qa; registration step for a QA registration → qa; invite for a new `@qa.olras.invalid` account → qa; genuine registration control → genuine.
- Signed-out / public-key-only calls to the five sender functions: all HTTP 401.
- Since deployment (12:58 UTC): 0 queue events, 0 dispatch rows, 0 emails sent.
- Offline regression (vitest, 13:03 UTC): 2,021 tests, 2,017 pass, 4 fail — the same four `src/test/rbac/actionCoverage.test.ts` failures as the E3 handover run (16 unguarded action sites incl. DEF-E3-85). No new failure.
- Verification scripts classified: `e4-b1/verification-script-classification.md` (369 scripts; only offline and non-AML read-only classes may run).

**Findings (read-only)**
- Payments: the application payment step is database-only (`create_or_get_application_payment` / `complete_or_get_application_payment`, method `online`); no payment function makes an outbound call; the `payment_gateway` connection is sandbox, inactive, never successful. The 24 `simulated` rows (29 Aug–10 Sep) have no current writer. Not yet exercised in E4.
- Scanner: endpoint not configured; 25 scan jobs / 79 files pending. Route 1 (real scanning service) still needs an owner-supplied service — OPEN.
- 800 `processing` / 72 `failed` email rows reviewed read-only, untouched.
- **DEF-E4-01 (new, source-confirmed, OPEN, High):** `create-web-user` requires only `user_management.create` and applies whatever role ids the caller sends; it has no check that the caller may grant those roles (incl. Super Admin). `trg_sec_user_roles_no_self_grant` only stops self-grants. Not exercised at runtime. Not fixed (later batch).
- DEF-E3-84 remainder: `send-correspondence` still loads the source with service-role and accepts any recipient without scope/recipient authorization — OPEN.

**Not done yet**
- No live end-to-end run of a QA action through the deployed functions (needs a QA sign-in). QA accounts, grants, institutions B/C and cross-scope negative tests not started.
- QA administrator: owner creates one temporary account (Security Administrator, `@qa.olras.invalid`) in Employee Management as the existing Super Administrator; the agent does not use the owner's sign-in. To be blocked, sessions and roles revoked after functional certification.


## E4 Batch 1 completion — 2026-12-01 13:31–13:50 UTC (interim; Batch 1 NOT complete)
Owner Completion Approval (10 corrections) and email-testing instruction recorded in the approved plan and project memory. Baseline unchanged; no functional case re-scored.

**Done**
- Step 6 email rows (read-only): 800 processing, 205 failed, 617 skipped classified; all retry paths traced; **no uncontrolled automated retry path**; nothing changed (`e4-b1/email-row-classification.md`). New defect DEF-E4-04.
- Step 8 DEF-E4-01: confirmed at backend level by source review and live definitions; nothing written, no Super Administrator grant attempted (`e4-b1/def-e4-01-review.md`). Related DEF-E4-02 (password reset / status change has no target restriction) and DEF-E4-03 (Security Administrator lists only its own row).
- QA administrator: session valid; effective permissions read from the server = 17 (user_management create/edit/view, role_management x9, audit view/export, security view, settings view, ai view) — matches the Security Administrator role.
- Password reset for QA accounts: source confirms no email for QA identities (`toggle-user-status`). Forgot-password uses the sign-in service's own mailer outside the origin check — not run (DEF-E4-05).
- Scanner: still blocked; 79 files pending, 11 clean, 7 legacy unverified. Nothing bypassed.
- Defect register: DEF-E4-01…05 added to the workbook (New Defects), `OLRAS_E3_Defect_Register.md`, evidence EV-E4-01…04. Workbook backup taken before the edit.
- Owner instruction sheet for QA-B2: `e4-b1/owner-actions-qa-b2.md`.

**Not done / blocked**
- Step 1 sign-in for officer, supervisor, analyst, approver: **NOT verified**. Their temporary passwords were not retained at creation, the agent cannot open a session for a named account, and the QA administrator cannot see them to reset (DEF-E4-03). Owner decision requested.
- Steps 2–4 (institutions B and C, Applicant / Primary / Secondary users, access tests in both directions): not started — depend on employee sign-in; C also on the owner's QA-B2 configuration and one new approval (fit-and-proper gate row for QA-B2; no screen, DEF-E3-12).
- Step 5 payment: isolation review from E4-B1 stands (database-only, gateway inactive); the live EC$10 confirmation has not been run.
- Step 7 per-activity notification verification: not started (depends on the journeys). Simulated vs actual delivery columns will be kept separate; actual delivery = not performed.
- Registration code capture: still OFF (not switched on, because no registration could be completed in this session).

**Interim assessment: NO-GO for Batch 2 at this point** — Batch 1 exit criteria not met (sign-in, institutions, access tests, payment confirmation, notification verification outstanding). Safety items (reset guard, origin check, retry paths) are in place.

## E4 B1 — QA-B2 fit-and-proper gate row (approved, not yet applied) — 1 Dec 2026 14:06 UTC
- Owner approved one `licensing_gate_configs` row (`fit_and_proper` = `NOT_APPLICABLE`) for QA-B2 Regulator only, same approach as DEF-E3-12 for QA-B1. Statement `e4-b1/qa-b2-fp-gate.sql`, undo `e4-b1/qa-b2-fp-gate.rollback.sql`, both shared with the owner before execution.
- **Not applied:** read-only check at 14:0x UTC shows no regulator with code QAB2 and no QA-B2 sector. Table currently holds 2 rows (FSRA baseline 89610d36…, QA-B1 feb6dc6b…), both unchanged.
- Conditions before applying: QA-B2 regulator exists; only QA-B2-named sector/form/fee/workflow under it; 0 applications under it from non-QA accounts. After applying: 3 rows total, the two existing rows byte-identical, 0 applications of other regulators matched.
- **E4 cleanup checklist addition:** delete the QA-B2 gate row (`qa-b2-fp-gate.rollback.sql`). Fit & Proper is not functionally verified by this row.


## 369-case programme - 2 Dec 2026 04:45-05:20 UTC (plan approved with 12 owner corrections; group 0: reconciliation, CI, RBAC, security package)
**Baseline reconciled against the workbook, unchanged:** 75 PASS / 26 Partial / 8 Blocked / 0 FAIL / 24 Frozen / 236 Not tested = 369 unique IDs (the sheet's 370th row is its header; no case added). Features: 8 with 3/3 PASS (F05-02, F06-02, F07-01, F13-04, F15-02, F15-05, F18-02, F19-02), 47 in progress, 8 frozen, 60 untouched = 123; the Features sheet now shows this instead of "Unverified" for all. Journeys: 0/26 fully passed (8 Partial, 5 Blocked, 1 Frozen, 12 Not tested). No test case was re-scored in this entry.

**Open-case inventory (270):** `e4-b2/open-case-inventory.md` and workbook sheet "Open Case Inventory" (ID, module, capability, scenario, roles, status, execution group, entry dependency, gap). Open per module: 01:14, 02:13, 03:15, 04:12, 05:13, 06:17, 07:18, 08:15, 09:20, 10:20, 12:15, 13:11, 14:12, 15:14, 16:14, 17:13, 18:14, 19:20. Module 11: 24 Frozen, reported separately.

**CI correction:** `@typescript/native-preview` pinned at 7.0.0-dev.20260707.2 (exact) in devDependencies, `bun.lock` updated; no CI step changed. Local run of the CI steps: `bunx tsgo --noEmit` exit 0; `tsgo -b --noEmit` exit 0; RBAC parity and no-alias scripts exit 0; **vitest 2,021 / 2,021 pass (was 2,017 / 2,021)**; build exit 0; **lint exit 1** on existing code (6,645 `no-explicit-any`, 130 `exhaustive-deps`, 2 others) - pre-existing, previously hidden behind the typecheck failure, not weakened (DEF-E4-10, owner decision). GitHub's own run cannot be read from here.

**16 unguarded action sites - guarded; assertions in `actionCoverage.test.ts` not edited.**
| Site | Guard | Backend rule read today | Match |
|---|---|---|---|
| EnforcementWorkspace: Mark complied | PermissionGate `enforcement_management.workflow_action` | `enforcement_obligation_set_status` requires it + case read access | yes |
| EnforcementWorkspace: Waive | PermissionGate `enforcement_management.decide` (inside the above) | same routine requires `decide` for a waiver; 2 roles hold it | yes |
| SupervisoryPlanRecord: back link | marker `prudential_supervision.view` moved onto the button | route requires the module | yes |
| MyInstitution: Appoint / Report resignation (2) | marker `application_management.create` | navigation only; target route requires portal `can_submit` | yes |
| AccessRequestsPanel: Request user change, Change Primary User, Withdraw, Submit request (4) | marker `licensee_management.edit` (portal convention) | `entity_access_request_submit` requires approved membership (Primary for secondary-user changes); withdraw only own unreviewed request | enforced by membership, not by a staff permission |
| UserAccessRequests: letter, document (2) | marker `license_management.view` | route requires licensing module | yes |
| UserAccessRequests: Recommend approve / reject (2) | marker `license_management.workflow_action` | `entity_access_request_review`: staff status only | **no - DEF-E4-06** |
| UserAccessRequests: Approve / Reject (2) | marker `license_management.approve` | `entity_access_request_decide`: staff status only (maker/checker enforced) | **no - DEF-E4-06** |
| PaymentDetail: Issue receipt | marker `fee_management.edit` (same as the finance actions on that page) | `payment_receipt_issue`: view access only | **no - DEF-E4-07** |
Markers label the intended permission and do not change who sees the button; the two enforcement buttons are now really hidden without the permission. Not yet checked in the browser (needs a QA sign-in).

**New defects (source / live definitions, none exercised):** DEF-E4-06 High (portal access request review/decision: no permission, no scope); DEF-E4-07 Medium (receipt issue needs only view access); **DEF-E4-08 Critical (any signed-in user can change role / account type / institution / regulator / status on their own profile by a direct write; those fields are trusted by `is_internal_staff` and others)**; DEF-E4-09 Medium (portal-defaults routine runnable by any signed-in user); DEF-E4-10 Medium (CI lint). Workbook New Defects and `OLRAS_E3_Defect_Register.md` updated; evidence EV-E4-05, EV-E4-06.

**Consolidated security approval package (not applied):** `e4-b2/security-approval-package.md`, statements and undo in `e4-b2/sql/`, proposed function changes and diffs in `e4-b2/proposed/`. Items S1-S11, independently approvable. S1 (DEF-E4-08) is requested first under correction 7.

**Not done / waiting:** QA sign-ins (owner reset of the four existing accounts; no replacement accounts); QA-B2 (owner); all functional groups 1-7 - 0 of 270 cases executed in this entry. Emails actually delivered: 0. Simulated notification checks: none new.

**Assessment: NO-GO for functional groups that involve QA portal or applicant accounts until S1 is decided**; signed-in staff testing can start as soon as the four accounts are reset.

## 369-case programme - 2 Dec 2026 05:45-06:20 UTC (S1 applied and verified; first independent case; consolidated request v2)
**Authority:** owner approval of 2 Dec (revised security remediation plan): S1a + S1b only; S2-S11 prepared, not applied.

**S1 (DEF-E4-08) - applied and verified. Evidence EV-E4-07, `e4-b2/s1/s1-results.md`.**
- Before-snapshot of profile rules, triggers, function definitions and grants: `e4-b2/s1/before-snapshot-profiles.txt`.
- S1a: backend function `complete-password-change` deployed; Change Password screen now calls it. Target = validated caller only; password changed through the standard account route with the caller's session; inactive/blocked refused; flag cleared only after success; audit row without password content.
- S1b: trigger `trg_profiles_protect_privileged_columns` (migration 0035), exact approved text.
- Database tests, one rolled-back transaction, synthetic QA rows: 9 protected changes on own row each REFUSED (role, account type, institution, regulator, status, email, role link, password-change requirement, profile ID); insert REFUSED; own name/phone/photo/department/bio ALLOWED; other account not reachable by a non-admin; built-in admin (not Super Admin) changing another account's role / regulator / requirement REFUSED, name ALLOWED; Super Administrator regulator change ALLOWED; signed-out REFUSED; `sec_assign_user_roles` and `assign_primary_user` still update the profile. Post-check: QA rows unchanged.
- Function tests: invalid session 401; no session 401; inactive disposable user 403; short/missing password 400; extra target id 400; browser forced change end to end on the disposable user: 200, flag cleared, dashboard opens, no direct profile write.
- Not exercised: blocked (banned) account path.
- Notifications: the password change queued nothing. Creating the disposable test user queued one `user.role_changed` event (QA origin): emails SUPPRESSED, in-app notices delivered to administrators (DEF-E4-13). Actual emails: 0.
- Effect to know: in Employee Management a non-Super-Admin can no longer change an account's regulator until S2 v2 is applied.

**Routines that write profiles outside the trigger (not all verified - privilege-escalation paths are NOT declared closed):**
| Path | Caller check | State |
|---|---|---|
| `assign_primary_user` | built-in admin / super admin only; no regulator or institution scope | open - scope under S2-S4 |
| `sec_assign_user_roles` | user_management.edit or role_management.assign; no hierarchy | open - S2 v2 |
| `cert_v2_repair_web_user_links` | certification guard (off) | closed while guard is off |
| `handle_new_user` (sign-up trigger) | none; trusts sign-up details for role and account type | **open - DEF-E4-11 Critical, S12** |
| `create-web-user`, `manage-web-user`, `toggle-user-status` | permission gate only, no target/hierarchy | open - S3, S4 |
| `approve-pre-licensee`, `bootstrap-break-glass-admin`, `cert-v2-user-fixtures` | not re-read in this entry | unverified |
| direct write to `user_dynamic_roles` by built-in admin | policy allows | **open - DEF-E4-12, S2 v2** |

**Read-only profile/role consistency (65 profiles, nothing changed):** profile role not among the account's built-in levels 28; no built-in level at all 18; staff role or employee type on profile without a staff built-in level 18; primary/secondary type without institution link 6; no active canonical role 11; password-change requirement set 5; institution link to a missing institution 0; profile email differing from sign-in email 0. Listed for owner decision; no record corrected.

**Functional case executed:** T15-01-B (public complaint intake, negative) - **PASS**, EV-E4-08. Client blocks an empty step with a clear message and sends nothing; the intake service refuses empty, non-JSON, blank and oversized payloads (400, per-field messages) and wrong method (405); complaints 26 before and after. Not covered: captcha path, rate limiting.
**Not executed:** all other open cases. Staff cases need the four QA accounts reset (still showing "must change password", i.e. not yet signed in); T15-01-C and T07-02 need records or signed-in roles; applicant/portal and security-sensitive staff cases wait for S2-S7 and S12.

**Totals:** 76 PASS / 26 Partial / 8 Blocked / 0 FAIL / 24 Frozen / 235 Not tested = 369. Features 8/123 (F15-01 now 2 of 3). Journeys 0/26.

**Code:** hook-order error fixed in ApplicationReviewBuilder (one loader per form, keyed), unnecessary escape fixed in AuthContext; no new `any`. Remaining lint failure: historical `no-explicit-any` only (technical debt, CI unchanged).

**Consolidated execution request v2 (not applied):** `e4-b2/consolidated-execution-request.md`, statements in `e4-b2/sql/v2/`.

**Cleanup additions:** disposable test user `agent-test+6e6bbd86@example.com` (removed by the platform at turn end; its in-app notices to administrators remain). S1 trigger and function are permanent controls.

**Regression after the S1 batch (2 Dec 06:04 UTC):** vitest 2,021 / 2,021 pass (223 files); typecheck exit 0; build OK; lint still fails on historical explicit-any only.

## 369-case programme - 2 Dec 2026 06:20-06:45 UTC (work order approved 06:19; security packages, first execution group with the QA administrator and signed-out pages)
**Authority:** owner approval 06:19 UTC. No database change, no backend deployment, no email, no payment, no publishing in this entry. AML/CFT untouched; 24 cases stay Frozen.

**Security packages prepared (none applied):** review documents `e4-b2/review/S2|S5|S6|S7-review.md` (complete statement, undo, dependencies, impact, tests; S2 carries the read-only impact assessment and transition proposal). New exact statements with undo in `e4-b2/sql/v2/`: S10 (overdue notices in-app only), S11 (receipt issue), S12 (sign-up), S13 (`assign_primary_user` scope), S15 (security events read). Function changes in `e4-b2/proposed/`: S3 `create-web-user`, S4 `toggle-user-status` + `manage-web-user` (operation-specific), S9 `send-correspondence` (source access + recipient binding), S12 marker in `create-web-user` + `approve-pre-licensee`, S14 `dispatch-notification-event` (DEF-E4-13). Proposed files are not compiled or deployed. Index: `e4-b2/consolidated-execution-request.md` (v3).

**Read-only findings (live, nothing changed):**
- DEF-E4-11: public sign-up is enabled and accounts are confirmed automatically, so the sign-up path is reachable. Not exercised. All seven account-creating paths read (table in the consolidated request); `approve-pre-licensee`, `bootstrap-break-glass-admin`, `cert-v2-user-fixtures` write the profile themselves with service rights behind their own gates.
- Live `manage-web-user` decides "is admin" from the profile role field (now protected by S1, but still fed by sign-up until S12).
- S2 impact: 64 profiles, 1 with a regulator, 3 staff with a regulator portfolio (none an account administrator), 6 holders of create/edit accounts of whom 3 are Super Administrators; holders of assign roles: 3, all Super Administrators.
- Observation for the owner: `agent-test+ffde361b@example.com` holds Super Administrator authority.
- DEF-E4-13 cause: approved E2 rule withholds email only; in-app notices go to all resolved recipients.
- DEF-E4-04: 782 of the 800 undelivered rows are `prudential_action_overdue` (5 Nov - 1 Dec).
- Scheduled overdue and remediation notices were created in-app at 06:25 and 06:30 UTC by the existing schedule (not by testing).

**S1 remaining verification:** blocked-account refusal is present in the function code but still NOT exercised (a blocked account cannot obtain a session, and no account may be blocked for a test). Backend bypass: not closed until S12, S2-S4 and S13 are applied.

**Functional execution (browser unless stated). Sign-in used: QA administrator `qa-e4-admin@qa.olras.invalid` via the owner's preview session; signed-out pages; refusal requests only.**
| Case | Result | What was done |
|---|---|---|
| T02-06-B Session and recovery, negative | Partial (EV-E4-09; restated 2 Dec against the original criteria: wrong-state/expired code, lockout, audit of refusals and the other roles not covered) | Signed-out protected pages -> sign-in with destination kept; empty and wrong credentials refused, no session; reset page without link refused; empty forgot-password sends nothing; no-session / forged-session / signed-out role command -> 401. Not covered: expired code, lockout; no reset email requested. |
| T07-02-B Service catalogue, negative | **PASS** (EV-E4-09) | Unknown service address -> catalogue; all 11 destinations opened signed out -> sign-in. DEF-E4-14 found, fixed, retested. |
| T07-02-A Service catalogue, positive | Partial (EV-E4-09) | 13 services, process pages, 3 public links, 13 sign-in links verified; redirect after sign-in verified with the QA administrator. Not verified as an institution user (DEF-E3-80/51). |
| T07-02-C Service catalogue, persistence | Partial (EV-E4-09) | Same catalogue after reload and across sessions; institution user not verified. |
| T19-04-A Audit and monitoring, positive | Partial (EV-E4-10) | Own profile edit saved; activity log readable (36,592); entries cannot be changed or removed (403). Profile change not logged (DEF-E4-15); Security Events empty for the Security Administrator role (DEF-E4-16). |

Also confirmed in the browser: Employee Management shows 0 accounts to the QA administrator (DEF-E4-03); staff opening the institution returns page are sent to the regulator queue and refused there (expected for this role).

**Defects:** DEF-E4-14 Medium **fixed and retested** (signed-out visitor on a package-gated page now goes to sign-in; `AppShell.tsx`, `lib/auth/loginRedirect.ts`, test `loginRedirect.test.ts`). New open: DEF-E4-15 Medium (profile edits not in the activity log; needs a database change), DEF-E4-16 Medium (Security Events not visible to Security Administrator; S15 prepared).

**Not executed and why:** every case needing the four QA staff accounts (still "must change password"), QA-B2 / Institution C, an applicant or portal account (held while DEF-E4-11 is open), scanning service, or AML/CFT. T02-05-C not run: it needs a role change, which is not permitted on QA accounts. Seven label-only buttons and the hook-dependency warnings: not started.

**Totals:** 78 PASS / 29 Partial / 8 Blocked / 0 FAIL / 24 Frozen / 230 Not tested = 369. Features 8/123 (F02-06 2/3, F07-02 1/3 + 2 Partial, F19-04 1 Partial). Journeys 0/26.

**Checks:** build OK (06:28 UTC); 24 focused tests pass (route guards, package gate, redirect). Full regression 06:42 UTC: 2,023 / 2,023 tests pass (224 files); typecheck exit 0; build OK (06:37). Lint unchanged (historical explicit-any only; no work done on it).

**Emails actually delivered: 0. Simulated: 0.** Data created: QA administrator's own phone and department (synthetic account). Cleanup addition: none required beyond the existing list.

## 2 Dec 2026 (later) - execution list
- S5 EXECUTED (migration 0036) and verified: `e4-b2/s5/s5-results.md`. No other database change.
- Compiled + rolled-back tests, NOT applied: S12 final (`results/s12-compile-and-tests.md`), S2 v3 (`results/s2-compile-and-tests.md`), S6 v3 (`results/s6-compile-and-tests.md`). Proposed backend functions (S3, S4, S9, S14, S12 marker) type-check identically to the live versions.
- Flagged test Super Administrator: `results/flagged-superadmin-snapshot.md` (removal prepared, not executed). DEF-E4-17 High recorded (grant has no identified actor, absent from Activity log; duplicate audit triggers on the role table).
- T02-06-B restated PASS -> Partial. Totals: 77 PASS / 30 Partial / 8 Blocked / 230 Not tested / 24 Frozen = 369.
- T02-05 role screen (QA administrator, browser): empty name, duplicate name and no-permission role each refused with a message. Creation NOT completed: the module tick box in the editor did not select (cause not yet diagnosed; no role was created). No status change.
- Frontend: public sign-up call can only send applicant / pre-licence registrant (`lib/auth/publicSignupRole.ts`, test added).
- Not done: S7 rewrite (finding: every internal staff level can read all profiles through the "triage" rule, so an added rule cannot restrict), S13 correction, compile of S7/S10/S11/S13/S15 statements, DEF-E4-15 fix, consolidated approval document, workbook update, two-session concurrency test, full regression, further functional cases.
- Open permission question for S2: role assignment is checked against `role_management.assign`; the Security Administrator and QA administrator hold `assign_role` instead.
- Emails actually delivered: 0. Simulated: 0.

## 2 Dec 2026 08:20 UTC - execution list continued
**Decision recorded:** role assignment and removal use `role_management.assign_role`. `assign` is a retired alias held by no role; `assign_permissions` covers role contents only. S2 v3 changed; test `roleAssignmentPermissionKey.test.ts` pins it. No permission granted to any account.

**Security packages (none applied):** consolidated approval `e4-b2/consolidated-approval-v4.md` (14 independently approvable items, S12 first). S13 corrected (institution regulators, all-regulators rule), S7 rewritten to the same policy, DEF-E4-15 profile-change log written. Compiled in a cancelled test (EV-E4-11): the 9 changed/needed S2 statements, the S6 authority rule, S7, S13, S11, S15, S10, DEF-E4-15 = 23 statements. Not re-run: 59 unchanged S2 and 12 unchanged S6 statements, S12 (unchanged since its compile). Post-check: nothing kept.

**Multi-regulator scenarios: EXECUTED in the cancelled test, not through the browser** (`e4-b2/results/multi-regulator-and-compile-v3.md`): only A refused; only B refused; both allowed; A + expired B refused; A + future B refused; both + expired third allowed; no permission refused; Super Administrator allowed; assign-role holder: ordinary role yes, protected role / own account / Super Administrator account refused.

**S7 finding:** the existing rule "Internal staff can read profiles for triage" lets every built-in staff level read every profile; S7 adds scoped visibility but cannot narrow that. Separate owner decision.

**Functional (browser, QA administrator):**
| Case | Result | What was done |
|---|---|---|
| T02-05-C Staff roles and scope, persistence | Not tested -> Partial (EV-E4-12) | Role created in the editor, reopened, one change saved, reopened: grants exactly as saved; 7 permissions in canonical and legacy lists; 2 activity-log entries. Next-role sign-in and enforcement for a holder not done. |
| T19-04-B Audit and monitoring, negative | Not tested -> Partial (EV-E4-13) | Signed-out read/insert/change/delete 401; signed-in staff insert/change/delete 403, no probe row; reversed date range empty. Institution-account refusal not exercised; DEF-E4-16 open. |
| T19-04-C Audit and monitoring, persistence | Not tested -> Partial (EV-E4-13) | Entries with actor and record persist after reload and reconcile with the role record. Next role, health view not done; DEF-E4-15 open. |

Role editor tick-box (DEF-E4-18, fixed, retested, 9 browser checks): module tick selects all ordinary actions and no sensitive privilege; partial shown; click on partial completes; sensitive ticked individually; clearing removes only that module; save and reopen preserve grants; a later edit keeps every other grant. Protected-permission refusal for an unauthorised user: signed-out save and role assignment refused (401); a signed-in user without the permission could not be exercised (no second usable account); covered for S2 by the cancelled-test checks G1-G3.

**Defects:** DEF-E4-18 Medium fixed + retested. DEF-E4-19 Medium (activity log could show an earlier filter's result) found, fixed + retested. Open unchanged: DEF-E4-15 (package ready), DEF-E4-16 (S15 ready), DEF-E4-17.

**Totals:** 77 PASS / 33 Partial / 8 Blocked / 0 FAIL / 24 Frozen / 227 Not tested = 369. Features 8/123. Journeys 0/26. No new PASS.

**Data created:** one unassigned QA role `QA-E4 Application Review Clerk` (id a47f31ca, 7 permissions, 0 holders) - added to the cleanup list. **Emails actually delivered: 0. Simulated: 0.** Notification rows created: 0.


## 2 Dec 2026 08:50-09:45 UTC - controlled security remediation and follow-up (approved work orders)

**Applied and evidenced** (`e4-b2/results/execution-2026-12-02.md`): S12, S2, S3/S4, S13, S6, S10, S11, S15, S9, S14, DEF-E4-15, flagged-account authority removal. DEF-E4-20 found and fixed.

**09:20-09:45 UTC (this entry):**
- DEF-E4-21: cause identified (role name written into account type). Corrected command drafted, not applied.
- Stop condition met for DEF-E4-21: DEF-E4-22 - seven access routines and two read rules ignore whether an institution link has ended, so the outgoing Primary User would keep access. Proposal S16 prepared, not applied. Owner decision needed.
- Open design point for DEF-E4-21: giving the incoming Primary User the portal role passes through the role-assignment guard, which tests the acting officer's own "assign role" permission.
- Account type "primary" on an ordinary applicant: no database rule grants institution authority from it alone once the institution association is cleared (licence recipient lookup needs the association; portal role label excludes applicants). Two display/eligibility observations recorded (DEF-E4-23, OBS-E4-24).
- S7: first-pass classification of 58 profile reads in 49 screens/hooks, 11 views, 21 backend functions written to `e4-b2/s7-final.md`. Final SQL, tests and rollback not written. Not applied.
- Scope-transition checklist written: `e4-b2/scope-transition-checklist.md`.

**Cases:** none executed in this window. No status changed.

**Totals:** 77 PASS / 33 Partial / 8 Blocked / 0 FAIL / 24 Frozen / 227 Not tested = 369. Features 8/123. Journeys 0/26.

**Cleanup inventory additions (synthetic, @qa.olras.invalid):** qa-s12-employee (Nadia Fernandez; mislabelled applicant / primary - DEF-E4-20 evidence; holds older "analyst" role row and QA clerk role: to be removed at cleanup, not before), qa-s12-employee-2 (Renee Baptiste; employee, analyst, QA clerk role), qa-s12-prelicence (pre-licence applicant), qa-s12-probe-1..4 (applicants; no staff or institution authority - verified by read 09:29 UTC). QA role "QA-E4 Application Review Clerk" now has 2 holders. Registration code capture: off.

**Emails actually delivered: 0. Simulated: 0.**

**Full regression 09:30-09:35 UTC (after all changes above):** 229 files / 2,049 tests passed, 0 failed (was 2,045 / 227 before the two new test files). No assertion or check changed.


## 2 Dec 2026 09:45-09:58 UTC - S16 review and cancelled test; DEF-E4-23; regression tests

- S16 final statement written (`e4-b2/sql/v5`): one shared "current link" rule and one "current membership" rule, used by 26 routines and 8 read rules. Review and results: `e4-b2/s16-review.md`. **Not applied.**
- Cancelled behaviour test (9 synthetic accounts, nothing kept): confirmed live today that ended, expired and future-dated links, and revoked, expired and future-dated memberships, can file returns, and that expired / future-dated ones can also read. With S16 only current links and memberships keep access; current access and no-access cases unchanged. 6 of 26 routines exercised.
- Owner decision 15:21 IST: Primary User replacement requires a new dedicated permission (no holder until granted). DEF-E4-21 command not yet rewritten for it; not applied.
- DEF-E4-23 fixed: own-profile "Primary user" label now reads a current Primary User link (`src/lib/primaryUserStatus.ts`, `src/pages/Profile.tsx`); 5 rule tests. Not yet seen in the browser.
- New regression tests: DEF-E4-20 (3), DEF-E4-22 (28), DEF-E4-23 (5).

**Cases:** none executed. **Totals unchanged:** 77 PASS / 33 Partial / 8 Blocked / 0 FAIL / 24 Frozen / 227 Not tested = 369.
**Emails actually delivered: 0.** Synthetic test accounts created and kept: 0.

**Full regression 09:54-09:58 UTC:** 232 files / 2,085 tests passed, 0 failed. Build clean (09:54:47). No assertion or check weakened.

## Functional-first execution, entry 1 — 2 Dec 2026 10:17–10:35 UTC (owner priority change approved)

**Reconciliation:** workbook `Test Cases`, this tracker and the open-case inventory now agree: 77 PASS / 33 Partial / 8 Blocked / 227 Not tested / 24 Frozen = 369; 268 open. The inventory (markdown and workbook sheet) is regenerated from the workbook by `e4-b2/tools/build_inventory.py`, with a batch (A–G) and the single held acceptance criterion per case. No Test ID, step or expected result changed.

**Session availability (verified, not assumed):**
- QA Administrator `qa-e4-admin`: NOT available to the agent. A direct test sign-in for a named account was refused ("only workspace admins and owners"); the automatic sign-in resolves to the requester's own genuine institution account, which was not used and its session file was deleted.
- Synthetic applicants (`qa-s12-probe-1..4`): same refusal; not available.
- Four QA staff accounts: still awaiting password reset (never signed in).
- Consequence: no signed-in case could be executed in this entry. Signed-out public cases are already PASS (T07-01-A/B/C, T07-02-B, T15-01-A/B); the remaining signed-out candidates (T15-01-C, T02-06-B/C, T02-01-C) each need a staff or applicant read-back to meet their criteria, or would trigger the sign-in service's own mailer (DEF-E4-05).

**Cases executed:** none. **Newly passed:** none. **Journeys completed:** 0/26. **Totals unchanged.**

**Defect work:** DEF-E3-67 (T15-04-A Blocked) — cause confirmed in the live command `conduct_signal_create`: it refuses a signal with no institution/sector for everyone but a Super Administrator, and the form sent neither. Fix: institution search and sector choice added to "Raise a supervisory signal"; the button stays disabled until one is chosen; the regulator is taken from the chosen sector. Rule tests `src/test/conductSignalScope.test.ts` (6) pass; build OK. Browser retest and persisted read-back pending a Conduct Analyst sign-in — status stays Blocked until then.

**Held criteria recorded in the inventory:** T02-03-A/B/C (DEF-E4-21 + new permission); Primary-User-change variant of T02-02-A/B/C (S6 amendment); ended/expired/future access refusals in T02-04-B and the institution-user negatives of modules 07 and 09 (S16). S7: no case held; visibility cases are not PASS while behaviour breaks their criteria.

**Security (20%):** no change in this entry; S16, DEF-E4-21, S6 amendment, S7 not applied. Emails sent: 0. Database changes: 0.

## Functional-first execution, entry 2 — 2 Dec 2026 10:32–10:40 UTC

Owner authorized sign-in as the existing QA accounts. Named sign-in retried twice (10:32 and 10:34 UTC): refused both times — the workspace allows it only for requests from a workspace admin or owner. Automatic sign-in still resolves to the requester's genuine institution account; not used, session file deleted. Owner chose: a workspace admin/owner sends the next request. Dependencies still open: reset of the four QA staff accounts; QA-B2; regulator assignments; a Conduct Analyst role on an existing QA account (none holds it). Cases executed: none. Totals unchanged: 77 / 33 / 8 / 227 / 24. Emails 0, database changes 0.

## 2 Dec 2026 11:16-11:30 UTC - Stabilization after migration 0046, frontend permission, S16 follow-up

### DEF-E4-25 (process deviation, recorded at owner's instruction)
Migration 0046 (Primary User replacement, "Assign Primary User" permission, S6 amendment) was applied on its own, although the approved plan was to apply it together with S16. Cause: the instruction "complete DEF-E4-21 ... complete the approved S6 amendment" was read as execution approval without re-checking the coordination condition in `s16-review.md` ("Applied only together with DEF-E4-21").
Exposure assessment: ending a Primary link sets it inactive; under the unresolved S16 paths an inactive link can still file returns (measured 09:52 UTC). The routine that was live before 0046 ended links the same way, so the exposure is not new, but it is open until S16 is applied.
Containment in place: 0 roles hold the permission; shared routine not callable by signed-in or signed-out users; 0 replacements since 0046; 0 ended Primary links exist. One portal-access request of type "Primary User change" is in status Submitted and must not be decided before S16. No technical block stops the two Super Administrators; that is an instruction, not a control.

### Verified
- Live routine bodies equal the reviewed file and migration 0046 (md5 of body): guard ee9fc0ef, shared routine 980bbbd1, assign_primary_user d345fa4b, entity_access_request_decide 5fc67a42.
- Rollback `sql/v6/def-e4-21-primary-user-replacement.rollback.sql` executed inside a cancelled transaction (`tests/def-e4-21-rollback-verify.sql`): ran without error; restored entity_access_request_decide = dbf6c49a (identical to migration 0044 and to the text saved from live before 0046); guard = 74468ce1 (identical to the previous text); shared routine absent; permission rows = 0. The assign_primary_user fingerprint was masked in the tool output, so it is confirmed only by construction (text taken byte-for-byte from migration 0041, expected 5b1ae8c8). NOT executed for real.
- Two-session test: with a second session holding the per-institution replacement lock, a replacement waited 4.0 s and was refused by the lock timeout; nothing kept. (A first attempt with two tool calls did not overlap and proved nothing.)
- Open point: the shared routine is executable by the `app_certification_runner` database role through default grants. Not changed (certification objects are frozen); listed for the consolidated approval.

### Frontend
- Assign/Change Primary User button and the confirm button are behind `license_management.assign_primary_user` (PermissionGate; Super Administrator bypass unchanged). Confirm button previously carried the wrong label `licensee_management.edit`.
- Permission added to `src/lib/rbac/catalog.json`; Role Management reads the permission list from the database, where it exists. No role granted. `docs/rbac/permission-disposition.*` regenerated by the existing script (it was already out of date).
- Not verified in the browser (no QA session).

### S16 - NOT APPLIED (safety conditions not met)
- Line review of the eight routines done: `get_application_list_page`, `get_my_licenses_page`, `resolve_return_form_version` use the point-of-contact mapping and profile association only; `onboarding_overview`, `registration_journey_register` are staff registers; no S16 change needed. Residual (display/readiness only, date-blind): `onboarding_journey_context`, `onboarding_request_membership_by_token`, `onboarding_registration_handoff_ready`.
- DEF-E4-24 (new, existing defect): `finalize_complaint_with_attachments` compares against a role value "staff" that does not exist, so it errors for any signed-in caller who is not the complainant. This is why the complaint-attachment test could not be measured. Needs a routine fix (consolidated approval).
- Still untested: 17 of the 26 changed routines, row-level tests of 7 read rules, licence-certificate storage rule, officer and Super Administrator branches for those.

### Functional defects
- DEF-E3-49 fixed (not browser-retested): the declaration window now says which item is actually missing (date of birth, or an ID/passport of at least 4 characters) instead of claiming all three are missing.
- DEF-E3-46b root cause: the thread routine lists inbound messages in "Delivery evidence" without their direction; needs a routine change (consolidated approval). Not fixed.
- DEF-E3-67: "Change" button in the signal form labelled for the action-coverage check.

### Queue
- `execution-queue.md` (also in Files): 268 cases in execution order - A 33, B 30, B/C 11, C 74, D 64, E 11, F 37, G 8.

No functional case executed. Totals unchanged: 77 PASS / 33 Partial / 8 Blocked / 227 Not tested / 24 Frozen.

## 2 Dec 2026 11:29-12:00 UTC - containment, S16 test completion, DEF-E4-24, DEF-E3-46b (no database change applied)

Record: `e4-b2/results/execution-2026-12-02-round2.md`. Approval request: `e4-b2/consolidated-approval-v5.md`.
- Primary User rollback NOT executed; migration 0046 unchanged; pending request untouched; permission granted to nobody.
- Primary User containment prepared and tested in a cancelled statement (14 checks, Super Administrator included, no side effects, rollback verified). NOT applied - awaiting approval.
- S16: all 26 routines, 8 read rules and the certificate file rule measured; officer / Super Administrator branches unchanged. NOT applied.
- DEF-E4-24: measured that the routine fails for every signed-in caller including the complainant; correction prepared (two variants), null-safe after a hole found in the first draft; authorization tests recorded. NOT applied.
- DEF-E4-26 (new, observation, owner decision): creating a "primary" portal account for an institution that already has a Primary User adds a second one; not covered by the containment; not tested.
- DEF-E3-46b: screen corrected (received messages no longer shown as sent / unconfirmed; 4 rule tests); routine change prepared, NOT applied; browser retest queued.
- DEF-E3-49, DEF-E3-67: kept as built; browser retests queued (DEF-E3-67 needs the Conduct Analyst).
- DEF-E3-48 reviewed: the screen already shows "Obligations derived: n created, n closed"; needs re-observation in the browser, no change made. DEF-E3-14 needs browser observation; no change made.
- Navigation-icon CI failure: cause is one seeded menu row; one-row fix prepared, NOT applied; check unchanged.
- Conduct Analyst candidate: `qa-e4-analyst@qa.olras.invalid` - details in the record, nothing assigned.
- QA sign-in: named-account sign-in refused again at 11:49 UTC (workspace admin/owner required). Functional cases executed: 0.
- S7: NOT completed - final statements, screen changes, authorization tests and rollback remain to be written.
- Totals unchanged: 77 PASS / 33 Partial / 8 Blocked / 227 Not tested / 24 Frozen.

## 2 Dec 2026 12:10-12:45 UTC - approved items 1-6 applied; DEF-E4-26 contained on account creation (round 3)

Record: `e4-b2/results/execution-2026-12-02-round3.md`. Open requests: `e4-b2/consolidated-approval-v6.md`.
- Primary User hold APPLIED (migration 0047); live text = tested text. Hold stays on until DEF-E4-26 is closed in the membership store and the certificate download is checked. Request 06f441fd still SUBMITTED; "Assign Primary User" held by no role; 0046 not rolled back.
- S16 APPLIED (0048-0051) and S16b certificate rule APPLIED (0052); 28 routine fingerprints = reviewed file; post-deployment matrix PASS (ended, expired and future-dated links and memberships = no access; current access, officers, Super Administrator work). DEF-E4-22 closed in the database. Actual certificate download not yet checked (needs a QA session).
- DEF-E4-24 APPLIED in the scoped form (0054): legacy "admin" alone refused; institution membership alone refused; 20 caller cases measured. Browser retest pending.
- DEF-E3-46b routine APPLIED (0053); database and both screens now use the same direction field. Browser retest pending.
- Menu icon row corrected; `validate-nav-icons` passes.
- DEF-E4-26: confirmed in the account-creation function (second Primary membership and orphan account); FIXED and deployed for that route with 5 rule tests. Membership request + approval can still produce a second Primary: database rule prepared and tested, NOT applied (v6 item A). Existing data: Apex Commercial Bank has two approved Primary memberships - untouched.
- QA sign-in tried once (12:25 UTC): refused, workspace admin or owner required. Functional cases executed: 0. Newly passed: 0.
- Conduct Analyst steps and a separate approval identity (`qa-e4-supervisor`) recorded; nothing assigned.
- S7: NOT completed.
- Totals unchanged: 77 PASS / 33 Partial / 8 Blocked / 227 Not tested / 24 Frozen.


## 2 Dec 2026 round 4 (functional priority reset)

Record: `e4-b2/results/execution-2026-12-02-round4.md`. Evidence EV-E4-19.
- QA session: the preview is signed in as a genuine account (not used, session discarded); named QA sign-in tried once at 12:56 UTC for a different requester: refused (workspace admin or owner only). Not retried.
- Executed: T03-01-B (registration, negative) signed out, browser + refusal requests. Not tested -> Partial. Staff-side refusals (non-officer, wrong regulator, wrong state, audit) need QA staff sessions.
- Signed-out criteria of the 17 open module 07 cases were already exercised (EV-E4-09, EV-E3-01); what remains in each needs an institution or staff session. No other open case has a criterion a signed-out visitor can complete.
- DEF-E3-81 fixed on screen: the institution's Supervisory Plan tab creates the plan through the governed operation, opens it, lists the institution's plans and explains refusals. Browser retest pending.
- DEF-E3-80 fixed on screen: "Create Primary/Secondary User" shown only with the user-creation permission; refusal in plain words. Browser retest pending.
- DEF-E4-27 (low, backend) recorded.
- Totals: 77 PASS / 34 Partial / 8 Blocked / 226 Not tested / 24 Frozen.


## 2 Dec 2026 round 5 (QA Security Administrator session)

Session: qa-e4-admin@qa.olras.invalid via the preview (works from 13:12 UTC). Role: Security Administrator; no regulator; permissions only in roles, users (view/create/edit), activity log, security events, settings (view), AI panels (view). Evidence EV-E4-20.
- T19-04-A Partial -> PASS: profile change, log entry with actor and earlier/new values, refused page recorded in Security Events, export; DEF-E4-15 and DEF-E4-16 closed by retest.
- T19-04-B, T19-04-C stay Partial: need an institution/applicant session and a second staff session.
- T02-05-C, T02-06-B/C, T16-01-C, T18-06-A, T19-01-A not completable on this account (next-role sign-in, officer, report or institution access).
- Access sweep (27 addresses): 14 show the access notice as expected (licensees, returns queue, reports, forms, supervision plans, complaints, enforcement, documents, Fit & Proper, correspondence, channel health, fees, registration review). Opened though outside the remit: /applications, /payments (empty) - DEF-E4-28; settings and master data change buttons shown to a view-only role - DEF-E4-29.
- Supervisory Plan retest not possible: /supervision/plans is refused for this role (needs two QA users with prudential permissions).
- DEF-E3-80 retest not possible: /admin/licensees refused; "Add Web User" lists no institution for an account without a regulator.
- Role needed per remaining group: licensing officer + approver (Batch C), prudential analyst + supervisor (E), conduct analyst + supervisor on QA-B1 (F), institution Primary/Secondary user (D, module 07), configuration administrator (Batch B T01), Super Administrator (T19-03 package).
- Totals: 78 PASS / 33 Partial / 8 Blocked / 226 Not tested / 24 Frozen.


## 2 Dec 2026 round 6 (QA permission matrix; DEF-E4-28/29)

Session: qa-e4-admin@qa.olras.invalid via the preview. Evidence EV-E4-21 (`e4-b2/results/ev-e4-21/`).
- QA role and permission assignment matrix saved: `e4-b2/qa-assignment-matrix.md` (five existing QA accounts, existing roles only, exact permissions, QA-B1 responsibility, maker-checker pairs, 267 open case IDs by module, owner checklist, removals after certification). Nothing assigned.
- Read today: officer, analyst, supervisor and approver still carry a temporary password with a forced change and no regulator; no "QA-B2" regulator exists.
- DEF-E4-28 fixed and retested in the browser: /applications and /payments now show the access notice to a staff role without the applications, licensing or fees modules. Closed.
- DEF-E4-29 fixed and retested in the browser: Branding, Security Settings and Master Data show no change controls to a view-only role (settings.edit required). Closed. No backend or configuration change.
- No functional case executed: every remaining open case needs a regulator-scoped, institution-side or second staff session (see matrix). No case status changed.
- Regression 2,124/2,124; build clean.
- Totals: 78 PASS / 33 Partial / 8 Blocked / 226 Not tested / 24 Frozen.


## 2 Dec 2026 round 7 (owner decisions recorded; execution attempt)

Record: `e4-b2/qa-execution-prerequisites.md`.
- Owner decisions of 13:44 UTC recorded: matrix approved in principle (owner assigns through the application); no fee role for QA accounts; QA-B1 only for now; reuse existing institution-side accounts; configuration on isolated QA records only.
- Session available: qa-e4-admin only. Read at 13:50 UTC: officer, analyst, supervisor and approver still have no regulator, one role each, a temporary password and no sign-in.
- Named sign-in as the applicant qa-s12-probe-1 tried once at 13:47 UTC: refused (workspace admin or owner only). Not retried. Applicant and pre-licensee cases therefore need the owner to sign in to the preview as that account.
- qa-e4-admin: every remaining open case in modules 02 and 19 needs a second role's sign-in, an institution-side account, integration or recovery tooling, or publishing. Nothing further runnable on this account.
- Cases executed: 0. Newly passed: 0. No status changed.
- Totals: 78 PASS / 33 Partial / 8 Blocked / 226 Not tested / 24 Frozen.

## Round 7a — first Primary User choice (2 Dec 2026)

Owner chose to re-enable qa-e3-reg1 as the QA institution's first Primary User. Read-only check: the account is a pre-licence registration account with a blocked sign-in; no screen re-enables it and no screen attaches an existing account as Primary User. Not carried out; no record changed. Details in `e4-b2/qa-execution-prerequisites.md`. Cases executed 0, passed 0. Totals unchanged: 78 PASS / 33 Partial / 8 Blocked / 226 Not tested / 24 Frozen.

## Round 7b — first Primary User, new QA account approved (2 Dec 2026)

Owner approved one new QA portal account via the normal Web Users screen. Browser attempt as qa-e4-admin stopped at "Access Denied" on the institution page (no Licence Holders access, no regulator); nothing submitted, no record changed. Evidence EV-E4-22. Creation now waits on the owner following the steps in `e4-b2/qa-execution-prerequisites.md`. Cases executed 0, passed 0. Totals unchanged: 78 PASS / 33 Partial / 8 Blocked / 226 Not tested / 24 Frozen.

## Round 8 (2 Dec 2026): QA Primary User, owner-approved plan

- Temporary view-only role and QA-B1 placement given to qa-e4-admin, then removed and verified removed (EV-E4-23, exact statements kept).
- Creation not carried out: no QA administrator session is available (preview signed in as the owner's own account; named-account sign-in refused). No account created.
- Finding: neither "Create Primary User" nor "Reset Password" shows the temporary password; QA mail is withheld, so a new QA portal account cannot be signed into without a visible password.
- Cases executed 0, passed 0. Totals unchanged: 78 PASS / 33 Partial / 8 Blocked / 226 Not tested / 24 Frozen.

## Round 9 (2 Dec 2026): QA Primary User created; portal cases started

- QA Primary User qa-e3-primary@qa.olras.invalid created through the normal Web Users screen as qa-e4-admin (temporary view-only role and QA-B1 placement applied 14:20, removed 14:22, verified). EV-E4-23.
- Signed in as the Primary User through the login page; forced password change completed.

| Case | Result | What was done |
|---|---|---|
| T07-02-A Service catalogue, positive | **PASS** (EV-E4-24; was Partial) | As the institution Primary User: sign-in from a service page lands on its destination; all 13 service sign-in actions open their portal page (Applications, post-licence request with licence LIC-2026-000168 recognised, Returns, Returns Dashboard, Correspondence, Supervisory Actions, Information Requests, Profile) with no refusal. |
| T07-02-C Service catalogue, persistence | **PASS** (EV-E4-24; was Partial) | Destination kept after reload; catalogue identical signed out, signed in and in a second independent session. |

- New observations: candidate DEF-E4-30 (creator's Web Users list does not show the user just created); QA-B1 has no post-licence service configured, so post-licence journeys wait on configuration.
- Totals: 80 PASS / 31 Partial / 8 Blocked / 226 Not tested / 24 Frozen. Workbook update due with the next batch.

## Round 10 (2 Dec 2026, 14:32-15:00 UTC): institution portal execution, two defects fixed

Sessions: qa-e3-primary (institution Primary User, normal sign-in) and qa-e4-admin (read-only checks). Only QA-E3 records and the Primary User's own profile were changed, through the normal screens. No e-mail sent (2 notices queued, both held as QA origin), no payment, no publishing, no role, account or Primary User change, no access request reviewed or decided. Apex Commercial Bank's pending request is still SUBMITTED.

| Case | Result | What was done |
|---|---|---|
| T07-07-A Cross-entity boundary, positive | **PASS** (EV-E4-25; was Not tested) | Other institution's licence, thread and filing refused by direct address; 8 staff pages refused; server returns only own records. |
| T07-07-C Cross-entity boundary, persistence | **PASS** (EV-E4-25, EV-E4-28; was Not tested) | Same refusals after reload and in a second sign-in; 16 refusal events stored and visible to the Security Administrator. |
| T16-01-C Inbound correspondence, persistence | **PASS** (EV-E4-26; was Partial) | Institution reply on COR-2026-000018 sent, kept after reload, waiting party and held notices correct. |
| T19-04-B Audit and monitoring, negative | **PASS** (EV-E4-25; was Partial) | Institution user reads no audit or security rows; refusals recorded. |
| T19-04-C Audit and monitoring, persistence | **PASS** (EV-E4-28; was Partial) | Institution user's profile change and refusals visible to the Security Administrator and reconciled. |
| T07-03-A Membership and access letter, positive | Partial (was Blocked) | First Primary User provisioned (EV-E4-23); access request submitted and withdrawn; staff approval not done. |
| T07-03-B negative | Partial (was Not tested) | Screen and server refusals verified; S16 date-bound refusal held. |
| T07-03-C persistence | Partial (was Not tested) | Request and withdrawal persist with events; staff-side reconciliation pending. |
| T07-05-A Deadlines and F&P workspace, positive | Partial (was Not tested) | Pages open with correct empty states; no obligation or assessment request exists for QA-E3. |
| T07-07-B negative | Partial (unchanged) | Write and service refusals added; only the S16 date-bound refusal remains. |

Attempted, not runnable with this account alone: T07-04 (needs a secondary user), T07-05-B/C and T07-06 (no obligation, action or request exists), returns filing and post-licence requests (QA-B1 has no return rule and its one service is inactive).

Features: F07-02, F16-01 and F19-04 now 3/3 (awaiting independent review); F07-07 2/3. Journeys: J07 Blocked to Partial; J04 portal hand-over demonstrated; J09 still Blocked (no return rules); J16 updated.

Defects:
- DEF-E4-30 Web Users listing: cause confirmed (direct read of the accounts table, empty for staff without an older role type). Fixed: tab reads through the permission-checked list service narrowed to the institution; failed read is shown as such and offers no create button. Service redeployed (rollback: previous file). Verified at the service and on Licensee Web Users as qa-e4-admin (EV-E4-27). Institution tab not retested in the browser: qa-e4-admin has no Licence Holders access.
- DEF-E4-31 (new, High): an officer's unsent draft reply was shown to the institution user with Edit/Delete. Fixed on screen and browser-retested (EV-E4-26). The server read rule still returns the draft through the API: exact change in `e4-b2/consolidated-approval-v6.md` addendum, not applied.
- DEF-E4-32 (new, Low): Activity Logs show an institution user as an account id.
- DEF-E3-26 / DEF-E3-51: partly resolved (supported provisioning route works; no automatic provisioning at licence issue; no QA post-licence service). DEF-E3-80: permitted-user path browser-verified; non-permitted officer retest pending. DEF-E3-46b: institution screen wording verified.
- Certificate storage rule (0052): institution user downloaded `license-certificate-LIC-2026-000168.pdf` in the browser.

Regression: 2,132/2,132 tests; build clean. Workbook, queue, inventory and evidence register updated (EV-E4-21 to EV-E4-28).

Totals: **85 PASS / 32 Partial / 7 Blocked / 221 Not tested / 24 Frozen** (369).

## Round 11 (3 Dec 2026, 08:20-08:50 UTC): stabilisation group 1 - security closure, no cases executed

No browser case was executed (no QA session; named sign-in refused once, not retried). Totals unchanged: **85 PASS / 32 Partial / 7 Blocked / 221 Not tested / 24 Frozen** (369). Evidence: EV-E4-29.

Defects:
- DEF-E4-33 (new, Critical): 57 test and timing routines runnable by any signed-in account, two of them able to run any command or empty any table. Fixed (change 0055); effective rights read back; signed-out API calls refused.
- DEF-E4-31: read rule applied (change 0056); rule and data read back; browser retest pending.
- DEF-E4-34 (new, High): web-user deletion left half-removed accounts. Code fixed and deployed, 11 tests; database part is package v7 item 4; no live deletion run. 12 existing sign-ins without a profile recorded, untouched (includes qa-e3-reg1).
- DEF-E4-35 (new, High): Web Users listing returned every account to any holder of user-management view. Fixed and deployed (all-regulators rule), 4 tests. EV-E4-27 no longer reproduces for the QA administrator, who has no regulator assigned.
- DEF-E4-36 (new, Critical, open): two routines runnable directly by any signed-in account (`supervisory_evidence_source_resolve`, `returns_calculate_metrics`). Exact change in package v7 item 1b, awaiting approval.
- DEF-E4-37 (new, High, open): the all-regulators rule is enforced only for account management, access requests and Primary User assignment; the shared scope rules and 43 backend functions do not apply it. 50 of 54 staff accounts have no regulator, so the correction is sequenced after regulator assignment (package v7 items 5, 5b).

- DEF-E4-38 (new, High): public complaint filing failed when an extra respondent row was empty. Fixed, deployed, 5 tests; refusal verified by direct call; successful filing not re-run.
- Monitoring: vulnerability review, Institution 360 business profile and entity-access errors no longer reproduce in the live definitions (not browser-exercised).

Regression: 245 files / 2,156 tests pass; build and typecheck clean; lint baseline in place (7,068 recorded, no new violations allowed).

## Security closure v8 - 2026-12-03 (EV-E4-30)
Certification totals unchanged: 85 PASS / 32 Partial / 7 Blocked / 221 Not tested / 24 Frozen (no browser session; nothing marked PASS).
Defects DEF-E4-39 to DEF-E4-48 logged; all Fixed - Verification Pending except DEF-E4-44 (DS-2, Open, package awaiting approval). Details and evidence: `.lovable/reviews/e4-b2/results/ev-e4-30/README.md`.

## Round 12 (3 Dec 2026, 09:56-10:15 UTC) - EV-E4-31
- T15-01-C: Not tested -> **Partial** (filed in browser, CMP-2026-000135, record and QA-held notices read back; staff-side inspection pending a QA staff session).
- DEF-E4-44 (DS-2): stage 1 (0060) and stage 3 (0061) applied and deployed; signed-out refusals verified; full sign-in verification pending a QA account with two-step on; stage 4 not applied.
- DEF-E4-49 (new, Critical, open): invited-account email claim on access-request approval. Package v9 N1.
- DEF-E4-50 (new, Critical): active content in correspondence messages. Fixed (trusted sanitiser), 10 tests; screen check pending.
- DEF-E4-51 (new, Critical, open): detection routine runnable by any signed-in account. Package v9 N3.
- DEF-E4-52 (new, Critical): screening on an unreadable assessment. Fixed and deployed; signed-in check pending.
- DEF-E4-53 (new, Critical, open): "accept suggestion" target not restricted. Package v9 N5.
- DEF-E4-54 (new, Critical): return resubmission without per-return check. Function part fixed and deployed; database part package v9 N6.
- Backend-to-backend return analysis call now carries the caller's token (no privileged identity).
- No QA session available (named sign-in refused). Totals: **85 PASS / 33 Partial / 7 Blocked / 220 Not tested / 24 Frozen** (369).
- DEF-E4-55 (new, Critical): media screening on any named individual. Fixed and deployed; signed-in check pending. Second deep scan reconciled in EV-E4-31 addendum; local pipeline all green after one lint correction.

## Round 13 (3 Dec 2026, 10:20-10:35 UTC) - EV-E4-32
- DEF-E4-51 (N3), DEF-E4-54 database part (N6), DEF-E4-53 (N5): applied (change 0062); rights and trigger read back; signed-out calls refused. Fixed - Verification Pending (signed-in and screen checks need a QA session).
- Correspondence refresh after reply/dispatch: fixed in code, 1 test; screen check pending.
- DEF-E4-34: 11 deletion tests re-run, pass; database part still package v7 item 4.
- Primary User integrity re-read: 8 active links, none duplicated; Apex still the only institution with two approved Primary memberships; nothing changed.
- Quick scan: 1 Critical (D1 structural flag), 38 Warnings. Deep scan started 10:24 UTC.
- Named QA session refused again; no case executed. Totals: **85 PASS / 33 Partial / 7 Blocked / 220 Not tested / 24 Frozen** (369).
- DEF-E4-56 (new, Critical): bulk intake filed applications in any person's name. Restricted to the officer's regulator scope over the person's institution; deployed; Fixed - Verification Pending (EV-E4-31 addenda 10:55, 11:30).
- DEF-E4-57 (new, High): bulk intake service checked the complaint permission while the screen used Application Management. Service and screen now require Application Management Import; no role granted; deployed; Fixed - Verification Pending.
- DEF-E4-58 (new, High, open): bulk intake audit not atomic and names the applicant as creator. SQL prepared, not applied; feature disabled for all workflow types.
- DEF-E4-59 (High, Fixed - Verification Pending): applicant and filing officer can no longer approve or reject the same application on any path (migration 0063; in-migration self-test T1-T7 passed; EV-E4-31 addendum 12:00). Signed-in browser verification pending a QA staff session.

## E4 - 2026-12-03 11:55-12:20 UTC (items C and B applied)
- DEF-E4-26 (High, Fixed - Verification Pending): one current approved Primary User per institution enforced in the database (migration 0064, self-test T1-T3). Apex unchanged.
- DEF-E4-49 / N1 (Critical, Fixed - Verification Pending): access-request approval attaches only a unique, active, confirmed account with proven ownership (migration 0065, self-test T1-T5).
- Item A (second sign-in enforcement) and item E (all-regulators shared rules): SQL prepared, not applied. S7 not advanced.
- Named QA sign-in refused a third time; no browser case executed. QA analyst list: `e4-b2/qa-analyst-checklist.md`.
- Totals unchanged: **85 PASS / 33 Partial / 7 Blocked / 220 Not tested / 24 Frozen** (369). Evidence: EV-E4-31 addendum 12:20.
- 12:25 UTC: deep scan reconciled (EV-E4-31 addendum). DEF-E4-60 (Critical, Fixed - Verification Pending): signed-in callers cannot choose notification recipients or wording. DS-5 follow-up fixed. New open: DEF-E4-61 (screening provider verified flag), DEF-E4-62 (complaint duplicate confirmation with view-only), DEF-E4-63 (staff guidance bundled for external users), queued-email path in send-notification. Second sign-in test account chosen by owner: qa-s12-probe-1.

- 14:00 UTC security closure round (EV-E4-32): migrations 0066-0070 applied (DEF-E4-61, classification routine, DEF-E4-62, DS-2 stage 4 central gate, DEF-E4-64 sweep of 38 internal routines). 86 backend functions gated; DEF-E4-63 manual chapters served by staff-checked function; DEF-E4-65 queued-email actions server-only; DEF-E4-66 formula-safe exports; DEF-E4-67 logged (Low). All Fixed - Verification Pending: no signed-in session, fresh deep scan pending. Open: package v12 (S7, E, A-on, R, W-DB, W-FN, W-DYN, W-CFG). Certification totals unchanged: **85 PASS / 33 Partial / 7 Blocked / 220 Not tested / 24 Frozen** (369).

## Licensing lifecycle fixes (4 Dec 2026, 04:49-05:30 UTC) - change 0071, evidence `licensing-fix/`
- DEF-E4-68 (Critical, Fixed - Verification Pending): final approval refused although the page looked clear. Cause: server resolved forms with the application's stored regulator, the page with the sector's owner, so no requirement row existed; no fallback declaration; approval service dropped the gate detail. Fix: sector-owner regulator in classification, pin + reconcile + required-form check inside submission, reconcile before readiness at final approval, gate detail returned, readiness panel for staff.
- DEF-E4-69 (High, Fixed - Verification Pending): applicant refused when answering an RFI raised after the first review step. Fix: dedicated respond-right check; RFI on an in-review application reopens it and closure restores the earlier state.
- DEF-E4-70 (Critical, Fixed - Verification Pending): submitted applications could be changed or submitted again by direct call (classification change, form responses, repeat submit). Fix: one server editability rule on every route; form-response lock; ALREADY_SUBMITTED guard.
- DEF-E4-71 (Low, Fixed): two dormant payment rules removed; signed-in accounts hold no write right on payments (verified), so status manipulation was not possible.
- Verification actually run: in-change self-test on a temporary QA application (scenarios 0, 1 to submission, 2, 4, 5, 6, 7; all rolled back, 60 applications before and after, APP-2026-002022 checksum unchanged); signed-out refusal on 8 routes; 6 new unit tests.
- Not verified: browser journeys (named QA sign-in refused again; only the owner's own account was offered and was not used); final approval issuing a licence end to end (scenario 1 second half, scenario 3 on screen); post-licence and renewal journeys (scenario 8).
- APP-2026-002022 not modified. Repair and undo statements: `licensing-fix/APP-2026-002022-repair.NOT-APPLIED.sql` / `.ROLLBACK.sql`.
- Totals unchanged: **85 PASS / 33 Partial / 7 Blocked / 220 Not tested / 24 Frozen** (369).

### 4 Dec 2026 - Actionable prerequisite details (change 0072, EV-E4-34)

- DEF-E4-72 (Medium, Fixed - Verification Pending): the final-approval prerequisite panel said "1 of 1 required form(s) not yet submitted" for APP-2026-002022 although a submitted response on the pinned version exists; the sentence was composed in the browser from two counts and no server source named the form or the cause. Fix: read-only server diagnosis per required form (name, version, status, cause, missing mandatory fields/documents by section) returned with the staff prerequisite view and through a new applicant-safe view; panel rebuilt with expandable failed prerequisites, neutral/green cleared ones and links to the affected form and section. The approval decision itself is unchanged (`application_licensing_readiness` not modified).
- Diagnoses: CLEAR, WAIVED, NOT_STARTED, DRAFT_INCOMPLETE, DRAFT_NOT_SUBMITTED, SUBMITTED_NOT_LINKED, VERSION_MISMATCH, CONFIGURATION_MISSING. Repeatable/hidden sections are reported as not checked, never as missing.
- Read-back on existing records (no record changed; requirement, response and application checksums identical before/after): 11 requirements - 7 CLEAR, APP-2026-002022 SUBMITTED_NOT_LINKED, APP-2026-002010 DRAFT_INCOMPLETE (21 missing items listed by section), APP-2026-001929 and APP-2026-002015 NOT_STARTED.
- Signed-out calls to both views and to the internal routines: refused (401). Signed-in and on-screen checks: NOT RUN - opening a session for qa-e4-admin was refused again (workspace admin/owner only); no test user created.
- DEF-E4-73 (Medium, Open - approval needed): `application_licensing_readiness(uuid)` (the internal check behind the staff view) is directly executable by any signed-in account and has no caller check, so prerequisite states of any application can be read by id. Not changed in this round; the new per-form detail was deliberately kept out of it. Proposed: revoke client execute after confirming every caller is server-side.
- DEF-E4-74 (Low, Open): requirement status `ACCEPTED` is allowed by the table rule but the prerequisite check does not count it as clear. No such row exists today (4 PENDING, 7 SUBMITTED).
- Exact SQL and rollback: `.lovable/reviews/licensing-fix/0072-prerequisite-details.sql` / `.ROLLBACK.sql`.
- Certification totals unchanged: **85 PASS / 33 Partial / 7 Blocked / 220 Not tested / 24 Frozen** (369).

### 4 Dec 2026 - Submitted answers blank for staff on Application Detail (change 0073, EV-E4-35)

- DEF-E4-75 (High, Fixed - Verification Pending): staff saw an empty "Submitted Forms" tab on APP-2026-002022. Confirmed cause (live records, audit history): the tab reads only the working copy `applications.data.forms_data`; that copy was emptied after submission when the applicant's screen changed the classification of the already-submitted application (3 Dec 13:47, 4 Dec 04:33-04:34, before change 0071 closed that route) - the 04:33 change matched no form, the 82 answers were moved to `retired_forms_data`, and the 04:34 change did not move them back. Not an access defect (reviewer had full read rights; every request returned 200). Scope: 1 of 60 applications.
- Repair APPLIED to APP-2026-002022 only (owner-approved plan; statements 1-2 of `licensing-fix/APP-2026-002022-repair.sql`, undo in `.ROLLBACK.sql`): requirement 08ff0c8e linked to submitted response a4399028 and marked SUBMITTED; 82 archived answers returned to `forms_data` (identical to the submitted response). Statement 3 (stray Merchant Bank draft) NOT applied. Read-back: other 59 applications, their requirements and all form responses unchanged (checksums identical before/after).
- Change 0073: `application_classification_update` now returns archived answers when their form applies again (authorization and editability check unchanged; audit records `restored_form_answers`); new read-only `application_submitted_form_answers` (same read rule as the application; signed-out call refused 401) lets the read-only tab show the applicant's submitted record where the working copy is empty, with an explicit notice instead of a blank form when nothing exists. Applicant editing and save path unchanged. `DecisionReadySummary` needed no change (it does not display answers).
- Verification: 5 new unit tests pass; read-back as above; submitted applications with a blank listed form: 1 before, 0 after. Signed-in on-screen check as staff and execution of the restore path by a real classification change: NOT RUN (no QA session). Owner can confirm by reloading APP-2026-002022.
- Exact SQL and rollback: `.lovable/reviews/licensing-fix/0073-submitted-form-answers.sql` / `.ROLLBACK.sql`.
- Certification totals unchanged: **85 PASS / 33 Partial / 7 Blocked / 220 Not tested / 24 Frozen** (369).

### 2026-12-04 security remediation round (EV-E4-33)
- Scan of 3 Dec assessed finding by finding: `.lovable/reviews/e4-b2/results/ev-e4-33/finding-status.md` (84 code, 67 database).
- Critical (14): 12 confirmed already fixed in current code/live database; 2 notification-dispatcher Criticals narrowed further today (record check, stored record wins over request values) with a stated residual.
- DEF-E4-73 (Medium, Fixed - Verification Pending): change 0074 closes `application_licensing_readiness` and `_assert_review_action` to client roles; internal callers unchanged.
- DEF-E4-76 (High, Fixed - Verification Pending): record checks added to sufficiency evaluation, complaint triage, fit-and-proper media screening, AI assessment, scheduled reports; supervisor level at account creation needs grant authority.
- DEF-E4-77 (High, Fixed - Verification Pending): notification dispatcher refuses events about records the caller cannot read; sector/category filters must be identifiers; stored applicant/sector/institution win over request values.
- DEF-E4-78 (Medium, Fixed - Verification Pending): test emails only to the sender's own account address; recipient addresses removed from logs; registration links use the configured site address.
- DEF-E4-79 (Medium, Fixed - Verification Pending): connection test refuses internal/private destinations (`_shared/safeDestination.ts`).
- DEF-E4-80 (Medium, Fixed): closure memorandum printout escapes record text (guard test).
- Lint entries from change 0073 removed (no baseline change).
- Signed-out, publishable-key and forged-token calls refused (401/400) on 12 redeployed functions: `ev-e4-33/signed-out-refusals.txt`. No signed-in or browser verification (no QA session). No email sent.
- Pending approval: package v13 P11, P12 (need a decision), v12 W-DYN/W-CFG, S7, item E. Feature-change decisions listed in v13 section C.
- **Package v13 P01-P10 applied (change 0075, owner approved "Apply all ten")**: in-change tests rolled back; refusal and allowed cases exercised for P01, P02, P03, P04, P06, P07, P10; P05 (clients have no write right on the table), P08 (no filed return exists) and P09 (only Super Administrators hold the propose permission) are read-back only. Row counts unchanged after. All ten Fixed - Verification Pending.
- **Deep scan completed** (taken before change 0075; saved as `results/ev-e4-33/deep-scan-2026-12-04-complete.json`): code 4 Critical / 47 Warning (was 14 / 70); database 0 Critical / 38 Warning / 29 info; dependencies and connectors clear. Criticals: (1) notification event recipient override - live code strips caller-chosen recipient/wording for signed-in callers, Fixed - Verification Pending; (2) screening provider "verified" flag - live trigger `trg_integration_connections_protect_verified` present, Fixed - Verification Pending; (3) duplicate decisions by view-only - live routines use `complaint_duplicate_decision_allowed` (triage + scope), Fixed - Verification Pending; (4) NEW DEF-E4-76 screening data sent to a settings-chosen address - outbound provider requests now pass the shared destination guard (https only, no internal/private addresses), deployed to `fp-screening-run` and `integration-retry-worker`; residual: a settings editor can still name any public https provider address (owner decision: allow-list or second approver). 15 of the 47 Warnings are the P01-P10 findings closed by change 0075 after the scan.
- Full regression after the security batch: 261 files / 2,255 tests passed; build clean; lint baseline overage (1 entry in `create-web-user`) fixed.
- Certification totals unchanged: **85 PASS / 33 Partial / 7 Blocked / 220 Not tested / 24 Frozen** (369).

### 2026-12-04 security closure round 2 (EV-E4-34)
- **DEF-E4-76 Fixed - Verification Pending**: change 0076 - each connection has an approved host; a different host is held as pending until a Super Administrator other than the proposer approves; backend refuses unapproved, non-https and private addresses; Settings shows pending changes with Approve / Reject. In-change tests (rolled back), 14 connector tests, 5 screen-rule tests pass. 15 existing connections unchanged.
- **Authorization tests (change 0077, verification only, rolled back)**: P05, P08, P09 refusal and allowed cases now exercised; screening provider verified flag refused for settings editor and Super Administrator, allowed for trusted backend; duplicate decision refused for view-only on confirm, dismiss and direct write, allowed for authorised decision-maker.
- **Change 0078**: duplicate scoring settings, party kinds and two supervisory policy reference lists no longer readable by every signed-in account (institution user reads 0 rows, staff unchanged); configuration engine can never register security tables. W-DYN routines assessed: permission-checked, registry-validated, identifiers quoted, values bound, registry not client-writable - contained, not rewritten; scanner still lists them as Warnings.
- **Functions**: acknowledgement is created/updated only for the applicant or staff with edit/workflow-action (readers get it read-only); AI assessment start needs edit or workflow-action (view and legacy internal-role fallback removed). Signed-out calls refused (401).
- **Not exercised live**: caller-chosen email recipient on the event dispatcher (needs a signed-in QA token; unit test only).
- **Quick database scan after changes**: 0 Critical / 34 Warning / 29 info (was 38 Warnings).
- **Not done**: S7, item E, P11, P12 (final package v14); registration code session binding, set-password link, files through checked function; signed-in browser verification (no QA session); fresh deep scan (must start after this round is saved).
- Totals unchanged: 85 PASS / 33 Partial / 7 Blocked / 220 Not tested / 24 Frozen.

### 2026-12-04 - P0 New Application overwrote an existing draft (DEF-E4-81..84, EV-E4-37)
- **DEF-E4-81** (P0, Fixed - Verification Pending): `create_application_draft` handed back any open application of the same registration, whatever its sector; the screen then applied the new sector to it. Change 0085: a pre-licence request always inserts a new application; only a repeat of the same one-time request token returns the same record.
- **DEF-E4-82** (P0, Fixed - Verification Pending): a form save replaced the whole stored record (classification, all answers, wizard details). Change 0085: `application_draft_save` merges, keeps other forms' answers/versions/archived answers, and never changes classification or regulator of a classified application. Screen sends only the active form.
- **DEF-E4-83** (High, Fixed - Verification Pending): the wizard kept the previous application's ID when "New Application" was clicked while it was open (same screen instance). The wizard is now rebuilt when the address stops naming its application.
- **DEF-E4-84** (High, Fixed - Verification Pending): a refused classification (e.g. inactive sector) was swallowed and the wizard continued. It now stops with the reason. Open observation: inactive sectors ("Commercial Bank") are still offered in the selection list.
- **EV-E4-37**: change 0086 (rolled back, QA identity qa-e3-reg1): A and B in different sectors get different IDs and reference numbers; repeat token returns A; saving B leaves A byte-identical; a save cannot change A's sector or drop its answers; separate requests never merge; each keeps its registration link; submitted A refuses edits while B stays editable. Read-back after: 60 applications, checksum `8da414cfe8b854bc6b85ebd825e54a03` unchanged, reference counter back at 2023, grants unchanged. Pre/post routine bodies in `e4-b2/sql/p0-*`.
- **Historical check**: APP-2026-002015 overwritten today (answers of form d75f6f3b removed from the record, still in the audit entry of 11:00:33; classification/licence text/form list inconsistent). APP-2026-002022 and APP-2026-001929 had classification changes without lost answers. Not modified; recovery needs separate approval.
- **Not verified**: browser pass of the seven scenarios (no QA applicant session); published site still runs the old screen until publish. Totals unchanged: 85 PASS / 33 Partial / 7 Blocked / 220 Not tested / 24 Frozen.

### 9 Dec 2026 - Verification run requested (EV-E4-38)

- Step 0 done: preview commit 108541c52, build OK 05:53 UTC; workbook, tracker and regenerated inventory agree by test ID (260 open).
- Named QA applicant session (qa-s12-probe-1) refused: workspace admin/owner only. Blocks the whole licensing journey (T04-*, T08-*, applicant/reviewer/approver/Finance roles) and every other signed-in case. Owner action: a workspace admin or owner sends the run request, or the QA account is signed in to the preview for the agent to use.
- Further prerequisites read (no change made): qa-e4 officer/analyst/supervisor/approver have no regulator placement and have never signed in; no QA Finance verifier identified.
- Review-page, offline-payment and declaration fixes of 8-9 Dec stay Fixed - Verification Pending. PayPal: QA simulation not run / Sandbox not run (no credentials) / Live not ready.
- Cases executed 0, passed 0. Totals unchanged: **85 PASS / 33 Partial / 7 Blocked / 220 Not tested / 24 Frozen** (369). Journeys 0/26.

## 9 Dec 2026 (06:30 UTC) - QA access under standing approval (EV-E4-39)
- Standing approval recorded: agent manages synthetic QA accounts, credentials and minimum QA-B1 roles; applicant, reviewer, approver and Finance verifier separate.
- Personas chosen: applicant qa-s12-probe-1 (probe-2 second user), reviewer qa-e4-officer, approver qa-e4-approver, Finance verifier qa-s12-employee-2 (to be given the smallest payment-verification role under QA-B1), QA administrator qa-e4-admin.
- Named QA session (qa-e4-admin) REFUSED by the platform: workspace admin/owner only. Short-lived generic test user not used (removed at turn end, not QA-registered, would need direct role writes).
- QA access changes: none made, none to remove.
- Cases executed: none. Totals unchanged: 85 / 33 / 7 / 220 / 24 = 369; journeys 0/26.
- Owner action: a workspace admin or owner sends the run request, or signs in to the preview as qa-e4-admin and says so.

### 9 Dec 2026, 08:16 UTC - EV-E4-39 resumed with the signed-in QA administrator tab
- QA administrator tab confirmed visible and usable. On screen it lists only its own account and no web users: it has no regulator placement, so it has no reach over any other QA account (strict scope). Named QA applicant session refused again by the platform.
- No QA access change made, no case executed, no status changed. Totals: 85 PASS / 33 Partial / 7 Blocked / 220 Not tested / 24 Frozen (369). Journeys 0/26. Workbook unchanged (no case run).
- Required: (1) workspace admin/owner sends the run message; (2) a Super Administrator places qa-e4-officer, qa-e4-approver, qa-s12-employee-2 under QA-B1 Regulator. Evidence: `.lovable/reviews/e4-b2/results/ev-e4-39/README.md`.

### 9 Dec 2026, 08:32 UTC onward - EV-E4-39 isolated run, Batch 0 (environment and setup)
- Environment: draft "QA Certification EV-E4-39", its own test database (0 applications, no real users), all 90 database changes applied. Evidence: `.lovable/reviews/e4-b2/results/ev-e4-39-isolated/README.md`.
- Built through admin screens: QA regulator, sector, sub-sector, category, application form (three-year table + file field), XCD 750 fee, two-step approval workflow (published). Six separate QA accounts; direct statements recorded in the evidence folder.
- Defects found (not fixed in the draft): D-ISO-02 Save Roles fails on Employee Management; D-ISO-03 "Verify payments" cannot be given to any role; D-ISO-01 no way to choose the working regulator.
- Journey: stopped at the first step. A new application requires an approved registration; the public registration, its emailed code and a registration workflow for the QA regulator are still to be set up in the draft.
- Cases executed: none. No status changed. Totals: 85 PASS / 33 Partial / 7 Blocked / 220 Not tested / 24 Frozen (369). Journeys 0/26. Workbook unchanged.
- Supporting evidence only (isolated environment): F01-04/05 workflow create and publish worked here; F01-03 form save and publish; F08 fee create.

### 9 Dec 2026, 08:55-09:20 UTC - EV-E4-39 isolated run, Batch 1 (licensing journey)
- Environment: draft "QA Certification EV-E4-39", its own test database. Evidence: `.lovable/reviews/e4-b2/results/ev-e4-39-isolated/batch-1-licensing-journey.md`.
- Run in the browser end to end with six separate QA people: registration (captured code, no email) -> draft isolation -> three-year projections rule -> review declaration -> offline payment EC$ 750.00 (XCD) -> submission and lock -> RFI raised, answered, closed -> final approval refused before Finance verification -> Finance verification -> final approval -> licence LIC-2026-000001 visible to the applicant.
- Passed here: draft isolation, projections rule, offline payment (one payment on double-click, dialog closes, XCD amounts, Pay Online unavailable), submission lock and no second submission, RFI, Finance gate, licence issue. Not reliable: review declaration saved only 1 time in 3 (D-ISO-05) - the 8-9 Dec declaration fix stays Fixed - Verification Pending / defect open.
- New defects (not fixed in the draft): D-ISO-05 declaration not saved; D-ISO-08 no screen for the fee / fit-and-proper declaration that final approval needs; D-ISO-09 Finance officer with only "Verify payments" sees no payments (= DEF-E3-82); D-ISO-06/07 RFI background errors; D-ISO-10 two licence notices fail on missing values; D-ISO-04/11/12 display.
- Status changes (isolated environment, own test database): **T04-02-B Not tested -> PASS**, **T04-04-C Not tested -> PASS**. Supporting evidence only: T04-01-C, T04-05-A, T08-02-A/B/C, T02-01-C.
- Totals: **87 PASS / 33 Partial / 7 Blocked / 218 Not tested / 24 Frozen** (369). Journeys 0/26 (J04 stays Partial).

### 9 Dec 2026, 09:25-09:40 UTC - EV-E4-39 isolated run, Batch A (Partial + Blocked)
- Evidence: `.lovable/reviews/e4-b2/results/ev-e4-39-isolated/batch-a-partial-blocked.md`.
- **T08-02-B Partial -> PASS** (isolated draft, own test database): every payment change attempt by the wrong person or in the wrong state refused; record unchanged.
- T03-01-B stays Partial: the refusals that were missing (signed-in non-officer, wrong role, already decided) are now evidenced in the isolated draft.
- 38 other Partial/Blocked cases not run: they continue records that exist only in the shared environment or wait on unfixed defects (listed in the evidence note).
- Totals: **88 PASS / 32 Partial / 7 Blocked / 218 Not tested / 24 Frozen** (369). Journeys 0/26. Batches B-G not started.

### 9 Dec 2026, 09:40-09:55 UTC - EV-E4-39 isolated run: declaration fix, T04-04-C and T08-02-B rechecks
- Evidence: `.lovable/reviews/e4-b2/results/ev-e4-39-isolated/declaration-fix-and-rechecks.md`.
- Review declaration (D-ISO-05): cause confirmed in the browser before the code change - the automatic step save wrote back an older copy of the draft and overwrote a fresh acceptance (lost 3 of 3 after an answer change). Fixed in the draft (commit `674e23d84`); after the fix remembered 5 of 5 rounds, 3 of 3 after answer changes, in a fresh sign-in, before and after offline payment; a changed answer after payment still requires a fresh declaration. Post-licence forms: same fix applied, browser verification pending (no post-licence fixture yet).
- **T04-04-C PASS -> Partial**: gate, persistence and audit criteria met, but the run needed two direct database statements, so "no manual DB intervention" is not met (D-ISO-08, D-ISO-09).
- T08-02-B stays PASS: receipt-specific refusals run and met; evidence added.
- Proposed database and security changes prepared once with rollbacks, not applied: `.lovable/reviews/e4-b2/results/ev-e4-39-isolated/proposed-changes/` (P1 Save Roles, P2 Verify payments on the role screen, P3 Finance reads payments, P4 licensing prerequisite settings).
- Totals: **87 PASS / 33 Partial / 7 Blocked / 218 Not tested / 24 Frozen** (369). Journeys 0/26.

### 9 Dec 2026, 09:55-10:25 UTC - EV-E4-39 isolated run, Batch B (partial)
- Evidence: `.lovable/reviews/e4-b2/results/ev-e4-39-isolated/batch-b.md`. Environment: isolated draft, own test database; no email sent.
- **T01-01-B Not tested -> PASS** (isolated draft): duplicate and empty taxonomy entries refused on screen and by server rules; wrong actors refused; changes in the configuration change history.
- **T01-06-B Not tested -> Partial**: fee screen refusals and wrong-actor refusals met; duplicate-fee rule is screen-only (D-ISO-17); calendar not run.
- Fixtures through the screens: institution Primary User (forced password change on first sign-in), post-licence service and published post-licence form.
- New defects: D-ISO-13 service created on screen has no lifecycle stage (post-licence request refused); D-ISO-14 that refusal is silent; D-ISO-15 licence is held under the applicant's id, not the institution's, so the Primary User cannot file a post-licence request; D-ISO-16 background refusal on form publish; D-ISO-17; D-ISO-18 applicant listed as "Primary" on Web Users.
- J04 stays Partial; remaining criteria recorded in the evidence note. Rejection attempted: the QA workflow offers Approve only at Final Decision.
- Not run: 39 other Batch B cases; Batches C-G not started. T19-06/07/08 need a shared or production-like environment.
- Totals: **88 PASS / 34 Partial / 7 Blocked / 216 Not tested / 24 Frozen** (369). Journeys 0/26. Next runnable case: T01-03-B.

## EV-E4-39 isolated run - 9 Dec 2026, continued (no status change)

Totals unchanged: 88 PASS / 34 Partial / 7 Blocked / 216 Not tested / 24 Frozen (369), journeys 0/26.
- Working regulator chooser added to configuration screens and verified in the browser; server refusal outstanding (D-ISO-19, P5). Evidence `results/ev-e4-39-isolated/working-regulator-and-post-licence.md`.
- Post-licence: D-ISO-13 and D-ISO-14 fixed in the draft and verified; D-ISO-15 traced (`licence-ownership-links.md`), P6 prepared, not applied.
- T04-06-A/B (rejection, withdrawal) and T01-03-B run as supporting evidence only; new defects D-ISO-20, D-ISO-21, D-ISO-22. Evidence `results/ev-e4-39-isolated/batch-b-continued.md`.
- Next runnable case: T01-05-B.


## Modules 06 and 07 Partial cases - 21 Dec 2026, 06:27-06:40 UTC (no status change)

Session: requester's own account only (pre-licence applicant, no staff role, not a registered QA identity). Selecting a QA account was refused again (workspace owner/admin only). No record created or changed; no email, no payment.

- **DEF-E3-74 fixed and retested on the live backend (change 0132).** Reproduced first: a signed-in caller with no licensing right calling the licence step on LIC-2026-000168 received `INVALID_FROM_STATE` (400) for BEGIN_SUSPENSION, SUSPEND, REINSTATE, BEGIN_REINSTATEMENT, START_RENEWAL and APPROVE_RENEWAL. After the change the same six calls return 403 `permission denied: license_management.<right>`; signed-out stays 401. Licence re-read unchanged (active, last updated 2026-12-01 08:53). Rule test `src/test/licenceStepAuthorityFirst.test.ts` (3) plus 24 existing licence lifecycle tests pass. The corrective-action step named in the same defect already checks authority first (read of the live function); not changed.
- T06-06-B stays **Partial**: authority-first refusal now demonstrated for a no-role caller; the analyst persona and a refusal audit entry were not checked (no QA session; a refused step writes no audit row).
- T06-08-C stays **Partial**: read-only reconciliation of LAP-2026-00001 - status determined, outcome dismissed with rationale, decision link 67d8dfea set, audit rows lodge / acknowledge / determine by two different officers. No notification was queued for the determination. Reload and second sign-in not possible.
- T06-06-A stays **Partial**: read-only - suspension and reinstatement audit trail complete, every step by one officer (DEF-E3-70, owner decision); no notice queued for the institution on suspension or reinstatement; a future effective date is recorded but the status changes immediately (DEF-E3-71, still present in the live function).
- T06-01-A stays **Partial**: the only QA-B1 service is inactive with no lifecycle stage or fee; needs set-up plus Primary User, officer, approver and Finance sessions.
- T07-03-A / C stay **Partial**: UAR-2026-7254A7BA is WITHDRAWN with no reviewer or decider; needs staff sessions. T07-03-B and T07-07-B: only the held S16 portion remains. T07-05-A: no obligation exists for the QA institution.
- Totals unchanged: 88 PASS / 36 Partial / 7 Blocked / 214 Not tested / 24 Frozen (369).

## 2026-12-21 (run 2) - Modules 06-07 Partial cases with the supplied certification accounts

Sign-in: the owner supplied the certification account list; the accounts sign in on the normal sign-in page with the shared certification password held as a project secret. All accounts used are in the QA identity register (no email sent; 0 notifications queued by this run). Accounts used: licensee_primary_user, licensee_secondary_user, licensing_officer, licensing_supervisor, read_only, returns_officer. Institution used for portal-user requests: Coral Harbour Bank Limited (CV2-E02, certification institution of the supplied Primary User - not QA-B1). QA licence LIC-2026-000168 unchanged (last update still 2026-12-01 08:53).

- **T06-06-B -> PASS.** Read Only officer on LIC-2026-000168 sees "No lifecycle actions are available to you"; Read Only and Returns Officer are refused 403 `permission denied: license_management.manage_license_actions` for begin suspension, suspend, begin reinstatement and reinstate (authority refused before state, DEF-E3-74 retest passed). Authorised supervisor: reinstate / suspend on an active licence refused `INVALID_FROM_STATE`; begin suspension without a source refused `FIELD_REQUIRED`; the five valid actions are offered. No change to the licence. A refused step writes no audit row (by design).
- **T06-08-C stays Partial (one gap left).** LAP-2026-00001 shows status determined, outcome dismissed with rationale and its link to decision LD-2026-000026 for licensing supervisor, licensing officer and Read Only, before and after reload, in separate sessions; no Determine button is offered again. Still missing: no notice is produced for the determination (not built - owner decision).
- **T07-03-C -> PASS.** UAR-2026-5F235663 (add user) submitted by the Primary User with a letter, persisted after reload, appeared on the staff queue, reviewed by the licensing officer, decided by the licensing supervisor in separate sessions; Decided tab, officer's new session and the Primary User's screen all show the same outcome and decision note; event trail SUBMITTED > REVIEWED_APPROVE > APPROVED_PENDING_PROVISIONING with the three actors.
- **T07-03-A stays Partial (one gap left).** Review and independent decision verified: review without notes refused; the reviewing officer is not offered the decision and the server refuses it (403 maker-checker); a second decision is refused; the institution user is refused (403). Role-change requests UAR-2026-7E3F4FD8 (Preparer to Filing User) and UAR-2026-FE5D7D20 (back to Preparer) were approved end to end and the membership role changed and was restored. Still missing: for a person with no account the request ends at "Approved - account to be created"; the account is created separately in Web Users, the request is never closed and the approved role is not carried over (new DEF-E3-86, owner decision). No account was created.
- **T07-05-A stays Partial.** Primary User of Coral Harbour sees 3 active obligations, 11 overdue, the obligations calendar with Open on every period and New Return. No individual (Fit & Proper) assessment request exists for the institution, and nothing was filed.
- **T06-01-A, T06-06-A: not run.** Renewal needs an active QA-B1 renewal service with a fee and a Primary User for the QA institution; CV2-E02 is outside its renewal window. Suspension still waits on DEF-E3-70 / DEF-E3-71 and the institution notices.
- **T07-03-B, T07-07-B: held** (S16 portion).
- **New DEF-E3-87 - fixed.** Institution users saw the word "Entity" instead of their institution's name in the selector on Returns, New Return and My Institution (12 institutions indistinguishable). The name is now read from the member-only institution profile when the register name is not readable. Browser retest passed for Primary and Secondary user; rule test `institutionName.test.ts`.
- Observations, not changed: no notice is queued for an access-request decision; staff Web Users tab for Coral Harbour shows "No active Primary User" although an approved Primary Representative membership exists (certification data created without the access record).
- Totals after this run: 90 PASS of 369 (06: 8 PASS / 3 Partial; 07: 9 PASS / 4 Partial).

## 2026-12-21 (run 3) - remaining Partial cases, Modules 06-07

Same certification accounts; 0 notifications queued by this run.

- **T07-05-A -> PASS.** Primary User of Coral Harbour: obligations calendar lists every period with Open; Open on PRUD_CAP_Q 2026-Q3 (overdue) opened the filing workspace FIL-2026-000009-adc9 (Draft; Validate, Review & submit, Upload evidence, Request extension). Information Requests shows 1 outstanding request with its answer boxes; Key persons "Appoint / change key person" opens the request with Director Appointment and its form selected. Note: there is no separate institution-side list of Fit & Proper assessment requests; the key-person request is the route. The draft filing was left unsubmitted.
- **T06-06-A stays Partial (owner decisions only).** Re-run on LIC-2026-000168 with two people: licensing officer opened the suspension review (LM-2026-000155), issued the notice, recorded a representation, closed the period and concluded the evidence review; the licensing supervisor suspended. Officer opened reinstatement (LM-2026-000156) and completed verification; the supervisor reinstated. Licence Active again; history names each person per step. Signed-out public register: the licence list shows active licences only (the suspended licence was not listed) and the QA institution is not published, so its public page says so in both states. Still open: DEF-E3-70 (system does not require the second person), DEF-E3-71, no institution notice.
- **T06-01-A stays Partial (set-up needed).** "Renew" is offered to the Primary User of Coral Harbour but stops at "No form configured"; no published renewal form or fee exists for Commercial Bank, and QA-B1 has no active renewal service. Owner asked where set-up may be done.
- **T06-08-C, T07-03-A:** unchanged, waiting on the notices and DEF-E3-86 decisions. **T07-03-B, T07-07-B:** S16 approval asked.
- **New DEF-E3-88 - fixed.** Typing text into the optional "Correspondence thread" box of a licence action showed a raw database message; a plain message is now shown. Screen retest not done (unit of wording only).
- Data note: on LM-2026-000155 the "Submitted by (name)" of the representation holds the notice subject text (test entry error).
- Totals after this run: 91 PASS of 369 (06: 8 PASS / 3 Partial; 07: 10 PASS / 3 Partial).
- Owner decision 2026-12-21 07:10 UTC: one authorised officer may perform every suspension and reinstatement step. DEF-E3-70 closed as accepted behaviour. T06-06-A remaining gaps: DEF-E3-71 and the institution notice.
- Owner decisions 2026-12-21 07:10-07:11 UTC: future-dated suspension keeps the licence Active until the date (DEF-E3-71 to build); institution notices in-app and email for suspension, reinstatement, appeal determination and portal-user request decision; account creation completes an approved add-user request with the requested role (DEF-E3-86 to build); S16 ended / expired / future-dated access tests approved on certification institutions only.

## 2026-12-21 (run 4) - owner decisions built and retested, Modules 06-07

Accounts: same certification accounts; every notice raised was held from email (test origin). Changes 0133, 0134, 0135; `create-web-user` redeployed.

- **DEF-E3-86 fixed, T07-03-A -> PASS.** Creating the account for Marcia Baptiste in Web Users (test Super Admin) completed UAR-2026-5F235663: status Approved, role applied Viewer (not the default Filing User), history line ACCOUNT_CREATED; Primary User sees the new member as Viewer and the request as Approved. Setup email withheld (test address). Rule test `pendingAccessRequest.test.ts`.
- **Institution notices built.** Portal-user request decided: UAR-2026-679C70B3 and UAR-2026-9CBABF92 (role change there and back) each produced an in-app notice to the Primary User. Suspension scheduled, suspension in effect and reinstatement each produced an in-app notice to the QA institution's Primary User. Appeal determination: notice queued for LAP-2026-00002.
- **DEF-E3-71 fixed, T06-06-A -> PASS.** LIC-2026-000168: officer ran the review (LM-2026-000157), supervisor suspended with effective date 2026-12-22 - licence stayed Active with "Suspension takes effect on 2026-12-22"; decision LD-2026-000031 recorded active > suspended. The date was then moved to today on this test licence and the daily step run for it: licence Suspended, history line suspension_took_effect, notice sent in-app. Reinstated through the normal steps (LD-2026-000032); licence Active, no plan left. DEF-E3-70 closed by owner decision. Public register: suspended licences are not on the active-licence list; the QA institution is unpublished. Rule test `futureDatedSuspension.test.ts` (8).
- **T06-08-C -> PASS.** LAP-2026-00002 lodged and acknowledged by the officer against LD-2026-000031, determined (dismissed) by the supervisor; after reload it shows determined, outcome, reasons and the linked decision; determination notice queued.
- **S16 tests run (T07-03-B, T07-07-B stay Partial).** Ended access (governed removal UAR-2026-A83C33C6) and access starting tomorrow were both refused for the institution profile (403), obligations calendar, access requests and filings. Membership restored to its original dates. Two faults found: (1) fixed - the institution selector listed access that had not started yet; (2) NOT fixed, needs owner approval - finding S17: institution roles pass staff-only checks, so the returns summary and other members' rows of any institution were readable (`.lovable/reviews/security/external-role-cross-institution-reads-2026-12-21.md`).
- **T06-01-A not run.** Set-up under QA-B1 (service, form, fee, workflow, Primary User sign-in) still to do.
- Data left by this run: Marcia Baptiste (marcia.baptiste@qa.olras.invalid) is a Viewer of Coral Harbour; draft filing FIL-2026-000009-adc9; appeals LAP-2026-00002; matters LM-2026-000155 to 000158.
- Totals after this run: 94 PASS of 369 (06: 10 PASS / 1 Partial; 07: 11 PASS / 2 Partial).

## 2026-12-21 07:38–07:42 UTC — S17 item 1 approved, fixed and retested

- Owner approved only prepared item 1. Applied 0136: `returns_require` requires internal standing plus permission; membership read/manage policies require internal standing for the staff branches, preserving own-row read and self-change protection. No role grants, membership rows, settled records or notification settings changed.
- Browser sign-ins: supplied certification Primary User, Secondary User, Returns Officer. Primary/Secondary own Coral Harbour summary 200; each sees one own membership and zero other-member rows by direct table read. Never-member QA-E3 summary 403, zero member rows for both. Secondary revoked institution summary 403 and zero other-member rows (own historical rows remain readable by design). No access dates changed this run.
- Real screens: Primary and Secondary selected Coral Harbour in Returns; Primary opened My Institution → Authorised users and saw Marcia Baptiste; Returns Officer opened CV2-E02-2025-Q4 and Compare → Submission & declaration. Own-institution member visibility via `entity_self_profile` remains intact.
- Code/read inventory: both returns summary overloads inspected (single institution uses membership capability then staff fallback; array overload is security-invoker over RLS-scoped workflow view); My Institution uses membership-gated `entity_self_profile`; membership administration reads the protected table through `useMemberships`; filing comparison calls the shared staff guard. All existing `returns_require` callers inspected at their guard call: config/legacy tools, review/decisions/RFI, staff scope, comparison and overdue sweep inherit the new rule; trusted signed-out sweep branch remains unchanged. No jobs or settings changed.
- Wider S17 item 2 remains unchanged and unverified, awaiting separate approval: permission-only rules outside these approved three definitions. No claim of complete cross-app security clearance.
- Regression: 10 tests pass (3 S17 contract, 4 current-membership, 3 institution-name). Build OK. No record-changing browser actions; no emails sent by this run.
- T07-03-B and T07-07-B remain Partial pending fresh full S16 expired/future-date boundary checks. T06-01-A renewal set-up and end-to-end run remain outstanding. Totals remain 94 PASS of 369; no unsupported case upgrades.

## 2026-12-21 (run 5) - last three Partial cases, Modules 06-07

Accounts: QA institution Primary User (qa-e3-primary, sign-in reset from Web Users, forced password change completed), Licensing Officer, Licensing Supervisor, Super Admin acting as Finance. All browser journeys; API used only for one refusal check. No email left the system (test origin). Changes 0137, 0138; `perform-workflow-action` redeployed.

- **T07-03-B, T07-07-B -> PASS.** S16 date boundaries re-run on the Secondary User's Coral Harbour access: expired (ended yesterday) and future-dated (starts tomorrow) were both refused on institution profile (403), returns summary (403), obligations calendar (0 rows), new-return options (0), filing detail and validate (403), access requests and filings (0 rows), and the institution was absent from the Returns and My Institution selectors. Original dates restored and normal access confirmed (25 calendar rows, draft filing readable). Ended access was covered in the S17 run.
- **T06-01-A -> PASS (QA-B1).** Run 1 APP-2026-002053, run 2 APP-2026-002054 on LIC-2026-000168: Primary User started "QA-B1 Licence Renewal", blank mandatory answers refused, form completed, declaration and policy consent accepted, fee XCD 25.00 shown, offline payment with proof recorded, request submitted; Finance verified the payment and the invoice was issued; officer approved step 1; supervisor approved step 2. Licence valid until moved 2028-11-30 -> 2029-11-30 (run 1) -> 2030-11-30 (run 2), terms 3 and 4 created, renewal ledger APPLIED by the supervisor, licence history shows Start/Approve Renewal against the request, in-app "Request Approved" notice to the Primary User. Institution user sees Valid Until 2030-11-30 on the licence page. Run 2 was clean end to end after the fixes below.
- **Set-up created under QA-B1 only (owner approval):** service "QA-B1 Licence Renewal" (renewal stage), form "QA-B1 Licence Renewal Form" V1.0 (two mandatory answers), fee "QA-B1 Licence Renewal Fee" XCD 25 (Renewal Fee), two-step workflow "QA-B1 Licence Renewal Approval" (Licensing Officer, then Licensing Supervisor) published v1.
- **DEF-E3-89 - open, owner question asked.** Final approval of any post-licence request is refused ("forms documents: No form/document requirements are bound") because such requests never register their completed forms; no post-licence request had ever been approved. QA-only rule added for the QA-B1 renewal service so the test could finish; every other service is still refused.
- **DEF-E3-90 - fixed (0137).** The approved renewal could not update the licence: the final approval runs on the server connection and the licence step refused it as FORBIDDEN. The licence step now runs as the verified approver inside the governed final approval only; all licence authority checks still apply to that approver. Undo file saved. Retested in run 2.
- **DEF-E3-91 - fixed (0138, function, screen).** Approving a renewal ran and queued "issue licence" set-up, so the approver saw "The license has been generated / License not found for approved application" and two background tasks retried. Post-licence approvals now skip licence issue, queue nothing, and the approver sees "Request Approved - The licence record has been updated." Four mistaken tasks on the two test requests removed. Message and skipped licence issue retested in run 2; the queue change (0138) was applied after run 2 and is not yet exercised by a live approval.
- **DEF-E3-92 - open, owner question asked.** 11 licences issued through an application (Emerald Isle included) record the applicant account as holder instead of the institution, so every renewal or post-licence request for them is refused ("This licence is not recorded under your institution"). Only LIC-2026-000168 corrected for the test (previous holder d608b1e1-..., reversible). Note: some screens read the holder as a user (dashboard "Active licences", licence page ownership), so the wider correction needs those reviewed.
- **DEF-E3-93 - fixed.** The application page asked for the declaration again at Review & Submit after it was accepted and paid. It now shows it as accepted with its date; the same rule was applied to the application forms page and the wizard's inline review. Retested (run 1 and 2).
- **DEF-E3-94 - fixed (screen).** Submit Application was clickable before the renewal fee was paid, because the screen's own fee list missed the renewal fee. The button now follows the fee the server reports. Checked on APP-2026-002055: button disabled before payment; the server refused a direct unpaid submission (PAYMENT_NOT_ELIGIBLE). That request was then cancelled by the Primary User.
- **DEF-E3-95 - changed, not exercised.** Form Management "Delete" failed for every form (not allowed to clear a locked returns table). An unused form can now be deleted; a form still in use is refused with a plain message. Not re-run in the browser.
- **Open, not fixed:** DEF-E3-96 a workflow created from a saved template gets no step actions (added by hand here). DEF-E3-97 wording for post-licence requests: list shows "Not yet licensed" / "Licence being issued", staff header shows stage Authorisation / "Complete licence issuance handoff"; institution dashboard shows "Active licences 0". DEF-E3-98 other post-licence kinds that change institution details (address, directors, ownership) would meet the same "no signed-in user" refusal at final approval; left alone because the fix decides which permissions the final approver needs - owner decision.
- Data left by this run: the QA-B1 set-up above; APP-2026-002053 and APP-2026-002054 approved, APP-2026-002055 cancelled; two verified test payments of XCD 25 (no real money); LIC-2026-000168 valid until 2030-11-30 with holder set to the institution; QA rule row for the forms check on the QA-B1 renewal service; Primary User qa-e3-primary now uses the shared certification password.
- Regression: 30 tests pass across 6 files (6 new contract cases in `governedApprovalActsAsApprover.test.ts`). Build OK.
- Totals after this run: 97 PASS of 369 (06: 11 PASS / 0 Partial; 07: 13 PASS / 0 Partial).

## 2026-12-21 (run 5, owner answers) - DEF-E3-92 closed, DEF-E3-89 decided

- **DEF-E3-89 - owner decision: QA test service only.** No change; every post-licence service other than the QA-B1 renewal test service is still refused at final approval.
- **DEF-E3-92 - fixed (0139 + data correction, owner approved "fix all licences").** New licences: when a licence issued from an approved application is linked to its institution, the institution is recorded as holder (only when the recorded holder is that application's applicant; never moves a licence an institution already holds; seeded and manually attached licences untouched). Existing licences: the earlier count of 11 was low - it missed two further Globex licences linked only through the licence register. 11 more corrected today, 12 with LIC-2026-000168: LIC-2026-000033, 034, 149, 163, 164, 165, 167, 169, 170, 171, 172. Previous holders are each licence's application applicant; undo file `.lovable/reviews/licensing/rollback-0139_licence_holder_is_the_institution.sql`.
- Verification (server eligibility rule, cancelled trials, no browser sign-in as those institutions): before the correction the Primary User of each institution was refused; after it the Primary Users of Emerald Isle (172), Rodney Bay (169), Soufriere Teachers (167), Globex (163, 164, 165), Arti K Applicant (170) and Manjeet Ray (171) are accepted. LIC-2026-000034 (Apex, expired) stays refused because it is expired; LIC-2026-000033 (surrendered) and LIC-2026-000149 (Global Transfer) have no Primary User yet. Issuance replay on the QA licence: institution recorded as holder; manual attach unchanged; institution-held licence not moved.
- Side effect to know: the applying (pre-licence) account is no longer treated as the institution through the licence. It can still open its licence through its application. This matches the standing rule that a pre-licence account is never promoted to licensee context by a linked licence. Global Transfer Solutions has no institution user at all, so it needs a Primary User created in Web Users before anyone can act for it.
- Left unchanged: 52 certification fixture licences of "Certification - Pre-Licensee" (same pattern, fixture data, no institution users; LIC-2026-000035 would lose its only reader).
- Regression: `licenceHolderIsInstitution.test.ts` 5 cases pass. Totals unchanged: 97 PASS of 369.

## 2026-12-21 — Modules 01–03 report follow-up (09:02–09:29 UTC)

- User asked to test Partial/Not tested cases in modules 01–03, fix defects and update the report in Files. Acceptance criteria unchanged; no fabricated PASS.
- **9 newly passed:** T01-02-A/B/C (services and eligibility), T01-03-B (form validation/wrong actors/delete in-use and unused), T01-05-B/C (workflow refusals and version/audit persistence), T01-06-A/B/C (fee/calendar configuration, refusals, calculated deadlines and persistence). T01-05-A now Partial: real workflow v2 and Reject branch exercised, but automatic escalation/all branches not. Module 01 now 14 PASS / 1 Partial / 3 Not tested; 02 remains 5 / 2 / 11; 03 remains 3 / 1 / 14. Total scope 22 PASS / 4 Partial / 28 Not tested =54. 32 outstanding; not certified.
- **Defects fixed:** D-ISO-17 fee blank name, negative amount and active scope/type duplicate enforced server-side (0140); D-ISO-23 blank workflow/step names (0140); non-terminal step zero SLA accepted by server (0142; terminal steps still zero, historical configs untouched); SLA calendar ignored working start/end/timezone (0141, existing case due_at untouched); DEF-E4-27 malformed registration body now plain INVALID_REQUEST (register-pre-licensee deployed, tested empty/non-JSON/null/array). Config writer gives plain invalid-value message, step editor keeps saved name with plain refusal. D-ISO-25 closed by evidence: edits/publishing in compliance_audit_logs (not config_change_log).
- **Data left:** service e12c3895-634c-4cf0-b775-eeb1becadb35 QA-B1 Registered Address Change (active, post_license); unassigned QA-B1 Business Calendar5f5634df-4d91-43f1-bb8c-88d330ac20aa, Mon-Fri9–17 America/St_Lucia with Christmas25Dec; workflow09478e3b-acda-4f0c-b51b-7450f6f83073 v2c5fbafaa-1f8c-4881-b66d-0846ed58a457, officer16h warning75% escalation4h to Licensing Supervisor, Reject action; APP2056f7692db1-1e9f-4a4f-809c-940f084f8957 rejected, test payment25XCD verified (no real payment), licence unchanged and outbox0. Unused check form created/deleted, stray holiday removed. Inactive duplicate fee1fcc1b2a-31ce-475f-8ce3-e64835d29b84 from negative test left retired (inactive duplicates allowed).
- **Module02/03 supporting checks, no PASS upgrades:** QA institution Primary opens My Institution and empty add-user request refused; Secondary not current member sees no institution. Read Only/Primary refused membership administration; entity detail and structure visible to scoped staff/read-only with no edit controls. Registration Read Only/Primary403; approved QA registration re-approve by registration officer and SuperAdmin409 INVALID_STATUS; signed-out401. Matching registration entry requires account sign-in. These do not complete all original case criteria.
- **Important limitation:** licensing_officer and licensing_supervisor QA identities each hold Super Admin as well as their named role; their actions prove the workflow functionality, not plain officer authority. No grants altered. Separate Read Only, Primary and Registration Officer used for negative checks.
- **Regression:** 12 tests pass in2 files; live negative command checks and deadline calculations pass. Workbook updated with evidence and outstanding work, no other-module statuses changed.
- **Untested:** policy governance (classification needed; AML frozen), remaining identity/registration/ownership/party/change flows, session reset/lockout/date boundaries, real escalation, full multi-role certification. No overall completion claim.

## Fit & Proper (Module 05) isolated draft run - 21 Dec 2026

Environment: isolated draft "Fit & Proper Isolated QA", own test database, invented QA-B1 records, no email sent (notices suppressed as QA addresses). **Main-environment results are unchanged by this section**; nothing here was run in the main environment, accepted or published.

| Case | Main environment (unchanged) | Isolated draft | Seen in the draft |
|---|---|---|---|
| T05-01-A | Partial | Pass | Single-role Fit & Proper Officer registered a person, found APP-QA-FP-0001 by reference and by applicant name, and linked the case (third person). |
| T05-01-B | PASS | Pass | Initiate disabled until a person is chosen; unknown reference refused; another regulator's officer finds no application ("No open applications found for your regulator"). |
| T05-01-C | Not tested | Pass | Supervisor signs in after the officer: application card, approval readiness and decision-gate notice list the linked people and agree. |
| T05-02-A | PASS | Pass | Declarations opened by link, 20 sections completed and submitted (four people). |
| T05-02-B | PASS | Pass | Wrong identity refused; submitted link shows Already Submitted; altered link refused. |
| T05-02-C | PASS | Pass | Officer sees the submitted declarations. |
| T05-03-A | Partial | Pass | Screening run, findings cleared with reason and attached extract, one confirmed adverse with court record. |
| T05-03-B | Not tested | Pass | Earlier Pass was wrong and was corrected to Fail. Retested on screen 2026-12-21: other-regulator officer sees none of the QA-B1 people on 7 Fit & Proper screens and "You do not have access to this assessment case" on a direct link; with an authorised second regulator the same officer sees both regulators' records; access ends when the authorisation is removed. |
| T05-03-C | Not tested | Pass | Supervisor signs in and reads the same evidence file and rationale. |
| T05-04-A | Blocked | Pass | Completed 2026-12-21 with single-role accounts: supervisor created a committee and used Assign on the case; member recused with reason; conditional vote with two proposed conditions; frozen decision (3 votes, 1 recused, 66.67%); determination adopted one condition and declined one with a reason; authorised override recorded with reason and shown on the case. |
| T05-04-B | PASS | Pass | Officer has no New Committee button and is refused creation and override; supervisor refused for another regulator; recused member cannot vote; conditional vote without conditions refused; recusal refused after voting and after the frozen decision; determination blocked until every proposed condition is addressed. |
| T05-04-C | Not tested | Pass | Determined cases read back with current determination, frozen tally, recusal and override reason; audit entries present for recusal, votes, decision and determinations. |
| T05-05-A | Not tested | Pass | Conditions added from the list and the profile, marked "Before licensing" or "Ongoing"; next reassessment set; cycle changed. |
| T05-05-B | Not tested | Pass | Officer cannot close a condition; waiver needs a reason; closing a condition that needs evidence is refused with a message; 0-month cycle refused. |
| T05-05-C | Not tested | Pass | Condition and status agree on the Conditions list, the profile and the institution page after reload and second sign-in. |
| T05-06-A | Not tested | Pass | Appointment ceased with reason; register shows Ceased and Not Fit separately; institution page lists only current appointments. |
| T05-06-B | Not tested | Pass | Committee member refused and has no Cease button; cessation without a reason refused. |
| T05-06-C | Not tested | Pass | Register, institution page and application card reconcile; application card, decision notice and final approval stay blocked while a before-licensing condition is open and clear once it is met or waived; an open ongoing condition does not block. |

Isolated draft: **18 Pass / 0 Partial / 0 Fail** of 18 (after the 2026-12-21 retests below). Workbook totals not changed (main-environment figures stand).

Fixed in the draft: DEF-E3-56; application-linked-person routine open to any signed-in user; application card "Not required" for a linked licence application; decision-gate notice ignoring linked people; register showing one "Active" label; birth and due dates shown in local long form; Conditions tab showing "none" while loading or failing; institution page refused to Fit & Proper staff; conditional vote missing; action buttons shown to accounts the server refuses (conditions, Cease, committee Assign).

Open, needs owner decision: (1) Fit & Proper routines check permission only, not regulator - another regulator's officer cleared a finding; (2) "Conditionally Fit" blocks licence approval readiness but not the Decision tab gate; (3) recusal; (4) a conditional vote counts against the approval percentage; (5) Fit & Proper Officer cannot search applications without application access; (6) committee creation limited to Executive Supervisor and Super Admin.

Not verified: main environment; the committee Assign button for the fourth case (assignment was made by the supervisor account through the server command after the screen click did not save before sign-out).

### Six owner decisions (2026-12-21) - isolated draft, parked before browser retest

Built and saved: regulator isolation (0146, 0147), Conditionally Fit licensing rule, recusal, conditional voting (0148), application search and committee creation (0149). Build OK; 22 related automated tests pass.
Not yet verified on screen: committee Assign button (T05-04-A), recusal, conditional vote with proposed conditions, determination adopt/decline step, licensing gates for Conditionally Fit, officer application search, supervisor committee creation.


### Six owner decisions - browser retest completed 2026-12-21 (isolated draft)

Accounts: two new single-role test sign-ins (Fit & Proper Officer, Fit & Proper Supervisor; QA-B1 only, `@qa.olras.invalid`), plus the existing committee members and other-regulator officer. The three `@mishainfotech.com` accounts are not in this draft and were not used. Invitation notice for the new officer answered `qa_suppressed`; all 36 queued notices are QA-origin.

| Item | Result | Evidence |
|---|---|---|
| 1 Supervisor committee creation and Assign | Pass after fix | Creation first failed (header's working regulator sent). Fixed; committee created for QA-B1, 4 members added, Assign used on case 61d20819. Other-regulator and non-staff members refused. |
| 2 Recusal, quorum, voting restrictions | Pass | Recusal with reason; recused member has no vote form and is refused by the server; quorum stays the configured 2; frozen record: 3 votes, 1 recused. |
| 3 Conditional vote, adopt/decline | Pass | Two proposed conditions; 66.67% favourable vs 60%; determination blocked until one adopted (before licensing) and one declined with reason. |
| 4 Conditionally Fit licensing gates | Pass | Card, notice and approval blocked with open before-licensing conditions (2, then 1); clear after satisfied/waived; ongoing condition does not block. |
| 5 Officer application search and linking | Pass after fix | Search matched reference only; now also applicant name, own regulators only. |
| 6 Regulator isolation / multi-regulator | Pass | See T05-03-B. |
| 7 Older committees with no regulator | Pass after fix | Were readable by all internal staff with member names; now only Super Admin and the committee's own active members. |
| 8 T05-04-A | Pass | See row above. |

Fixed in this round: committee creation used the header's working regulator (0151, `useFpCommitteeRegulator`); New Committee button shown to staff without the permission; search by applicant name (0150); unassigned-committee visibility (0150); conditions list lacked the Before licensing / Ongoing label.

Not verified / left as is: quorum-shortfall warning on screen (automated test only); committee Add Member list still offers people the server refuses; declaration invitations are readable only by the older base staff types, so a staff account without one cannot send the invitation notice; main environment not run.
### Fit & Proper closure before merge review - 2026-12-21 (isolated draft)

| Item | Result | Evidence |
|---|---|---|
| Declaration invitation access | Pass | Rule now = Fit & Proper view/edit permission + regulator coverage (0152). On screen, single-role Fit & Proper Officer with no older base staff type registered Cuthbert Emmanuel, initiated, requested declaration: notice answered 200 `qa_suppressed` (was 403), invitation saved PENDING / unsent, visible in Invitation Tracker. Other-regulator officer: tracker empty; rule check false for other-regulator officer and applicant; committee member read-only. |
| Add Member list | Pass | Senior Appointments Panel offered only Demo Administrator, Renee Charlemagne, Tessa Mondesir - existing members, the applicant and the other-regulator officer absent. Server check unchanged. |
| Actual final licence approval on screen | Deferred to main environment - owner decision 2026-12-21 | APP-QA-FP-0001 readiness: Fit & Proper PASS (3 required, 0 outstanding), coordination PASS; registration handoff missing; approval workflow, form requirements and fee declaration not configured for the test regulator; no workflow instance, fee assessment or payment exists. Direct status change refused (`WORKFLOW_FIELD_LOCKED`). Not bypassed. Run the final approval in the main environment using an existing complete application. |
| Regression | Pass | 7 Fit & Proper suites, 41 tests; build OK. |

Final-approval closure decision (2026-12-21): the owner chose **Defer to main environment**. This is a recorded verification limitation, not a failed Fit & Proper case and not a draft blocker; the 18-case isolated-draft result remains 18 Pass / 0 Partial / 0 Fail. Nothing was merged, published or deployed.

## Modules 02–03 run — 21 Dec 2026 09:43–10:25 UTC (shared service, QA-B1 scope, QA accounts)

**Owner decisions:** Primary User change switched back on (09:59 UTC, 0154). Institution roles limit returns only; any approved user may start licence requests (no change). Open question: limit institution users to their own institution's record (DEF-E3-105).

**Status changes (workbook v4):** Module 02 now 14 PASS / 4 Partial / 0 Not tested; Module 03 now 7 PASS / 5 Partial / 1 Blocked / 5 Not tested.
- Newly PASS: T02-02-A/B/C, T02-03-A/B/C, T02-04-B/C, T02-06-C, T03-01-B, T03-01-C, T03-02-B, T03-02-C.
- Partial: T02-01-C, T02-04-A, T02-05-C, T02-06-B, T03-02-A, T03-03-B, T03-04-B, T03-05-B, T03-06-B. Blocked: T03-03-A. Not tested: T03-03-C, T03-04-A/C, T03-05-A/C.

**Defects:** fixed DEF-E3-99 (0153 removed user kept institution access), DEF-E3-100 (0155 approved Primary change refused), DEF-E3-101 (0156 Ltd/Limited not matched), DEF-E3-102 (supervisor approve hidden on matching case), DEF-E3-103 (dead-end on colleague's open request), DEF-E3-104 ("User is banned" wording). Open: DEF-E3-105 (cross-institution structure read / request start, S17 item 2 class, owner decision), DEF-E3-106 (regulatory request start fails; held behind 105), DEF-E3-107 (former users still see applications they filed), DEF-E3-108 (identifier not validated; duplicate matching case), DEF-E3-109 (wording).

**Records left:** UAR-2026-D4B76047, -89F699AB, -368F6163, -936A721B, -3CABDE55 approved; -05F3500B rejected. kareem.joseph@ and renee.alcindor@qa.olras.invalid kept, no institution. QA institution Primary User unchanged (qa-e3-primary). APP-2026-002057 cancelled. ERC-20261221-48055 resolved to existing; ERC-20261221-48052 open. One data correction: leftover link of the earlier-removed test account ended with the 0153 routine. Emails sent: 0.

**Undo files:** `.lovable/reviews/licensing/rollback-0153…`, `-0154…`, `-0155…`, `-0156…`. Tests: `src/test/modules0203CertificationRules.test.ts` (6) pass; build OK.

## Module 03 access fix run — 21 Dec 2026 10:41–10:52 UTC (shared service, QA-B1 scope, QA accounts)

**Owner decision:** institution users read structure records and start regulatory requests only for their own institution; staff unchanged.

**Status changes (workbook v5):** Module 03 now 11 PASS / 5 Partial / 0 Blocked / 2 Not tested (Modules 01, 02 unchanged; workbook total 114 PASS).
- Newly PASS: T03-03-B, T03-03-C, T03-05-B, T03-06-B. Blocked -> Partial: T03-03-A. Not tested -> Partial: T03-05-A, T03-05-C.
- Still open: T03-03-A (address change with evidence not run; legal name/ownership change was), T03-05-A/C (indirect, multi-level ownership and conflicts), T03-04-A/B/C, T03-02-A.

**Defects fixed:** DEF-E3-105 and DEF-E3-106 (0157), DEF-E3-110 request approvable while draft (0158), DEF-E3-111 stale display name after legal-name change (0159).

**Evidence:** other institution's Primary User and applicant 403 on overview, ownership, appointments, relationships, change sets, request start, change-set create; signed-out 401; QA Primary User and Super Admin 200. RR-2026-303311 draft review/approve refused, then submit -> review -> approve. ECS-2026-293368 applied (name + 60% owner); ECS-2026-515339 (150%) refused on apply and rejected. Structure screen checked. 37 focused tests pass; build OK.

**Limits:** change sets were proposed and decided through the governed server commands from signed-in QA sessions - no screen exists to compose a change set; staff steps used the Super Admin QA account. RR-2026-473489 was approved from draft before 0158 and then closed.

**Records left:** QA institution renamed "QA-E3 Registration Applicant Limited"; person record Anselm Joseph (60% owner); RR-2026-473489 closed, RR-2026-303311 approved; ECS-2026-293368 applied, ECS-2026-515339 rejected. Emails sent: 0.

**Undo files:** `.lovable/reviews/licensing/rollback-0157…`, `-0158…`, `-0159…`.

## Modules 01–03 Partial cases, run 3 — 21 Dec 2026 11:00–11:50 UTC (shared service, QA-B1 scope, QA accounts, browser)

**Owner decisions:** add a Propose a change form with evidence upload; staff read registration records only with the registration view permission.

**Status (workbook v6):** Module 01 14 PASS / 1 Partial / 3 Not tested; Module 02 17 PASS / 1 Partial; Module 03 18 PASS. Workbook total 124 PASS of 369.
- Newly PASS: T02-01-C, T02-04-A, T02-05-C, T03-02-A, T03-03-A, T03-04-A/B/C, T03-05-A, T03-05-C.
- Still Partial: T01-05-A (automatic escalation needs 20 working hours), T02-06-B (genuine emailed reset link reuse/expiry needs a test mailbox; no lockout - DEF-E3-122). Not tested: T01-04-A/B/C (AML/CFT frozen).

**Defects fixed:** DEF-E3-112 no proposal screen (0160/0161), -113 review buttons always refused, -114 apply skipped address/name changes, -115 over-100% and circular ownership accepted, -116 institution facts readable across institutions, -117 no Reject on approved change, -118 raw code in person link refusal, -119 registrations readable without permission (0162).
**Open:** DEF-E3-120, -121 (owner), -122 (owner), -123.

**Evidence:** REG-2026-000222 registered with code (wrong, reused, expired after 10m30s and sixth-request cases), approved, sign-in before/after; 7 notices test origin, 0 emails. FIL-2026-000009-adc9: Preparer has no Review & submit and server 403; Primary User has it. qa-s12-employee forced change then least-privilege checks; registrations 0 rows after 0162 (supervisor/Super Admin 27, applicant 1, signed-out 401). Identifier 2019/C418 and LIC-2026-000168 exact match, institutions unchanged at 96. ECS-2026-954552 address applied with lease document; ECS-2026-672481 Pitons Holdings Ltd 40%; ECS-2026-266913 Lucius Emmanuel 75% of Pitons (30.00% effective); ECS-2026-423634 Gregor Charles 15% conflict 115%, apply refused, rejected. Lucius Emmanuel LC0418832 registered, duplicate refused, linked in the queue; person page shows both contexts.

**Limits:** staff review steps used the Super Admin QA account (no staff role holds the change review permissions). Test-only code capture was switched on for the registration and off again. Reset-link checks used made-up links only.

**Records left:** REG-2026-000222 approved (c.baptiste@qa.olras.invalid); two unsubmitted registration attempts; QA institution address, owners and identifier as above; Individual Register entry Lucius Emmanuel; qa-s12-employee password reset.

**Undo files:** `.lovable/reviews/licensing/rollback-0160…` (covers 0161), `-0162…`. Tests: 42 pass; build OK.

## Modules 06-07 - run 6 - 2026-12-21

**Status (workbook v7):** Module 06 20 PASS / 4 Partial; Module 07 20 PASS / 1 Partial; none Not tested. Workbook total 149 PASS of 369.
- Brought in from earlier runs (already PASS above): T06-01-A, T06-06-A/B, T06-08-C, T07-03-A/B/C, T07-05-A, T07-07-B.
- Newly PASS: T06-01-B, T06-03-B, T06-04-B, T06-05-A/B/C, T06-07-A/B/C, T07-04-A/B/C, T07-05-B, T07-06-A/B/C.
- Partial: T06-03-A/C, T06-04-A/C (DEF-E3-131), T07-05-C (no F&P request for institution users).

**Defects fixed:** DEF-E3-125 confirm lapse dead end (0163 + `licenseStepBlockers.ts`); -126 institution of a second licence not found (approve-pre-licensee, certificate, 0164, 0166, licence list/page); -127 institution could not see or answer supervisory actions, no receipt (0165, owner approved); -128 application with a later-published form could not be submitted (`applicationFormSet.ts`, verify-and-submit, staff summary, fee lines); -129 return with no forms had no review step; -130 bare BLOCKED on condition refusal.
**Open:** DEF-E3-124, -131 (owner), -132, -133; -126 remainder (owner).

**Evidence:** APP-2026-002058/59 approved -> LIC-2026-000173 / 174 (Soufriere Credit Services Ltd). 174: revocation review LM-2026-000161, notice, representation, decision LD-2026-000033. 173: grace-period skip, expiry review, lapse LD-2026-000034, late renewal (term #2), condition added and waived, surrender LM-2026-000164 blocked then accepted. FIL-2026-000009-adc9 submitted by the signatory after role change UAR-2026-5689C0A0 (reverted by UAR-2026-8870F2DD); Preparer and others refused 403. PA-2026-000029: response, return, second response, acceptance. Email rows: 34 skipped, 0 sent.

**Limits:** post-licence address/key-person services stop at "No form configured"; enforcement-case representations and the public register entry not checked; the test return had no forms; some typed values generic.

**Undo file:** `.lovable/reviews/licensing/rollback-0163_to_0166_licence_lifecycle_run6.sql`. Tests: 11 new pass; build OK.


## Modules 06-07 - run 7 - 2026-12-22

**Status (workbook v9):** Module 06 24 PASS of 24; Module 07 21 PASS of 21.
- Newly PASS: T06-03-A, T06-03-C, T06-04-A, T06-04-C, T07-05-C. DEF-E3-131 closed.
- Address: APP-2026-002060 submitted by the Primary User, officer review, final approval; address applied (ECS-2026-615163); shown to officer and institution after fresh sign-ins.
- Key person: APP-2026-002062 (Anselm Darius) clean run - automatic required F&P link, private declaration through identity-checked invitation, Fit, officer review, final approval, appointment Approved on My Institution and staff Governance with no recheck. APP-2026-002061 (Lucius Emmanuel): final approval refused 422 while a required assessment was undetermined; one duplicate QA link (69ac3615) set to not required; approved; status rechecked to Approved through the new officer button.
- F&P requests: My Institution tab; COR-2026-000022 answered, kept after reload; other institution 403, signed-out 401; recheck command refused for institution users.
- Changes 0180-0192; build OK; 9 focused tests pass; independent review clean.
- **Limits:** determinations used the permissioned override (no screening, no committee); final approver was the certification Super Admin; fees zero-rated; no branch/establishment change; no obligation effect observed; reports not opened; declarations completed in a supervisor browser session because qa-e3-applicant is inactive.
- **Open:** DEF-E3-124, -132, -133; -126 remainder (owner).

## Manual-verification credentials - 2026-12-22

- Owner requested reset of the four previously named test accounts.
- Reset `qa-e3-primary@qa.olras.invalid` through the QA institution Web Users action, as the certification Super Admin. The temporary password was delivered only in chat, not stored in this tracker. Handler confirmed QA identity/no email; normal browser sign-in accepted the new password and reached mandatory password change. No role or scope change.
- `licensing_officer@mishainfotech.com`, `licensing_supervisor@mishainfotech.com`, and `read_only@mishainfotech.com` were NOT reset: the supported handler discards staff-set passwords for real-domain addresses and requires private reset-link delivery. No emails requested. Owner must use private reset links, or separately authorise reserved-domain QA replacements and appropriate QA-B1 scope before those manual tests.

## Modules 10-11 - 2026-12-22 closure runs
- T10-01-A: PASS (return 12.00%, corrected 12.50%, two approvers). Prudential 21/21.
- AML/CFT: 19 PASS / 5 Partial, unchanged. T11-01-A, T11-01-C, T11-02-A, T11-03-A, T11-03-C remain Partial: methodology AML-CFT-RBA 2.0 is drafted with facts and a materiality rule and its scoring set-up is published, but the version cannot be submitted because content inherited from 1.0 fails four structural checks (DEF-M11-09). Details and continuation point: m10-m11-checkpoint.md.
- DEF-M11-08: server consistency rule in place; the consistent case was seen on screen; the refusal case was not reached on screen. Not certified.
- New defects fixed: materiality editor could not author factor rules; fact transformation editor offered values the server refuses; no Activate / New version action for methodologies (activation now needs independent approval on the server).
- Open: DEF-M11-09 (inherited methodology content invalid); supervisory action access overlap (two read routes for institutions; table route exposes more than the scoped list) - not changed.

## Modules 10-11 - final closure run (2026-12-22, 06:50-07:10 UTC, isolated draft)
- **Result: 45 of 45 PASS - Prudential 21/21, AML/CFT 24/24.** T11-02-A and T11-03-A moved to PASS on screen (SUP-AML_CFT-2026-00005); T11-01-A, T11-01-C, T11-03-C confirmed PASS from the previous run.
- T11-02-A: questions of a risk factor left out by materiality are Not Applicable, not mandatory, not scored; answers kept; scope returns at 8%. Fix 0201.
- T11-03-A: sourced facts need reference, version and same-assessment evidence; manual only where configured, with reason; refusals shown; real return linked as evidence. Fix 0202.
- DEF-M11-10 fixed (0203): header submit opens the review round; approved by a different officer without resubmission.
- Supervisory action: regulator review completed on screen; closed actions now show the institution its response history and the review.
- Open: DEF-M11-09 (larger methodology content); merge blocker - the app has its own 0193-0192, this draft's 0193-0203 must be renumbered after an update from the app. Detail: m10-m11-checkpoint.md.


## Modules 10–11 merge readiness — 2026-12-22
- Functional result remains 45/45; no suite rerun. Main 604f85ed5671 preserved, last migration 0192. Draft 0180–0190 mapped to 0193–0203, original order and SQL unchanged.
- Readiness repairs 0204 (legacy provenance correction) and 0205 (restore skipped main post-licence projection) verified; historical hashes unchanged.
- 120 targeted tests in 8 files pass; integrity, production build and rule verifiers pass, documented skips retained. Browser smoke complete; evidence and mapping: m10-m11-merge-readiness.md. DEF-M11-09 deferred. Nothing accepted or published.


## Module 04 - Pre-licensing & new licence - 2026-12-22

**Status (workbook v10):** Module 04 21 PASS of 21 (was 10 PASS / 2 Partial / 9 Not tested). Summary sheet: 165 PASS / 21 Partial / 7 Blocked / 152 Not tested / 24 frozen of 369 (v9 convention kept: only the Module 04 row changed).
- Newly PASS: T04-01-B, T04-01-C, T04-03-B, T04-04-C, T04-05-A, T04-06-A/B/C, T04-07-A/B/C.
- Records: APP-2026-002063 approved -> LIC-2026-000175 (Soufriere Credit Services Ltd, term #1, one condition); APP-2026-002067 and -070 withdrawn; -068 rejected at step 1, -069 at step 2; appeal APL-2026-000004 lodged, not decided.
- Fixed and retested: DEF-E3-134 to -148 (two-click Proceed to Forms, server start rules 0193, refusal wording, AI assessment start, AI decision rules/audit 0195, fee prerequisite reason 0194, Licence Prerequisites settings screen - owner approved, RFI answer from View, RFI raise rules 0196, staff account creation with newer roles, institution header licence, term history for institution users 0197, public register holder/sector/dates, withdrawal refresh, rejection notice/reasons/appeal 0198).
- QA access: created `qa-m04-finverify@qa.olras.invalid` (Finance Officer, QA-B1 only) and `qa-m04-primary@qa.olras.invalid` (Primary User, Soufriere Credit Services Ltd); `qa-m04-finance@qa.olras.invalid` created incomplete (DEF-E3-143) and deactivated. QA-E3 workflow v2 published with Reject on both steps. No emails sent; no passwords stored here.
- **Limits:** officer/supervisor test accounts also hold Super Admin (refusals proven with non-admin accounts); offline payment only; no Fit & Proper gate in the QA-B1 category; AI text quality not judged; refunds on withdrawn/rejected applications not run; test licences are visible on the public register (shared database).
- **Open:** DEF-E3-149 (owner 2026-12-22: leave as it is), DEF-E3-150 (minor), APP-2026-002059 AI assessment pending; earlier DEF-E3-124, -132, -133, -126 remainder.
- Evidence: `.lovable/reviews/licensing/module04-2026-12-22/`. Undo files: `.lovable/reviews/licensing/rollback-0193...0198`. Report: OLRAS_Module_04_Certification_Report_2026-12-22.pdf.


## Module 09 — Returns & regulatory obligations — 2026-12-22
- Workbook v11: 21/21 scenario cases PASS in QA-B1 (was 1 PASS / 2 Blocked / 18 Not tested). Master: 185 PASS / 21 Partial / 5 Blocked / 134 Not tested / 24 Frozen of 369. Only Module 09 case statuses changed.
- Fixed/retested DEF-E3-151–167; changes 0212–0221. Filing FIL-2026-000001-e478 accepted v4, loans 8550000, NPL 352000, NPL ratio 4.116959...%; monthly FIL-2026-000002-7e42 draft with granted extension.
- Full correction and two-level approval; query answer; immutable versions; extension and amendment; fresh overdue notice/day-30 escalation; all three monetary modes show five unique accepted-v4 monetary rows, no ratios or earlier duplicates.
- 45 focused tests passed. Independent high finding fixed (shared preparers); final consolidated policies retested with other preparer and denied other-institution caller. Temporary QA-B1 Operating Structure assignment ended.
- Open DEF-E3-168 notice wording (no deadline/decision impact); DEF-E3-169 staff declaration accepted unchanged by owner. Limits: manual entry only, not import/online payment/all optional dashboard or exemption variants; no real email-delivery proof. Monthly filing without matching workflow refused. Earliest v1 metrics remain missing and historical record unchanged.
- Evidence: .lovable/reviews/returns-module09/evidence; reports: OLRAS_Master_Certification-E3_v11.xlsx, OLRAS_Module_09_Test_Report_2026-12-22.pdf. AML/CFT freeze unchanged.

## Module 08 — Fees, payments & reconciliation — 2026-12-22
- Workbook v12: 15/15 cases PASS in QA-B1 (was 1 PASS / 2 Partial / 12 Not tested). Master: 199 PASS / 19 Partial / 5 Blocked / 122 Not tested / 24 Frozen of 369. Only Module 08 case statuses changed; defect summary recounted from the sheet.
- Fixed/retested DEF-E3-170–181 and -184; changes 0222–0229 (each with rollback). DEF-E3-82 closed. Incident: 0224 broke the financial record panel for ~2 minutes, fixed by 0225.
- Fees FA-2026-000331 (waiver 4.00, paid 6.00) and FA-2026-000332 (assessed 20.00, kept after setting change, waiver 5.00, paid 15.00); refund 10.00 on APP-2026-002067; statements QAB1-BANK-2026-12-22-A/B; rate XCD-USD 0.37 (payment recorded as USD 5.55).
- New view Unpaid Fees & Collections (owner approved). Exchange rates page stays for settings-access staff (owner decision).
- Open: DEF-E3-179 (one screen not re-read), DEF-E3-183, -185, -186 (owner decisions), DEF-E3-20 not re-tested. Limits: offline payments only, no real bank feed or email proof, ageing read on other regulators' existing fees.
- 32 focused tests passed. Independent review: 2 high findings fixed and retested.
- Evidence: .lovable/reviews/payments/module08/evidence; reports: OLRAS_Master_Certification-E3_v12.xlsx, OLRAS_Module_08_Test_Report_2026-12-22.pdf. AML/CFT freeze unchanged.


## Modules 12–13 — Supervisory planning, thematic reviews, examination & inspection — 2026-12-22

**Where these results come from.** Isolated draft "Prudential Examination Readiness" only: its own separate data, invented QA institutions (Meridian, Coral Harbour, Windward) and `m1213-*@qa.olras.invalid` accounts. **Main-environment verification: not performed.** Nothing was accepted, published or run against the app's data; no real email was sent.

| Module | Isolated-draft result | Main-environment verification |
|---|---|---|
| 12 — Supervisory planning & thematic reviews | 15 of 15 PASS | Not performed |
| 13 — Examination & inspection | 18 of 18 PASS | Not performed |

- Workbook v14: Module 12 15/15, Module 13 18/18 (26 cases moved to PASS in this draft; 7 passed on 2026-12-01). Case detail: OLRAS_Modules_12_13_Consolidated_33_Case_Report_2026-12-22.md.
- The 33 screen journeys were run before the draft was updated from the app; that update cleared the draft's data, so the journey records no longer exist in the draft. Later rechecks used three placed test examinations (EXM-2026-00001 to -00003).
- Fixed and retested: DEF-E3-169 to -188. Draft changes 0226–0246 (the app's 0000–0225 unchanged).
- Merge-readiness run (10:20–10:57 UTC): final-report prerequisites on the server (0243), stage change limited to responsible officers (0244, DEF-E3-187), issued final reports for institutions, information-request notice on the institution portal (in-app, no email), findings regression.
- Final acceptance checks (10:58–11:20 UTC): reports issued for management response now visible to the institution with issued final reports (0245); read-only officer confirmed against its existing role (no examination or supervision view right; no permission added); institution overview examination figures follow the read rules (0246, DEF-E3-188, new, High, fixed); findings report checked for supervisor, read-only officer and out-of-scope officers.
- Tests: 35 of 35 server rule checks (`scripts/verify-m1213-examination-rules.sql`, rolled back), 18 of 18 focused tests, build OK.
- **Limits:** no independent review; AML/CFT findings not exercised (no AML/CFT records in the draft; AML/CFT rules untouched); other overview sections are permission-only and were not examined; findings report checked in preview only; the newest state of the app could not be re-downloaded for the migration comparison (compared with the saved copy 78a3d5734).
- Evidence: `.lovable/reviews/m12-m13-2026-12-22/` (harness, undo files a–t). EV-E3-M1213-R2, -R3.


## Modules 14–15 — Findings, remediation, complaints, investigations & enforcement — 2026-12-22

Isolated draft only (QA-B1, `m1415-*@qa.olras.invalid`). Main-environment verification: not performed. Nothing accepted or published.

| Module | Result |
|---|---|
| 14 — Findings, remediation & actions | 18 of 18 PASS |
| 15 — Complaints, investigations & enforcement | 22 of 24 PASS; Partial: T15-03-B (full screen redress journey not re-run), T15-08-A (no QA-B1 penalty currency) |

Owner decisions built: independent publication authorisation for enforcement outcomes; redress needs outcome review (server); institutions see and answer their own enforcement notices; assigned investigator progresses own case; appeal status after determination. Defects DEF-E3-203 to -218 (workbook v16). Evidence: `.lovable/reviews/m14-m15-2026-12-22/`. Report: `OLRAS_Modules_14_15_Consolidated_42_Case_Report_2026-12-22.md`.

### 22 Dec 2026, 14:55 UTC - Workbook reconciliation (v17)
- No case rerun. 33 results restored from saved evidence: Module 08 x14 (workbook v12, Module 08 report), Module 05 x13 (isolated draft run above), T10-01-A and T11-01-A/C, T11-02-A, T11-03-A/C (Modules 10-11 45-case report, isolated draft). No evidence discrepancy found.
- Position: 369 cases; main-recorded PASS 213; additional isolated-draft PASS 107; combined functional PASS 320; remaining 49 (Partial 4, Blocked 2, Not tested 43).
- Isolated-draft PASS (Modules 05 x13, 10 x20, 11 x24, 12 x15, 13 x11, 14 x12, 15 x12) is functional evidence, not main-environment certification. AML/CFT freeze unchanged.

### 23 Dec 2026, 04:50 UTC - Module 16 complete (workbook v18)
- T16-02 A/B/C, T16-03 A/B/C, T16-04 A/B/C, T16-05 A/B/C, T16-06-C recorded PASS; J16 PASS. Evidence EV-E3-M16-R1.
- T16-04 uses simulated signed provider confirmations on two held test notices (no real email). Deadline on COR-2026-000024 set by application command; warning 04:15 and breach 04:45 by the schedule.
- Fixed DEF-E3-219..240 (migrations 0281-0287; functions dispatch-notification-event, notification-retry, notification-delivery-webhook, sla-escalation-sweep, perform-workflow-action; secret NOTIFICATION_WEBHOOK_SECRET).
- Not re-run: email copy of the stage warning (DEF-E3-232), no-owner fallback (DEF-E3-234), stored wording on in-app resend, licence-issued notice fix (DEF-E3-245).
- Open: DEF-E3-241 provider confirmations, -242 routing officer names, -243 Await response right, -244 membership-only institution users (owner decision), -246, -247.
- Totals: 333 PASS / 4 Partial / 2 Blocked / 30 Not tested of 369 (226 main, 107 isolated draft).

## Module 19 run - 23 Dec 2026 (EV-E3-M19-R1)
- T19-01-A Partial -> PASS, T19-01-B/C Not tested -> PASS: take / pass on / reassign from My Work, refusals, persistence and audit.
- T19-05-A/B/C Not tested -> PASS: stopped licence set-up job re-run from the screen; refusals; logs readable. Provider-call replay not exercised (queue empty).
- T19-07-A Not tested -> Partial (18 of 20 within 3 s at 20 sessions); T19-07-B/C -> PASS.
- T19-08-A -> Partial (295 changes reconciled; no publish), T19-08-B -> PASS, T19-08-C Not tested.
- T19-06-A/B/C -> Blocked (owner restore rehearsal and recovery targets). T19-03-A/C Not tested (owner declined live switch-off).
- Fixed: DEF-E3-248 to -263 (two retest-pending: -254, -259); open: -264 to -269. Module 19: 16 PASS / 2 Partial / 3 Blocked / 3 Not tested. Master: 342 of 369.

### 23 Dec 2026, 07:20 UTC - Modules 14-15 final closure (new isolated draft, Draft 34)
- Starting position confirmed from workbook v18 and `.lovable/reviews/m14-m15-2026-12-22/evidence/`: Module 14 18/18, Module 15 23/24. The 41 passed cases were not rerun.
- Environment: draft had no test records. Loaded `db/snapshots` 01, 03-07 (02 did not load: form version guard; not needed). Added to snapshot 07: QA-B1 jurisdiction rule set and an other-regulator complaints portfolio.
- **T15-03-B PASS (isolated draft).** Full journey on screen on CMP-2026-000001 (intake to closure) with all 13 requested checks. Evidence: `evidence/t1503b_full_screen_journey_2026-12-23.txt`, `evidence/t1503b_screens/`, `evidence/t1503b_redress_save_loopholes_2026-12-23.txt`.
- Fixed (change 0288, undo copy in `sql/o_redress_integrity_and_scope_undo.sql`): DEF-E3-248 save could set a redress item verified; DEF-E3-249 item editable through another complaint; DEF-E3-250 outcome/redress/closure-review/reconsideration rows readable without access to the complaint; DEF-E3-251 verified item could be cancelled; DEF-E3-252 history names the item (not re-run on screen). Screen: DEF-E3-253 quality-review buttons follow the approve right (not re-run on screen); DEF-E3-254 plain message for a complaint outside access; DEF-E3-255 completed outcome no longer shows its checklist after closure.
- Open: DEF-E3-256 (High) remaining complaint record types readable by direct request; DEF-E3-257, DEF-E3-258 owner decisions; DEF-E3-259 Low.
- Tests: 59 passed in 9 focused files (8 new in `src/test/complaintRedressIntegrity.test.ts`). Build OK. Full suite not run.
- Migration compatibility: the app has 7 database changes newer than this draft's base; none touches the redress commands; refresh the draft before acceptance so 0288 is renumbered.
- Result: Module 14 18/18, Module 15 24/24, 42/42 (17 main-recorded, 25 isolated-draft). Workbook v19: 334 of 369. Nothing accepted, merged or published.

### 23 Dec 2026, 07:50 UTC - Modules 14-15 merge preparation (isolated draft, Draft 34)
- 42 of 42 retained; the 42 cases were not rerun. Affected regression only.
- **DEF-E3-256 closed (High).** Changes 0296 and 0297: every complaint child record type carries a restrictive rule tied to the complaint's own access; 13 unguarded complaint routines, the shared complaint guard, queues, counts and analytics apply the regulator limit. Found in the same run and closed: **DEF-E3-260 (High)** the complaint list and 20 complaint actions had no regulator limit.
- **DEF-E3-257 complaints part closed.** Staff with no applicable portfolio are limited to their home regulator, current portfolio regulators and regulators scoped on their role; none means no reach. Super Administrator global; portfolio holders unchanged. Enforcement "view all entities" left as granted (DEF-E3-262, owner decision).
- Verified with existing QA accounts: QA-B1 officer, supervisor and no-portfolio QA-B1 staff read and act; FSRA officer with portfolio and FSRA staff without portfolio get 0 rows on 26 record types, an empty list and 403 on actions. Evidence: `m14-m15-2026-12-22/evidence/merge_prep_2026-12-23/`.
- Screen regression: new complaint CMP-2026-000003 taken on screen from intake to closure after the change (jurisdiction, triage, plan approval, allegation, outcome, two redress items, independent verification, outcome letter, quality review, closure). DEF-E3-252 (history names the redress item) and DEF-E3-253 (quality-review buttons hidden without the approve right) confirmed on screen. Enforcement queue and case, findings register open for their roles.
- Not exercised with an account: complainant and institution reads (no such account holds a complaint in this draft); the rule leaves non-staff on their existing rules and a non-staff check returned "allowed by child rule, complaint not readable".
- Tests: 131 passed in 12 complaint and enforcement files (new `src/test/complaintChildScope.test.ts`, 53 checks). Build OK. Full suite not run.
- Migrations: the app's 0288-0294 copied in byte-for-byte; this draft's three changes are 0295-0297 with later timestamps; migration check clean. The check flags the app's own 0290 for dynamic SQL (another developer's, already applied in the app; not changed).
- Dependency: DEF-E3-258 QA-B1 jurisdiction rules exist only as example data in the draft.
- Nothing accepted, merged, published or deployed.


## Module 19 second run - 2026-12-23 (EV-E3-M19-R2)
- T19-03-A/C PASS (live switch-off of Fit & Proper, server refusal and job stop, changes 0298-0300). T19-08-C PASS (published 08:23 UTC, live checks). T19-07-A Partial (17 of 20 within 3 s; 0301, 0302). T19-08-A Partial (rollback not rehearsed). T19-06 Blocked (owner action; targets 24 h / 4 h approved).
- Module 19: 19 PASS, 2 Partial, 3 Blocked of 24. Workbook v21: 346 of 369 (238 main, 108 isolated draft).
- Incident: Licensing Supervisor test account held Super Administrator level; package was A 08:32:33-08:32:45 UTC; restored; level removed from three test accounts with owner approval.

## Module 17 run - 2026-12-23 (EV-E3-M17-R1)
- Module 17: 15 of 15 PASS (was 2 PASS, 2 Blocked, 11 Not tested); J17 PASS. Workbook v22: 359 of 369 (251 main, 108 isolated draft).
- Owner decisions: built-in content check (not antivirus); Document Register for administrators only (DEF-E3-45 closed by decision); disposal hides the document and keeps the file.
- Closed: DEF-E3-52, DEF-E3-53, G05, DEF-E3-287 to -297, -299, -300. Retest pending: DEF-E3-298 (registration page wording), -301 (date-only display). Open: DEF-E3-302 (file-check details readable by all staff, Low), -303 (no screen for checking mode, Low), -304 (registration files vs the file check, to check).
- Changes 0303-0313, function file-scan-worker; 70 focused tests pass; build OK. Not checked: applicant-side upload screen, registration files, other modules' attachments after the file-store rule, live storage outage, independent review, wider suite.
- Screen changes not published.

## Module 19 remaining-cases run - 2026-12-23 (EV-E3-M19-R3)
- Reviewed only the five open cases. Module 19 remains 19 PASS / 2 Partial / 3 Blocked; workbook v23 remains 359 of 369 (251 main, 108 isolated draft).
- **T19-07-A remains Partial.** Change 0314 replaces the dashboard's ten separate application-list totals and separate oldest-pending read with one caller-scoped pass. All figures and priority rows match the original list for seven staff roles across all sectors plus three filtered sectors, and for the one available external account; signed-out calls 401. Whole dashboard results are byte-identical to the saved pre-change results.
- Mixed 20-session retest: 17 of 20 openings within 3 s; Dashboard 3.35 / 3.28 s (was 4.56 / 8.74), Integrations 4.07 s once; 749 read calls, p95 1.086 s, no server errors. A separate harsher all-dashboard diagnostic saturated the service and produced timeouts; it is evidence of the remaining limitation, not the agreed mixed-screen target run.
- **T19-06-A/B/C remain Blocked.** Official platform documentation confirms built-in restore always replaces the project's own database and excludes Storage files. Owner action remains: newest backup time, export, timed restore into a separate Postgres project, then key-case reconciliation against 24-hour RPO / 4-hour RTO.
- **T19-08-A remains Partial.** Official version-history documentation confirms code-only rollback through History followed by publish, then restoration of the newer saved version. Not rehearsed because it changes the live release while the database stays current; no publish was requested or run.
- Verification: 18 focused tests pass in 3 files; build OK. No business rows changed, no package switch, no merge or publish. Evidence: `.lovable/reviews/platform-ops/module19/evidence/m19finish/`.
