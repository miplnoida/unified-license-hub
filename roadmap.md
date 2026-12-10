# Roadmap

## EV-E4-39 isolated run - where it stopped (2026-12-09, credit check-in)
- [x] Working regulator chooser on configuration screens (screens verified in the browser as Super Administrator and as a one-regulator administrator).
- [ ] Server refusal of another regulator's configuration save: waits on approval of P5 (D-ISO-19).
- [x] Services screen "Used for" field; lasting plain-words refusal on the post-licence request page (both verified).
- [ ] Post-licence request for a Primary User and the post-licence declaration retest: wait on approval of P6 (D-ISO-15). Trace in `licence-ownership-links.md`.
- [x] J04 rejection and withdrawal run on synthetic applications; evidence in `batch-b-continued.md`. Statuses not yet changed (T04-06-A/B/C); open points D-ISO-21, D-ISO-22.
- [ ] Batch B: T01-03-B run (proposed Partial, D-ISO-20); resume at T01-05-B. Batches C to G not started.
- [ ] Workbook, tracker totals and inventory: unchanged since 88/34/7/216/24; update when the statuses above are confirmed.
- [ ] P1 to P6 prepared with rollbacks, none applied: wait on separate approval.


## Form Builder drag and drop for rows and fields (2026-12-09)
- [x] Row grip moves a whole row within its section with an insertion line; each field card has a grip to move into an empty slot or swap with an occupied one; Escape or a drop outside the section cancels; centre panel auto-scrolls.
- [x] Test-browser run on the real section editor (isolated check page, since removed): empty-slot move, cross-row swap, Escape and outside-drop cancel, auto-scrolling row move, every field once, click still selects. Six layout tests pass.
- [ ] Signed-in builder read-back (Preview, Save Form, reopen on create and edit): needs an administrator session; not run here.

## Workflow SLA display consistency (2026-12-09)
- [x] Separate the configured total SLA from elapsed processing time; use persisted stage durations where available and do not show incomplete totals as complete.
- [x] Eight focused regressions passed, including the 72h budget/64h remainder and a fresh-query reload; preview build OK. These controlled checks are not certification PASS evidence.
- [ ] Signed-in case read-back: requires an authorized QA workflow session; no business records or configured limits changed.

## Reset link reported invalid / portal opened without sign-in (2026-12-09, follow-up)
- [x] Valid reset link no longer shown as invalid when the link is read before the page loads; reset-link sessions never count as a portal sign-in. Unit tests and fixture browser checks passed.
- [ ] Real emailed-link journey: waits on the user's retest (no real emails may be sent from here).

## Password recovery return to sign-in (2026-12-09)
- [x] Confirm Isha's Reset Password change is included; make both Forgot Password return buttons end recovery state and target Sign In, using one shared exit that verifies session removal.
- [x] Twelve focused regressions passed; browser checked expired-link exit, replacement-link exit, both Forgot Password return buttons, login reload, and signed-out dashboard refusal. Controlled retained-session fixture was cleared before /login and remained cleared on reload; no runtime errors. Build OK. No real email, password change, or business record edits. Actual email-link round trip remains unverified; certification totals unchanged.

## PayPal Checkout for application fees (plan approved 2026-12-08)
Plan: `.lovable/plan/paypal-checkout-for-olras-fees-2026-12-08.md`. Milestones reported separately: QA simulation / real Sandbox verification / Live readiness.
- [x] Database change 0089 applied: set-up versions, attempt binding (version, order, capture, locked charge and rate), XCD/USD 2.70 peg, confirmation states (received/applied/refused/held for Finance), reversal handling, sandbox-test start, QA-only simulation rule; undo script in `.lovable/reviews/payments/rollback-0089.sql`. Not yet exercised by any rolled-back or browser check.
- [x] Server functions written (payment-gateway-admin, paypal-create-order, paypal-capture-order, paypal-reconcile-attempt, paypal-webhook, paypal-simulate) with shared PayPal rules and their automated checks. Not yet called from any screen; not yet exercised end to end.
- [ ] PARKED (owner stopped at credit check-in, 2026-12-08): Payment Settings rewrite (still the display-only mock-up).
- [ ] PARKED: applicant checkout screens - `LicenseePaymentPanel` and the New Application wizard still call the old "Pay Online" route, which now answers "Online payment is not available" for everyone except registered QA accounts on QA applications. Replace with Pay with PayPal / Simulate PayPal payment.
- [ ] PARKED: payment detail and Finance views (order, capture, charge, rate, PayPal fee, simulated/test labels).
- [ ] PARKED: rolled-back database proof of every rule, incl. saved-then-failed webhook applied exactly once and late completion cannot clear a hold.
- [ ] PARKED: QA browser journey (simulation), both approval orders, single receipt/institution/notice under retry. Note: no application currently belongs to a registered QA account; the three QA-regulator applications belong to team accounts that are not QA identities.
- [ ] PARKED: offline + Finance regression for post-licence services and penalties.
- [ ] PARKED: hand-back report under three milestones + sandbox activation checklist; AGENTS.md rules for the gateway.
- [ ] Real Sandbox capture + signed webhook — waits on PayPal sandbox credentials from the owner.
- [ ] Live readiness — waits on live credentials and live webhook check.

## Reset link resend (2026-12-08)
- [x] A second reset request within 60 seconds is refused by the account service, but Forgot Password still said a new link was sent, so the tester reopened the already-used link. Resend now counts down, a refused request shows a wait notice, and the expired-link page explains single use. 4 tests, browser check with sending simulated; live email round trip is QA-pending.

## Approval Send response delay (2026-12-08)
- [x] Registration and intermediate application/return approvals waited for sequential notice delivery after committing the decision; retain notice work through the server runtime instead. Keep authorization, transitions, audits, recipients, editable wording and retry behavior unchanged.
- [x] Thirty focused tests passed, including the real registration request handler with simulated slow delivery and refused approvals; all three services deployed to this draft, signed-out calls refused (401), preview build OK. No records changed or email sent.
- [x] Rule: a saved approval must not wait for email delivery, and must never be reported successful before its decision is saved. Read the shared Send dialog, WorkflowPanel, usePerformAction, all three workflow services and final licence provisioning; dialog/page success still depends on the saved server result. Final application setup remains bounded and synchronous to preserve the returned licence/account details; its final notices use the same retained task. The provisioning worker still invokes that setup and certificate generation; no scheduler or provisioning behavior changed.
- [ ] QA: on an existing controlled QA case, Approve → Send, confirm the dialog closes and the approved status reads back without waiting for notice delivery; measure final application licence/account setup separately. Do not approve existing business records or send real emails for this check.

## Registration review and SLA date consistency (2026-12-08)
- [x] Reuse the registration date formatter for SLA started/due/event timestamps and workflow active/terminal/pause history; no stored timestamps or deadline calculations changed.
- [x] Ten focused date/SLA regressions passed; preview build OK. Code checked: registration list/submission/deadline already use named months; SLA evidence, progress deadline and active/completed/paused workflow history now use the same formatter. Total SLA displays durations only; history reads and SLA calculation hooks retain ISO instants and do not format dates. No records, permissions, settings or scheduled work changed. Signed-in registration review remains QA-pending.

## Admin registration duplicate postcode (2026-12-08)
- [x] Normalize legacy `postCode` and dynamic `postcode` to one display entry in both address sections; saved records and applicant forms unchanged.
- [x] Five address regressions passed; preview build OK. Read applicant review/creation, legacy address input, submission service and institution Background Information; the latter also needed display-only postcode normalization. No background job participates in these displays. Signed-in admin read-back remains QA-pending.

## Registration password timing and submit speed (2026-12-08)
- [x] A password found in public breach lists is refused on Next of the step where it is entered (`knownWeakPassword.ts`, five-character fingerprint prefix only); a refusal at Submit returns the applicant to the password field. Browser check with a simulated list passed; 4 unit tests.
- [x] `register-pre-licensee` sends the two submission notices after replying instead of before (deployed to this draft). Submit time not measured; no registration was submitted.

## Supporting Documents download (2026-12-08)
- [x] Supporting Documents saves authorized bytes under the original filename; download errors are shown and repeat clicks disabled while preparing the file.
- [x] Read-through of registration attachment fields found a URL-only navigation fallback; it now fetches bytes and saves locally. Payment proof Download now saves bytes; its separate Preview still opens the image. No permissions, settings or stored records changed.
- [x] Other stored-document paths checked in code: FormRenderer shared application/return/licence-action uploads, ApplicationDocumentsPanel, shared AttachmentList, DocumentList, DocumentStore/secureDownload, versioned DocumentGroupList/DocumentVersionHistoryDialog/documentVersioning, licence certificates and decision-document downloads already use local blob downloads. Registration file-access commands return authorized bytes; no server change or background download job is involved.
- [x] Eight focused tests passed. Browser registration journey with simulated email/upload/access responses saved certificate.png (156 bytes, identical PNG bytes, original filename, no extra tab). Real private-file access and Safari/iOS checks remain unverified.

## Registration verified-email and upload guidance (2026-12-08)
- [x] Replace the obsolete verification instruction after success in every registration placement using the shared verification block.
- [x] Supporting Documents security, helper and file picker now follow the selected document type; 111 registration tests passed and the browser verified verified-email wording and consistent PDF/JPG/PNG, 5 MB guidance with simulated email responses. Preview build OK; no upload or registration was submitted.

## Registration duplicate verification and scrollbar (2026-12-08)
- [x] Skip consecutive duplicate OTP stages; Supporting Documents retains independent fresh-upload verification and inline recovery.
- [x] Restore the horizontal desktop step tracker with fully wrapping labels and active-step visibility.
- [x] 19 focused tests passed; browser checked Step 3 → Supporting Documents, back navigation, desktop scrolling and 768/390/320px layouts with simulated email responses. Preview build OK; real email delivery was not tested.
- [x] Read-through: new/update/legacy registration share the wizard; declaration-only OTP, account creation, form-only/full builder previews and server OTP/upload guards do not introduce consecutive duplicate screens. No records, settings, permissions or server rules changed.

## Governance and Fit & Proper attachment presentation (2026-12-08)
- [x] Follow-up: replaced Chrome-blocked native PDF iframe with PDF.js page rendering; 31 tests passed; Chrome rendered two pages, navigation and a nonempty PDF download; mobile had no horizontal overflow. Existing applicant read-back remains QA-pending.
- [x] User-approved draft licence certificate PDF viewer replacement applied; HTML content preview, issuance and downloads unchanged. Controlled component test verifies generator input, viewer URL and download filename; final targeted suite 32/32 passed.
- [x] Code review: application, post-licence, returns, Fit & Proper, licence-action, submitted-form and form-preview surfaces share FormRenderer. Registration opens a new tab; document lists/history download only (not this embedded-viewer failure). Draft certificate uses a separate native PDF iframe; HTML certificate preview is unaffected. File access checks remain unchanged; no background job or database change required.
- [x] Share format-aware actions for single/multiple form uploads: preview PDF/images; prepare Office downloads with clear messaging and a direct Download file action.
- [x] Targeted regressions: 28 passed; stored-version resolution, downloadable filename/authorized URL, refused access without cached-link fallback, PDF previews and form validation checked; preview build OK.
- [ ] QA: sign in as an existing applicant, open Governance and Fit & Proper, download DOCX/XLSX and open locally; confirm PDF/JPG/PNG previews. Blocker: no authorized QA applicant session supplied; no real application or upload changed.

## Forced password-change preview failure (2026-12-07)
- [x] Reproduce browser `Failed to fetch`; preflight returned `Access-Control-Allow-Origin: null` for the dynamic preview origin while production origins were accepted.
- [x] Retain platform-hosted preview origins alongside the production allowlist; unknown origins remain refused; CORS regression 13/13 and preview build passed.
- [ ] Deploy only `complete-password-change`, verify preflight and the supplied account's normal browser journey — waiting on approval to accept the draft; no account or password changed.

## E4 Batch 1 — Safe testing environment (approved 2026-12-01)
- [x] A1 Destructive reset switched off; record counts unchanged.
- [x] B1 Three notification origin states (genuine / qa / unknown) stamped server-side.
- [x] B2-B4 Origin gate inside the shared email sender; all callers and test-send functions pass origin; offline mocked-provider tests.
- [x] C Read-only classification of 800 processing / 72 failed email rows (superseded by the full classification below).
- [ ] D Read-only trace of all correspondence sending paths; gate on send-correspondence.
- [ ] E QA accounts and explicitly listed one-time role grants.
- [ ] F Synthetic institution B (QA-B1) and regulator QA-B2 with institution C; cross-scope negative tests.
- [ ] G Document scanning — blocked: owner must supply scanning service address and key (Route 1).
- [ ] H Simulated payment isolation confirmed before any payment journey.
- [x] I Verification scripts classified; offline regression compared with the four known failures.
- [ ] Completion approval (2026-12-01): sign-in + effective permissions for five QA employees — QA administrator verified; other four blocked: no credentials held, waits on owner decision (replacement accounts or owner reset).
- [x] Classify all 800 processing / 205 failed / 617 skipped email rows and every retry path BEFORE any notification-generating journey.
- [x] QA-B2 instruction sheet for the owner (`e4-b1/owner-actions-qa-b2.md`).
- [ ] QA-B2 isolation check — waits on the owner's configuration. Fit-and-proper gate row approved 2026-12-01 14:06 UTC (QA-B2 only); statement and undo in `e4-b1/qa-b2-fp-gate.sql` / `.rollback.sql`; apply only after QA-B2 exists and is verified synthetic-only, then verify no other regulator or genuine application is matched. Cleanup: remove this row.
- [ ] Registration code capture on for QA addresses only, off again right after B and C registrations.
- [ ] Institutions B and C via supported journeys; Applicant, Primary, Secondary users; Primary provisioning verified, not assumed.
- [ ] Verify regulator/institution assignments, then cross-scope tests in both directions.
- [ ] Notification verification per activity, simulated only (queue, delivery log, in-app, mocked provider); simulated vs actual delivery recorded separately; no real email.
- [x] DEF-E4-01 in defect register; source + live definitions reviewed; DEF-E4-02…05 added. Refusal test from a non-admin QA account still pending (needs sign-in).
- [ ] Evidence report and GO/NO-GO for Batch 2 (GO = security remediation first).

## 369-case certification programme (approved 2026-12-02, 12 owner corrections)
- [x] Reconcile baseline; case-by-case inventory of the 270 open cases in the existing tracker and workbook; align Features sheet (feature passes only when all 3 cases pass with evidence).
- [x] CI: pin the typecheck tool, update lockfile, run typecheck + build + full regression; no CI check weakened.
- [x] 16 unguarded action sites: correct existing permissions, backend authorization verified per site; assertions not edited; mismatches logged as defects.
- [x] One consolidated security approval package (DEF-E4-01/02 hierarchy, regulator scope, target restrictions, protected admin roles, all role-assignment paths; DEF-E4-03/04/05; DEF-E3-84 remainder), independently approvable, not applied.
- [x] Owner decisions on S1-S11 and CI lint received (2026-12-02).
- [x] S1a + S1b applied and verified (EV-E4-07); blocked-account path not exercised.
- [x] Lint: hook-order and unnecessary-escape errors fixed; explicit-any recorded as debt; CI unchanged.
- [x] First independent case: T15-01-B PASS (76/369).
- [ ] Consolidated execution request v2: S2, S5, S6, S7 exact; still to write exact text for S12 (sign-up, DEF-E4-11 Critical), S9 recipient binding, S10, S11, and update S3/S4 function diffs - then owner approval.
- [x] (06:19 UTC approval) Review documents for S2, S5, S6, S7: full statement, undo, dependencies, operational impact, test cases; not executed.
- [x] S2 read-only impact assessment (1 of 65 accounts has a regulator) + safe transition proposal; no account modified.
- [x] S3 + S4 function changes aligned to S2 (prepared, not compiled or deployed).
- [x] S12 / DEF-E4-11 critical: every account-creating path read; public sign-up confirmed open; exact correction prepared (awaits approval).
- [x] `assign_primary_user` scope correction prepared (S13).
- [ ] Remaining S1 verification: blocked account still not exercisable; bypass paths close only when S12, S2-S4, S13 are applied.
- [x] DEF-E4-13: cause found, correction prepared (S14).
- [x] S9, S10, S11 exact text prepared; S15 added (DEF-E4-16).
- [ ] Execute independent cases: done so far T02-06-B PASS, T07-02-B PASS, T07-02-A/C Partial, T19-04-A Partial; DEF-E4-14 fixed. Continue with QA-administrator cases (audit export, role catalogue, T19-04-B/C) next.
- [ ] DEF-E4-15 (profile edits not logged): design a database change for approval.
- [ ] Real hiding for the seven label-only buttons together with S6/S11; three-way verification.
- [ ] Review the 130 hook-dependency warnings for real functional defects.
- [ ] Re-read approve-pre-licensee, bootstrap-break-glass-admin, cert-v2-user-fixtures caller checks (profile-writing paths still unverified).
- [ ] QA sign-in for the four existing QA accounts — waits on owner reset (no replacement accounts).
- [ ] QA-B2 + Institution C — waits on owner creating QA-B2; then approved fit-and-proper row with before/after checks.
- [ ] Institution B, Applicant/Primary/Secondary users, isolation tests, simulated payment, per-activity notification checks (simulated only).
- [ ] Execute the 270 open cases in dependency order (groups 1-7); blocked cases recorded with ID, dependency, defect; target 345/369 PASS; 24 AML/CFT stay Frozen.
- [ ] After each group: tracker + workbook updated with case IDs, defects, features, journeys, regression, emails delivered (actual vs simulated), GO/NO-GO.

## Controlled security remediation (approved 2026-12-02, stopped early at owner's request)
- [x] S12, S2, S3/S4, S13, S6, S10, S11, S15, S9, S14, DEF-E4-15, flagged account: applied; evidence in `.lovable/reviews/e4-b2/results/execution-2026-12-02.md`.
- [x] DEF-E4-20 found and fixed (trusted account labels stamped by backend functions).
- [x] DEF-E4-19 automated test; Save Roles hidden by permission.
- [ ] S7: review every profile reader, write revised policy + impact, show owner; not applied.
- [ ] Full regression, typecheck, build after all changes.
- [ ] Browser checks: Save Roles holder / non-holder, DEF-E4-18 unauthorised user, DEF-E4-15 entry, S9/S11/S6/S13 success paths.
- [ ] Update tracker, workbook, defect register (DEF-E4-20, DEF-E4-21); add 7 qa-s12 accounts to cleanup list.
- [ ] DEF-E4-21: draft in `e4-b2/sql/v4`; STOPPED - needs owner decision on S16 (DEF-E4-22, ended links still grant access) and on the role-assignment guard for the incoming Primary User; then cancelled synthetic tests, apply.
- [x] Scope-transition checklist written (`e4-b2/scope-transition-checklist.md`).
- [ ] S7 final package: classification first pass done (`e4-b2/s7-final.md`); SQL, screen changes, tests, rollback outstanding; apply only after owner's final yes.
- [ ] DEF-E4-23 own-profile "Primary user" label.

## Rodney Bay demo (Sessions 2–3)

## Approved gap-closure programme — 2026-11-25
- [x] Inspect current route guards, package mappings, live authorization functions, private access-letter storage, report enrichment and current monitoring inventory; retain existing holds.
- [x] Close institutional complaint workspace/tracking direct-URL bypass; preserve separate public intake. Seven route-authority regressions passed; authorized internal staff browser opened Complaints successfully. External existing-account browser proof remains below.
- [x] Block canonical applicant/pre-licensee role aliases despite linked licence/profile; existing explicit PPOC exception retained. Access/route/package regression batch: 72/72.
- [x] Default unknown named package modules to disabled; explicitly map all known catalogue modules and live licensing/compliance/executive/payment-supervision aliases; Package C settings browser checked without switching package.
- [x] Resolve findings institution names through caller-scoped examinations; require names in preview/export even for legacy selected columns; deploy generate-report. Reporting regressions: 67/67. Authorized staff generated 13-row report; CSV/PDF downloads verified with 3 Rodney Bay and 10 Meridian findings, OLRAS letterhead.
- [x] Record current gap evidence and phase-by-phase remaining blockers in docs/gaps/2026-11-25-gap-closure-status.md; reproduce correction-save SQL/security impact in .lovable/reviews/application-correction-sql-approval.md.
- [x] Remove raw-table report-preview fallback; apply package + role visibility in Report Library without loading-time exposure; classify every built-in report under canonical permission modules; focused access/reporting suite passed 140 tests after these changes.
- [ ] Apply returned-for-correction save migration and rolled-back tests — ON HOLD by owner decision 2026-11-25 ("Keep it on hold"): exact SQL stays unapplied; do not re-ask or apply without a new owner instruction.
- [ ] Post-licence backend identity restriction and institution-scoped portal capability — blocked: exact security design/SQL approval and earlier institution-access hold; no live permission changes this turn.
- [ ] Disabled-module backend operation gating and package-unavailable behavior — blocked: approved server authorization contract (must not bypass AML freeze or silently redefine reporting scopes); Report Library catalogue filtering is complete.
- [ ] Configure commissioned scanner and verify scheduling/OTP-upload/renewal flows — blocked: scanner service credentials/endpoint, mailbox/OTP-send authorization, eligible authorized licensee journey.
- [ ] Application institutional visibility and Submitted KPI rules — blocked: existing owner hold and definition decision; preserve current applications and records.
- [ ] Post-licence workflow publication, key-person approval/register update, user provisioning/Primary User-change and provisioning-job retries — blocked: authorized maker/checker accounts, operational approvals and per-job retry eligibility; do not fabricate decisions or resend external communications.
- [ ] Prudential assessment/plan completion, return-obligation dates, licence/sector mismatches and missing lead regulators — blocked: responsible officer and verified record-by-record source authority; no business records altered.
- [ ] Recheck methodology/config issues and monitoring database errors — blocked: separately scoped SQL/security approval; AML-related methodology/examination findings remain under AML freeze.
- [x] Report catalogue journey: all 46 reports opened through the normal screen; 44 returned rows, 3 empty ones confirmed genuinely empty for current data, and the executive AI briefing now generates and persists (generator label defect fixed, deployed and re-verified in-app).
- [ ] Approved Persons and Ownership/UBO registers — ON HOLD by owner decision 2026-11-25 ("Keep on hold"): three read-only grants stay unapplied; registers remain unavailable to officers; do not re-ask or apply without a new owner instruction. Proposal retained in .lovable/reviews/report-register-read-approval.md.
- [ ] Remaining report catalogue/KPI reconciliation and official FSRC branding — blocked: agreed KPI populations, official logo, representative ordinary-role validation; do not treat the verified findings export as certification of all reports.
- [ ] Ordinary-role matrix, SMTP rotation/receipt evidence, security release gate and published smoke — blocked: authorized ordinary-user journeys, provider/mailbox evidence and separate freeze/release authorization; no scan or frontend publication this turn.
- [ ] AML-CLOSE-08/09 work — blocked: explicit standing certification/development freeze; protected assessments and policy data untouched.

## St Vincent FSA demonstration readiness — 2026-10-28
- [x] Read-only integrity sampling, current demo-record inventory, authorized Super Admin viewing, proposal review and official regulator research.
- [x] Prepare evidence report and scoped preparation plan; no business records, configuration or application code changed.
- [x] Correct executive default returns widgets to canonical filings; explicit acceptance denominator and unavailable/error handling; historical reports preserved.
- [x] Add regulator/sector/record-created-date Board Pack scope and CSV provenance; authorized Super Admin preview/export verified; 53 targeted tests passed (45 rerun after final correction).
- [x] Keep Rodney Bay as a disclosed non-SVG illustrative example: separate SVG setup cannot be safely isolated through confirmed normal screens without shared configuration changes.
- [ ] Ordinary-role rehearsal and prudential review/approval — blocked: authorized primary-user/returns/prudential/complaints sessions; no independent decision or fabricated lineage.
- [ ] Published-site verification — blocked: separate publication approval; preview changes not published.
- [ ] Reconcile broader supervisory-dashboard populations — blocked: verified intended population definitions; no unrelated dashboard or protected AML changes.

## Monitoring review — 2026-10-28
- [x] Verify all 16 findings against current code and hosted configuration.
- [x] Apply and test nine narrow confirmed fixes; 54 targeted tests and rolled-back trigger regression passed.
- [x] Record nine fixed, two stale and one false-positive cause; no publication or AML certification runs.
- [ ] Registration uploads (#2) — independent fresh verification and recovery implemented; positive browser OTP/upload proof blocked by mailbox access and authorization to send a test OTP.
- [ ] Malware scan dispatch (#9) — atomic enqueue/retries implemented and tested; blocked by missing scanner provider and verified automatic scheduling; no files released.
- [ ] Expired-licence renewal (#10) — approved SQL applied; rollback tests passed for non-staff owner renewal, prohibited statuses, null flags, non-renewal service and mismatched entity; positive browser proof blocked by an authorized licensee session with an eligible expired demo licence/service.
- [x] Supervision menu entries (#13) — DB menu registered, cross-domain/package visibility aligned; both links opened in authorized browser; no role grants.

- [x] Post-licence form lookup uses licence's regulator + chosen service only
- [x] LIC-2026-000166 holder corrected to Rodney Bay entity (approved)
- [x] Fill/save APP-2026-002012/2013/2014 as primary user (no submit/payment)
- [x] Dashboard counts entity-held licences (Active licences = 1)
- [ ] Accept + publish draft, then verify live — blocked: owner action
- [ ] Session 3: prudential assessment figures/ratings and plan activities — blocked: owner decision on who enters them
- [ ] Dashboard counts "in progress" drafts as Submitted — not fixed, awaiting owner decision

## Pre-licensee menu/route audit (2026-10-29)
- [x] Allowed-route list + access message instead of silent redirect
- [x] Licensed-only gating for Information Requests / Supervisory Actions (menu + URL)
- [x] My Institution hidden without approved membership
- [ ] Browser matrix for primary, returns officer, supervisor, admin — blocked: needs those users signed in via preview (pre-licensee done)

## On hold — institution application visibility (owner instruction 2026-10-29)
- [ ] Rodney Bay Primary user sees 0 pre-licensing applications (APP-2026-002011 is linked only by its institution field). HOLD: no changes to the applications list or open-application access, no migrations.
- [ ] Future review: portal capability check ignores the institution it is given (possible access across institutions). Documented only.

## Application status "In Progress" after submission
- [x] Frontend Under Review display/edit lock, staged DB guard, local verify-and-submit guard, tests
- [ ] Apply staged DB change — awaiting user approval (and draft acceptance)
- [ ] Deploy verify-and-submit — awaiting user approval
- [ ] Browser re-check on APP-2026-000163 after deploy
- [ ] On hold (reported only): form_responses / file_uploads owner writes after submission

- [ ] New Credit Union institution: register → licence → post-licence services + renewal check (blocked: no Credit Union renewal service, awaiting user)

## Returns / appeals write permissions (2026-11-26)
- [x] Reproduced: Manage Validations cannot save a rule (HTTP 403, raw "permission denied" toast)
- [x] Cross-checked every direct browser write (52 tables) against live privileges — 7 refused
- [x] Confirmed monitoring #8 "six missing registry entries" is NOT reproducible (23/23 governed writes registered)
- [ ] Apply six INSERT/UPDATE/DELETE grants — ON HOLD by owner decision 2026-11-25 ("Keep on hold"): Returns validation/due-date/form-data/comment/request screens and appeal event logging stay unable to save; do not re-ask or apply without a new owner instruction. Proposal retained in .lovable/reviews/returns-write-grants-approval.md.
- [ ] AI-assessment audit entry: add server-side writer (audit_logs has no INSERT policy) — awaiting approval
- [ ] Re-test Manage Validations save + negative permission case after grants
- [x] Triage 5 monitoring findings: notification array fix deployed; 4 resolved stale with evidence
- [ ] Prove panel-member notification with a fresh appeal referred to a panel (needs a new appeal via browser)
- [ ] AML examinations-list `ended_at` — frozen (AML-CLOSE-08)

## Phase 1 (2026-11-27)
- [x] SEC-03 package settings fail closed (frontend)
- [ ] SEC-09/10/11/12/13/18 backend fixes — blocked: backend functions auto-deploy; needs deployment approval
- [x] SEC-01 TRUNCATE revoke — blocked: database approval (.lovable/reviews/phase1-db-proposals.md)
- [x] SEC-02/04/05/06/07/14/15/16/17/19 — investigated read-only (Phase 1A); proposals in phase1-db-proposals.md
- [ ] Apply DB proposals SEC-01/02/04/05/06/07/14/15/16/19 — blocked: database approval
- [ ] SEC-17 migration-ledger parity — blocked: ledger not readable from sandbox role

## Phase 1A (2026-11-27)
- [x] Network-isolated baseline 37467d92 vs 63d64892e vs HEAD
- [x] SEC-03 scenario tests + unrecognised package value fails closed
- [x] Five permission failures triaged; Board Pack CSV gated, supervisory plan marker fixed
- [ ] User access request review/decide, entity panel, My Institution, payment receipt markers — blocked: no granular permission contract exists (decision)
- [x] Audit logs + web users show load errors instead of empty lists
- [ ] Settings/workflow/form-builder action-level guards — blocked: changes access behaviour; needs decision
- [ ] SEC-03 live browser check — not tested (needs signed-in session; no safe isolated mock)

## Security Remediation Batch 1 (approved 2026-11-27)
- [x] SEC-01 packages A/B/C prepared (no execution)
- [x] F01 Settings route uses configured permission
- [x] F02/F05 Master Configuration guards + error states
- [x] F03/F09 Workflow Designer guards + error states
- [x] F04 Form Builder save/import guards
- [x] F06 Regulator Management error states
- [x] F08 Role Management error states
- [x] F11 Compliance Audit Logs error states
- [x] Permission-decision proposals (access requests, receipts)
- [x] Regression vs e2e1017e2, lint on changed files, diff audit

## Batch 1 closure + SEC-01 Package A prep (approved 2026-11-27)
- [x] Form Builder save/import authorization tests
- [x] Package A regenerated from live privileges; approval pack `.lovable/reviews/sec01/package-a-approval.md`
- [x] Business-rule proposals R1–R7 (not implemented)
- [ ] Package A execution — BLOCKED: awaiting owner execution approval
- [ ] Packages B, C — ON HOLD
- [ ] R1–R7 implementation — BLOCKED: awaiting approval

## Next batch sequence (proposals reused from `.lovable/reviews/phase1-db-proposals.md`)
1. SEC-06 appeal events — governed insert command, actor = auth.uid(); drop reader INSERT policy. Gate: DB approval. No dependencies.
2. SEC-15 prudential maker-checker — reviewer≠submitter, state + version binding, row lock. Gate: DB approval.
3. SEC-02 server package entitlement — `package_feature_enabled` checks in RPCs. Depends on package mapping (done). Gate: DB approval.
4. SEC-04 post-licence identity predicate in `create_application_draft`. Gate: DB approval; keep renewal exception.
5. SEC-05 entity-scoped `has_portal_capability`. Depends on membership/PPOC rule decision. Gate: DB approval.

## Functional testing — Batch 1 (2026-11-27)
- [x] Browser pass of the six Batch 1 modules with writes blocked; results in .lovable/reviews/batch1-functional-results.md
- [x] Fixed missing confirmations: employee Deactivate, fee/fee rule/fee type Delete, regulator Retire
- [ ] Write-action tests — waiting on owner approval
- [ ] Ordinary-role browser tests — waiting on approval for a test user and role grant
- [ ] Batch 2 — waiting on owner instruction

- [x] Batch 1 write testing and closure (2026-11-27)
- [ ] Workflow creation database function broken (D3) — needs approval for a database function change
- [ ] Employee creation always notifies (D6) — needs approval for a backend function change; blocks User and ordinary-role tests

## Batch 1 pending + Batch 2 read-only (2026-11-27)
- [x] Workflow create root cause + fix/rollback pack (.lovable/reviews/workflow-create-fix-approval.md) — awaiting approval
- [x] Employee notification defect analysed — backend change awaiting approval; ordinary-role tests BLOCKED (no authorised account)
- [x] Fee O1 fixed (expression required); O2 not a defect
- [x] Form renderer isolated tests (11)
- [x] Batch 2 read-only sweep (.lovable/reviews/batch2-functional-results.md); fixed Person 360 refusal message and public register false-empty
- [ ] Batch 2 write tests — awaiting grouped approval
- [ ] Consolidated approvals A–C (.lovable/reviews/consolidated-approval-request.md) — awaiting user
- [ ] Public register anon EXECUTE — permission change, held
- [x] 27 Nov: remaining-module read-only sweep (132 pages) + detail tabs; tracker .lovable/reviews/functional-tracker.md
- [ ] 30 Nov / 1 Dec: QA write journeys per module, final regression, readiness status — needs a session started by the user

## Emergency certification (deadline 1 Dec 2026 16:00 IST)
- [x] Phase 0 baseline + consolidated approval request (`.lovable/reviews/certification-phase0-baseline.md`)
- [ ] Awaiting approval: A, B, C, D1, D2, D3, D4, E (all holds and AML freeze unchanged)

## E3 continuation (approved 2026-12-01 11:28 IST)
- [ ] E3-N7: withhold 9 renewal emails, QA check before template check, retry refusal, tests
- [ ] DEF-E3-16: variation source kind + browser retest
- [ ] Lifecycle on LIC-2026-000168: Primary User, services, portal, renewal decision, variation, returns (needs Super Admin session)
- [ ] Independent module journeys (complaints … platform configuration)
- [ ] Tracker + workbook after each group; reconciliation from 3:00 PM IST; report by 3:45 PM IST
- [ ] DEF-E3-16b: variation stage value (approved 11:39 IST) + retest
- [x] DEF-E3-19: propose exact fix + undo so the Approver can see variations (owner asked 11:46 IST); retest after approval
- [x] DEF-E3-19 (conditionally approved 11:52 IST): confirm/ include canonical licence scope check, save SQL + rollback, apply, retest (Approver view + decide, maker refused, analyst/applicant/signed-out refused, out-of-scope direct call refused, persistence, audit, 0 emails)
- [x] Record the seven other licence-page panels with legacy-role checks as separate RBAC defects (no blanket change)
- [x] DEF-E3-39: apply 'own reports only' read rule on saved reports and retest (owner approved 07:09 UTC)
- [x] DEF-E3-54 examination team seeded at creation — applied; examination taken to closure (tracker 08:30 UTC)
- [x] Close-out (owner approved 09:22 UTC): register source-review findings as DEF-E3-75–79, priority tests (portal, fees, planning, correspondence), reconcile workbook, readiness report and defect register
- [ ] Waiting on owner: authorised administrator to create the QA Primary User (DEF-E3-80); decisions on DEF-E3-75, 76, 77, 78, 81, 84 fixes; cleanup of temporary QA roles and sign-up code mechanism after certification
- [x] Final handover (owner approved 09:49 UTC): offline regression, reconciliation, root-cause defect consolidation, backlog, cleanup checklist (not executed), incident and change record; verdict NO-GO
- [ ] Waiting on owner approval: execute cleanup checklist, deactivate QA accounts/roles/assignments and sign-up code capture, resolve pending QA notices (safeguards stay on until then)

### E4 Batch 1 — owner answer 2026-12-01 13:07 UTC (QA accounts)
- [x] Finish notification safety and prove QA account creation cannot send external email (incl. test registrants: b2 origin stamp) — stamp probes + mocked provider tests; live end-to-end run still pending the QA sign-in.
- [x] Give the owner the exact steps to create ONE temporary QA administrator in User Management (`@qa.olras.invalid`, minimum permissions); owner signs in as the existing Super Administrator. The agent does not use the owner's sign-in.
- [ ] Create the remaining QA users from that account through supported screens; privileged grants needing Super Administrator are done by the owner.
- [ ] After functional certification: block the temporary QA administrator, revoke its sessions and permissions.
- Do not modify existing administrator accounts, standard role definitions or authentication mechanisms.

## E4 execution list (owner approved 2026-12-02 07:03 UTC)
- [x] S5 execute + verify (grants snapshot, rolled-back tests, zero unintended changes)
- [x] Flagged test Super Administrator (agent-test+ffde361b@example.com): removal package + rollback, prepared only; record missing grant-audit entry as a separate security defect
- [x] S12 final package: remove bootstrap email rule, server-only provisioning mark (not user-settable), app sign-up stops sending a role, compile functions, privileged-account report
- [x] S2/S3/S4 corrected coordinated package (portfolio dates, self-scope, all role sources, all write paths, shared last-Super-Admin lock on every removal path, full rollback incl. S1 trigger)
- [x] S6 revised package (institution/role/staff/separation/NULL fail-closed) + synthetic refusal tests
- [ ] S7 review of every profile-read policy and backend listing/search/detail/export path (held until S2)
- [x] S9, S10, S11, S13, S14, S15, DEF-E4-15 exact changes + rollback (prepared only)
- [x] Compile all proposed backend functions; one consolidated approval document with independently approvable items
- [x] T02-06-B: check against original acceptance criteria, correct status (now Partial)
- [ ] Functional cases in owner priority order (Master Configuration ... reports and audit logs); PASS only on exercised journeys
- [ ] Permission-based button hiding where backend already enforces the permission
- [ ] Regression, typecheck, build; tracker/workbook totals; report with actual results
- [x] Parked 2 Dec: diagnose role editor module tick box; S13 regulator correction; S7 rewrite; compile S7/S10/S11/S13/S15; DEF-E4-15; consolidated approval document; workbook; full regression
- [x] Institution scope = ALL regulators (owner 2 Dec): files changed; re-compile sec_actor_covers_entity and test a multi-regulator institution
- [x] Role assignment key = `assign_role` (owner 2 Dec): S2 v3 changed, key test added.
- [x] DEF-E4-18 role editor tick-box and DEF-E4-19 activity-log filter: fixed, retested in the browser.
- [ ] Waiting on owner: item-by-item decision on `e4-b2/consolidated-approval-v4.md` (S12 first); reset of the four QA staff accounts; QA-B2.
- [ ] After S2 approval: hide "Save Roles" for users without assign role; browser multi-regulator journeys (need a two-regulator QA institution and QA officers with regulator assignments).
- [ ] Owner decision: narrow the "Internal staff can read profiles for triage" rule (S7 cannot).
- [ ] Cleanup list addition: QA role `QA-E4 Application Review Clerk`.

## Coordinated S16 + DEF-E4-21 (approved 2026-12-02 15:16 IST)
- [ ] S16 final text in `e4-b2/sql/v5` (26 routines, 8 read rules, shared current-link rule); cancelled behaviour tests for every changed routine; storage rule for licence certificates reviewed.
- [ ] DEF-E4-21: new dedicated "assign Primary User" permission (owner choice 15:21 IST; no role holds it until the owner grants it) in catalogue + database; command requires it plus strict scope; predefined portal role resolved internally; both membership stores reconciled; two-session test; apply together with S16.
- [ ] DEF-E4-23 own-profile label from an active Primary User link; tests.
- [ ] Regression tests DEF-E4-20/21/22/23; full suite; S7 final package; independent functional cases.

## Functional completion, batches A-G (approved 2026-12-02 10:17 UTC; 80% functional / 20% security)
- [x] Reconcile workbook, tracker and open-case inventory to 77 / 33 / 8 / 227 / 24 (IDs and criteria untouched).
- [x] Verify which sessions actually work: none available to the agent (named sign-in refused; automatic sign-in is a genuine institution account, not used). Waits on owner: sign in to the preview as a QA account, or send the request from a workspace admin/owner account.
- [x] Signed-out / public cases: all already PASS; the rest need a staff or applicant read-back.
- [ ] DEF-E3-67 fix made (Raise signal form); browser retest with a Conduct Analyst session, then T15-04-A.
- [ ] Batch A: 33 Partial cases -> PASS where prerequisites exist.
- [ ] Batch B (01, 02 staff, 19), C (02 portal, 03-08), D (09, 10, 12-14), E (15), F (16-18), G (Blocked, retests, 26 journeys).
- [ ] Held criteria only: T02-03-A/B/C (DEF-E4-21), Primary-change variant of T02-02-*, ended-access refusals (S16); S7 visibility cases never PASS while behaviour breaks criteria.
- [ ] Security 20%: S16 tests (26 routines, 8 rules, certificate storage), dedicated Primary User permission + replacement, S6 amendment, S7 preparation; one consolidated approval request.
- [ ] After each batch: workbook, tracker, defect register, evidence updated; report with IDs, new passes, defects fixed/retested, journeys, totals.
- [ ] Owner actions (single checklist in the approved plan): reset 4 QA accounts, QA-B2, regulator assignments, grant new permission.
- [ ] QA sign-in route chosen by owner (2 Dec 10:34 UTC): a workspace admin/owner sends the next message; then sign in as each existing QA account in turn (never the genuine account, no new accounts). Re-checked after the answer: named sign-in still refused for the current requester.
- [ ] Conduct Analyst: no current QA account holds the role (QA-E1 Analyst inactive since cleanup); DEF-E3-67 retest and T15-04-A wait on the owner assigning it to an existing QA account.

## Offline pass while QA sign-in is restored (approved 2026-12-02 10:41 UTC)
- [x] S16 behaviour tests: 26 routines, 8 read rules, licence-certificate rule, officer/Super Administrator branches (cancelled statements, 2 Dec).
- [ ] DEF-E4-21: dedicated "assign Primary User" permission + replacement rewrite, tested; S6 amendment aligned.
- [ ] One coordinated change set with undo; apply only if safety conditions pass, else one consolidated request.
- [ ] S7 final package (not applied).
- [ ] Screen-side defect fixes with tests: DEF-E3-81, DEF-E3-46b, DEF-E3-49, same-group display defects.
- [ ] Execution queue for the 268 open cases (markdown + workbook sheet).
- [ ] Full regression + build.
- [x] Conduct Analyst candidate identified: QA-E4 Analyst (not assigned).

## Stabilization after migration 0046 (2 Dec 11:30 UTC)
- [x] DEF-E4-21 + "Assign Primary User" permission + S6 amendment applied (0046); deviation DEF-E4-25 recorded; live text verified; rollback written and checked in a cancelled transaction (not executed).
- [x] Frontend gate + permission catalogue entry; no role granted.
- [x] Two-session replacement test; eight-routine line review; 268-case execution queue; DEF-E3-49 message.
- [ ] No Primary User replacement and no decision on the waiting "Primary User change" request until S16 is applied (owner instruction, not a technical block).
- [ ] S16: tests complete; waits on owner approval to apply (consolidated-approval-v5, item 2).
- [ ] Consolidated approval to prepare: DEF-E4-24 (complaint attachment routine uses a non-existent "staff" role), DEF-E3-46b (delivery evidence lists inbound messages), certification-runner execute right on the shared routine, three date-blind onboarding displays.
- [ ] S7 final package (SQL, screens, tests, rollback) - not applied.
- [ ] Navigation icon `ChartNetwork`: one-row fix prepared (consolidated-approval-v5, item 6); waits on owner approval.
- [ ] Functional execution: waits for a working QA sign-in; start with the 33 Partial cases (`e4-b2/execution-queue.md`).

## 2 Dec 2026 round 2 (containment and continuation)
- [x] Primary User containment prepared and tested, not applied - waits on owner approval (item 1).
- [x] DEF-E4-24 correction prepared and tested (two variants) - waits on owner approval (item 4).
- [x] DEF-E3-46b screen fix + rule tests; routine change prepared - waits on owner approval (item 5); browser retest queued.
- [ ] S7 final package: statements, screen changes, authorization tests, rollback still to write.
- [ ] Owner decisions: DEF-E4-26 (second Primary via account creation), legacy admin acceptance in complaint attachments, Conduct Analyst assignment, QA sign-in.
- [ ] Functional queue (268 cases): waits on a usable QA session.

## 2 Dec 2026 round 3 (approved items applied)
- [x] Primary User hold applied (0047) and read back.
- [x] S16 (0048-0051) + certificate rule (0052) applied; post-deployment matrix passed.
- [x] DEF-E4-24 scoped correction applied (0054) after a 20-case cancelled test.
- [x] DEF-E3-46b routine applied (0053); menu icon row corrected, CI icon check passes.
- [x] DEF-E4-26: account-creation route fixed, deployed, rule tests added.
- [ ] DEF-E4-26 membership-store rule: prepared and tested, waits on owner approval (consolidated-approval-v6, item A).
- [ ] Lift the Primary User hold: waits on item A, its companion change to the request-approval routine, and the certificate download check.
- [ ] Certificate download check and browser retests (DEF-E3-46b, DEF-E3-49, DEF-E3-67, DEF-E4-24): wait on a QA session.
- [ ] S7 final package: statements, 58 screen readers, authorization tests, rollback - still to write; not applied.
- [ ] Functional queue (268 cases, 33 Partial first): waits on a workspace admin/owner session or QA password resets.
- [ ] Owner: Conduct Analyst / Conduct Supervisor assignments and regulators for QA staff; decide the two Primary memberships at Apex Commercial Bank.

## 2 Dec 2026 round 4 (functional priority reset: 90% functional)
- [x] Signed-out pass: T03-01-B executed (Partial); module 07 signed-out criteria already covered earlier.
- [x] DEF-E3-81 and DEF-E3-80 fixed on screen with rule tests; browser retest waits on a QA session.
- [ ] QA session: owner signs in to the preview as qa-e4-admin@qa.olras.invalid and sends the next message, or a workspace admin/owner sends it. Then run Batch A (33 Partial) and onward, three cases per feature, workbook update every 10-15 cases.
- [ ] Owner: reset the four QA staff passwords; QA-B1 responsibilities (checklist section C); Conduct Analyst / Conduct Supervisor on QA-B1 only - no access to genuine FSRA records.
- [x] Plan record: submit / approve / return / start / complete / cancel and history (RC-09 remainder); browser retest waits on QA prudential sessions (two people).
- [ ] Next screen fixes while waiting: DEF-E3-69, DEF-E3-27 confirmation message.
- [ ] Next consolidated request (backend): DEF-E4-27, DEF-E3-84, DEF-E3-17; membership one-Primary rule (v6 item A) still waiting. S7 and DEF-E4-26 get no further effort unless they block a case.
- [ ] Daily management report; targets 130 / 190 / 245 / 300 / 345 reported against actual results.

## 2 Dec 2026 round 5 (QA Security Administrator session)
- [x] T19-04-A PASS; DEF-E4-15/16 closed by browser retest; access sweep recorded (EV-E4-20).
- [ ] DEF-E4-28 (/applications, /payments open without permission) and DEF-E4-29 (change buttons for view-only settings access): screen fixes.
- [ ] Waits on other QA sessions: Supervisory Plan retest (two prudential users), DEF-E3-80 retest, T19-04-B/C, T02-05-C, Batches B-G. Owner: password resets, QA-B1 responsibilities, sign in to the preview as each account.

## Round 6 — QA permission matrix (2 Dec 2026 13:40 UTC)
- [x] QA role and permission assignment matrix saved (`.lovable/reviews/e4-b2/qa-assignment-matrix.md`); nothing assigned.
- [x] DEF-E4-28 and DEF-E4-29 fixed, tested and retested in the browser as qa-e4-admin (EV-E4-21).
- [ ] Owner: apply the matrix checklist (QA-B1 regulator on officer/analyst/supervisor/approver, added roles on all five, password resets), then sign in to the preview as each account in turn.
- [ ] Owner decision: fee setup (module 08) has no narrow existing role; name the "QA-B2" record or confirm QA-B1 only; name an existing institution-side QA identity for module 07 and applicant/Primary User steps.
- [ ] Functional execution with each account as it becomes available: Partial cases first, then defect retests (DEF-E3-81, DEF-E3-80, DEF-E3-49, DEF-E3-46b, DEF-E3-67, DEF-E4-24, certificate download).

## Round 7 — owner decisions of 2 Dec 2026 13:44 UTC
- [x] Fee steps, QA-B2 pointer, institution-side account findings and isolation rule saved (`.lovable/reviews/e4-b2/qa-execution-prerequisites.md`).
- [ ] Owner: assign QA-B1 and the matrix roles, reset the four passwords, then sign in to the preview as officer / analyst / supervisor / approver in turn (named sign-in is refused for the agent).
- [ ] Owner: sign in to the preview as qa-s12-probe-1 or qa-s12-prelicence for applicant and pre-licence cases.
- [ ] Owner answer pending: first Primary User of the QA institution (re-enable qa-e3-reg1, one portal account via the normal screen, or keep waiting).
- [ ] Owner (administrator with fee rights): QA-B1 Licence Fee and QA-B1 Application Fee USD at /admin/fees.

## Round 10 follow-ups (2 Dec 2026)
- [x] Institution portal cases with qa-e3-primary: 5 new PASS, 4 moved to Partial; records updated (85/32/7/221/24).
- [x] DEF-E4-30 Web Users listing fixed; [ ] institution tab browser retest (needs an account with Licence Holders access).
- [x] DEF-E4-31 draft leak fixed on screen; [ ] server read rule (addendum in consolidated-approval-v6.md) waits on owner approval.
- [ ] DEF-E4-32 Activity Logs actor name.
- [ ] QA-B1 post-licence services and return setup: steps in qa-execution-prerequisites.md; wait on an authorised configuration account.
- [ ] Staff-side steps (access request review, correspondence reply, returns review): wait on the four QA staff accounts.

## Stabilisation and security closure (approved 2026-12-03)
- [x] Item 1: close test and timing routines to ordinary accounts; verify effective and inherited rights and a refused call.
- [ ] Item 2: correspondence draft read rule (DEF-E4-31) applied (0056); browser retest as QA Primary User waits on a QA session.
- [ ] All-regulators sweep: inventory done (EV-E4-29); Web Users listing fixed; shared scope rules + 43 functions wait on staff regulator assignment and approval of v7 items 5/5b.
- [x] v7 item 1b applied (0057): two routines closed to ordinary accounts; rights read back, signed-out calls refused; signed-in call and browser regression pending a QA session.
- [x] Deep security scan re-run and reconciled (EV-E4-29 addendum): 13 Critical code findings (7 issues DS-1..DS-7) + 5 database Criticals open; fixes await per-item approval.
- [x] Web-user deletion recoverable and repeatable; failure forced at every stage in tests; audit-link change in package v7 item 4 (awaits approval).
- [x] Primary User integrity read-only check (no Apex change, containment kept).
- [ ] AML/CFT critical security check only (freeze kept).
- [x] Lint baseline (approved): rules unchanged, no new violations, no automatic expansion, CI checks independent.
- [ ] QA access and cross-regulator prerequisites - waits on owner (QA staff sign-ins, QA-B2, QA-B1 setup).
- [ ] Functional blockers: complaint filing fixed; three stale; workflow final approval and health monitor need a staff/worker run.
- [ ] Re-run both security scans; every Critical fixed or contained.
- [ ] Package v7 items 3-7 with exact statements, impact, rollback (separate approval).
- [ ] Tracker and workbook reconciled from browser evidence; regression after each group.

## Security closure v8 (owner approval 2026-12-03 09:19 UTC)
- [x] DS-6 applied (0058) incl. alternate path; signed-in + screen verification pending QA session.
- [x] D2 / D3 applied (0058) incl. listing routine; screen verification pending QA session.
- [x] D1 applied (0058); scanner still flags structure; screen verification pending.
- [x] DS-3 / DS-4 deployed with unit tests; live positive/negative pending QA officer; cross-regulator pending QA-B2.
- [x] DS-5 deployed with unit tests; live check pending QA session.
- [x] DS-1 deployed (send-notification server-only; fp-declaration-notify); screen check pending QA session.
- [x] DS-7 applied (0059) + submission gate; trace recorded; 35 rows untouched; browser check pending.
- [x] DS-2 package written (consolidated-approval-v8-ds2.md) - awaits owner approval; nothing applied.
- [x] Staff regulator report written (53 accounts; EV-E4-30) - awaits owner decision; no assignment made.
- [ ] Both scans + regression after each group; evidence EV-E4-30.
- [ ] Signed-in negative calls + browser regression for 0057 routines (Fixed - Verification Pending).

## Round of 2026-12-03 09:56 UTC (plan approved)
- [x] DS-2 stage 1 (0060) and stage 3 (0061) applied; signed-out refusals verified.
- [ ] DS-2: verify stages 1-3 with a QA account that has two-step on, then apply stage 4 (direct API enforcement).
- [x] Code fixes: N2 sanitiser, N4 screening record check, N6 per-return check, backend-to-backend caller token (deployed; signed-in checks pending).
- [ ] Correspondence refresh after reply (shared invalidation helper).
- [x] Public complaint filing success in browser (T15-01-C Partial, EV-E4-31).
- [ ] Browser verification with qa-e3-primary and qa-s12-probe - owner chose "workspace owner grants it"; retry named sign-in.
- [ ] QA configuration roles on qa-e4-admin (needs a granting session), QA-B1 services/forms/returns/fees, QA-B2.
- [ ] Blockers: workflow final approval, Institution 360, notifications, Web User deletion live run.
- [x] Consolidated package v9 (N1, N3, N5, N6 database part; C = v7 items 3-7) written - awaits owner approval.
- [ ] S7: statement, screen changes, tests, rollback still to write.
- [ ] Primary User integrity report.
- [ ] Local pipeline run (5 jobs); GitHub run reported separately.
- [ ] Reconcile fresh deep scan; tracker, workbook, defects DEF-E4-49..54, evidence EV-E4-31.

## Round 13 open items (3 Dec 2026)
- [x] N3, N6, N5 applied (0062); signed-out refusal verified.
- [ ] Signed-in refusal + screen checks for N3/N5/N6, DS-1..DS-7, DEF-E4-50/52/54/55 — waits on a QA session (owner signs in to the preview as the QA account, or a workspace owner/admin sends the request).
- [ ] QA configuration roles and QA-B1/QA-B2 data through the screens — waits on a qa-e4-admin session.
- [ ] Workflow final approval, Institution 360, notification checks in the browser — waits on QA staff sessions.
- [ ] Reconcile the deep scan started 10:24 UTC when it ends.
- [ ] S7: record-bound lookups, screen changes, tests, rollback; then approval package.
- [ ] N1, package v7 items 3-7, DS-2 stage 4 — wait on owner approval.

## Bulk intake controls (plan approved 2026-12-03 11:2x UTC)
- [x] DEF-E4-56 restriction kept (regulator scope over the person's institution); Fixed - Verification Pending.
- [x] DEF-E4-57 Step 1: service + screen on Application Management Import; no role granted; complaint permission never restored.
- [ ] DEF-E4-58/59 Step 2: dry-run the corrected SQL in a cancelled transaction, report results, then wait for owner's final approval before applying.
- [ ] Signed-in positive / negative / cross-regulator uploads (QA staff session; QA-B2 for cross-regulator).
- [ ] In parallel: DS-2 stage 4 SQL, N1, S7 package, Primary User integrity re-run, functional blockers.

## Stabilisation round approved 2026-12-03 11:52 UTC
- [x] Item C one Primary User per institution (0064) - screen check waits on QA staff session.
- [x] Item B / N1 access-request account matching (0065) - screen check waits on two QA staff sessions.
- [ ] Item A second sign-in enforcement - SQL core prepared; outstanding: routine guard list (1,218), backend gate (90 functions), QA account chosen by owner 12:08 UTC: qa-s12-probe-1 (switch the check on only for the test, off again afterwards).
- [ ] Item D S7 profile visibility - SQL, screens, tests, rollback still to write; deployment held for regulator assignments.
- [ ] Item E all-regulators shared rules - prepared; deployment held for regulator assignments.
- [ ] Reconcile the deep scan started 11:53 UTC when it completes.
- [ ] Browser verification of every Fixed - Verification Pending item - waits on QA sessions (`e4-b2/qa-analyst-checklist.md`).
- [ ] Institution 360 Regulatory history error - needs a staff session to reproduce.
- [ ] New scan findings (12:07 UTC): caller-chosen notification recipients and file extraction path (code, in progress); screening provider "verified" flag, complaint duplicate confirmation with view-only permission, staff guidance bundled for external users (to assess; database parts need approval).

## Security closure execution (approved 2026-12-03 13:18 UTC)
- [x] DS-2 stage 4 central gate, storage and live-update rules, 86 backend functions gated (0069); no account switched on.
- [x] DEF-E4-61 (0066), classification routine (0067), DEF-E4-62 (0068), DEF-E4-63, DEF-E4-65, DEF-E4-66.
- [x] Routine sweep part 1: 38 internal routines closed (0070).
- [ ] Routine sweep part 2: 15 screen-called + 79 helper-checked + 323 read-only candidates (package v12 group R).
- [ ] 48 open scan warnings: W-FN (code, no approval needed) next; W-DB / W-DYN / W-CFG wait on approval of package v12.
- [ ] S7 exact text and screen list; item E waits on regulator assignments by a person.
- [ ] Fresh deep scan reconciliation; signed-in checks in `e4-b2/qa-analyst-checklist.md` section 5 - wait on a QA session.
- [ ] GitHub pipeline result - not readable from here; owner to confirm the run for the pushed commit.

## Licensing lifecycle fixes (approved 2026-12-04 05:04 UTC)
- [x] Change 0071: server form requirements, RFI respond right, single editability rule, repeat-submit guard, dormant payment rules (DEF-E4-68..71); self-test passed and rolled back.
- [x] Approval service returns gate detail; readiness panel on the application page; submission service reports unanswered required forms.
- [x] Repair and undo statements for APP-2026-002022 written, not applied - waits on owner approval.
- [ ] Browser run of the eight scenarios with QA accounts - waits on a QA session (applicant, officer, approver on QA-B1).
- [ ] Licence type label is not refreshed when classification changes without a new label - owner decision.

## Security remediation of 2026-12-04 (approved plan)
- [x] Assess all 84 code and 67 database findings against current code and live database (EV-E4-33).
- [x] Apply independent fixes: change 0074, six record checks, dispatcher record scope, test-send, logs, connection test, printout.
- [x] Package v13 P01-P10 applied as change 0075 (Fixed - Verification Pending; signed-in checks wait on QA sessions).
- [ ] Package v13 P11, P12 - wait on owner decision.
- [ ] Feature-change decisions (registration codes, notice wording edits, credential email, file link, acknowledgement, assessment start) - wait on owner.
- [ ] Reconcile the fresh deep scan when it completes; full regression result.
- [ ] Signed-in verification of today's fixes - waits on QA sessions.

## Security closure 4 Dec 2026 (approved plan)
- [x] DEF-E4-76 provider address list with second-person approval (change 0076, backend + Settings panel).
- [x] P05, P08, P09 and two Critical findings exercised by authorization tests (change 0077, rolled back).
- [x] W-CFG part (4 internal settings tables staff-only) and W-DYN registry guard (change 0078).
- [x] Acknowledgement no longer created or updated by readers; AI assessment start needs edit or workflow-action.
- [ ] Final package v14 (item E, P11, P12, S7) - waits on owner approval.
- [ ] Registration code session binding, set-password link, files through checked function - wait on owner go-ahead and a QA browser round.
- [ ] Signed-in browser verification of all Fixed - Verification Pending items - waits on QA sessions.
- [ ] Fresh deep scan - must start after this round's changes are saved.

## Final security closure 4 Dec 2026 (approved plan 08:26 UTC)
- [x] Consolidated signed-in QA checklist delivered first.
- [x] E: staff regulator assignment sheet (no automatic assignment; scope change stays unapplied).
- [x] P11: complaint tracking by access code with a transition for complaints without a code.
- [x] P12: examination and finding read by supervision domain (security only; AML/CFT freeze kept).
- [ ] S7 (reader map verified, no screen switched yet): record-checked profile look-ups; switch all 58 readers; narrow the read rule only after verification.
- [ ] Registration codes: uniform answers and 24-hour registration check done; session binding of the code not started (needs publish coordination).
- [x] One-time set-password link in place of an emailed temporary password.
- [ ] File downloads through the checked function with revocable grants.
- [x] Prudential threshold read rule (0081). Workflow notice wording restriction - not started.
- [ ] W-DYN refusal tests done (EV-E4-35); notification-recipient test not started.
- [ ] Second sign-in enforcement verified on a controlled QA account - waits on a QA session.
- [ ] Full regression, second deep scan, reconciliation of every Critical, High and Warning, GO/NO-GO report.

## Final security closure (approved 2026-12-04 09:33 UTC)
- [x] Commit outstanding work; published-site compatibility list (`e4-b2/results/ev-e4-36/publish-switch-over.md`).
- [ ] S7: shared lookup live (0083), 29 name reads moved; ~22 picker/list/institution reads remain; rule tightening waits on item E and QA name checks.
- [x] Downloads: access re-checked on every open; no signed links from the app.
- [ ] After publish: apply `sql/v14/post-publish-switch.sql` (blocks direct link creation), remove 30-second link branches, set registration binding to required.
- [x] Registration codes bound to the requesting browser (0082; transition accepts codes from the published screens).
- [x] Workflow notices: plain-text rewording on configured notices only; recipients from configuration.
- [ ] Notification-recipient test (no real email) and second sign-in check on one controlled QA account before sign-off.
- [x] Reconciliation written (`ev-e4-36/finding-reconciliation.md`): 8 Critical fixed-awaiting-scan; 37 Warning fixed, 3 contained, 22 open.
- [ ] One full regression + typecheck + build + lint + final deep scan.
- [ ] Update QA checklist, tracker, final GO/NO-GO. Item E stays undeployed.
- [x] P0 New Application overwrite: server always creates a new application, merge-only saves, wizard rebuilt per application (0085; database proof 0086).
- [ ] P0 follow-up: QA browser pass of the seven scenarios; publish so the live screen matches; APP-2026-002015 recovery awaits approval; inactive sectors still selectable.

## Functional completion: Sessions 1 and 2 (approved 2026-12-04 12:37 UTC; master = OLRAS_Master_Certification-E3.xlsx; QA analyst does signed-in browser runs)
- [ ] Batch 1 Licensing spine (04, 06, 08, part 03): read open cases, fix confirmed defects, targeted tests, QA retest sheet.
- [ ] Batch 2 Platform configuration (01, 19 config): same loop.
- [ ] Batch 3 Users and access (02, 19 audit): same loop; Primary User replacement stays held.
- [ ] Batch 4 Institution records (03, 05): same loop.
- [ ] Batch 5 After the licence (06, 07): same loop.
- [ ] Batch 6 Connected services (16, 17): same loop; no real email.
- [ ] Batch 7 One consolidated regression (full suite, typecheck, build, lint baseline).
- [ ] Tracker + workbook updated per batch (IDs unchanged; PASS only on QA browser evidence).
- [ ] Remaining modules 09, 10, 12-15, 18 afterwards; module 11 Frozen.

## Payment workflow end to end (approved 2026-12-07 14:10 UTC; plan: .lovable/plan/payment-workflow-end-to-end-2026-12-07.md)
- [x] P1 Trace remaining paths (post-licence pay step, provisioning queue, notices, penalties).
- [ ] P2 Gateway configuration: tables, commands, Payment Settings screen, key-saving function.
- [ ] P3 Payment attempts: mode, gateway stamp, gateway status and Finance status kept separate.
- [ ] P4 Offline: existing methods + wire transfer, proof before acceptance (application, post-licence, penalty).
- [ ] P5 Online: provider-neutral start/confirm; unavailable until a provider is configured and tested.
- [ ] P6 Submission eligibility rule in every entry point (separate from settlement and Finance verification).
- [ ] P7 Finance review: Payment Details, Verify / Mark as Not Received, discrepancy hold on confirmed payments (no second charge), regulator scope.
- [ ] P8 Institution creation only on approval + full Finance verification; exactly once.
- [ ] P9 Notices (email + in-app, no duplicates) and history.
- [ ] P10 Tests, browser journeys, evidence report, provider dependencies.
- Status 2026-12-07 (stopped at the owner's credit check-in): database rules applied (0087, 0088) and checked in rolled-back runs, except the Finance decision by a regulator-scoped officer, which was refused in the test (likely the draft application carries no regulator) - investigate first. Offline dialog now submits the declaration after proof. NOT started: Payment Settings screen, key-saving and gateway functions, payer mode step (simulated Pay Online still on screens), verify-and-submit still asks for a completed payment, Finance review screen changes (old dialog still shows Reject), "Approved - Awaiting Payment Verification" label, penalty payments (no institution-facing penalty screen exists), unit tests, browser journeys, catalog.json entry for fee_management.verify_payment, AGENTS.md rule.

- [x] Registration: unchecking "Same as Mailing Address" clears the copied address fields

## EV-E4-39 isolated run, Batches B to G (approved 2026-12-09)
- [x] Review declaration: cause confirmed in the browser (automatic step save overwrote the acceptance), fixed in this draft, verified before and after offline payment and in fresh sign-ins.
- [ ] Review declaration on post-licence forms: fix applied; browser check waits on D-ISO-13 and D-ISO-15 (no post-licence request can be created by an institution Primary User here).
- [x] T04-04-C corrected to Partial; T08-02-B receipt refusals evidenced (stays PASS).
- [x] Proposed database and security changes P1 to P4 prepared with rollbacks; not applied - wait on separate approval.
- [ ] Batch B: 2 of 41 cases run (T01-01-B PASS, T01-06-B Partial). Next: T01-03-B, T01-05-B, T19-03-A.
- [ ] J04 rejection and withdrawal: need a new workflow version that allows Reject and a new application.
- [ ] Batches C to G: not started.
