# EV-E4-31 - round of 3 Dec 2026, 09:56-10:15 UTC

No QA session could be opened this round (named sign-in refused: only a workspace owner or admin may open a session for a named account; saved QA sign-ins were cleared). No genuine account was used. Signed-in checks below are therefore PENDING.

## Deep scan reconciliation
The scan that finished at about 09:50 UTC ran on the save before "Security closure v8", so it does not judge DS-1, DS-3 to DS-7 code. 20 Critical code findings + 1 database Critical (D1 structure flag). New: DEF-E4-49 to DEF-E4-54. A fresh deep scan on the current save was started at 09:57 UTC.

## Changes applied
| Defect | Change | Evidence obtained | Still to verify |
|---|---|---|---|
| DEF-E4-44 DS-2 stage 1 | 0060: `auth_second_factor_sessions`, `second_factor_satisfied`, `second_factor_revoke_current`, `second_factor_record` (backend only). `verify-registration-otp` and `send-registration-otp`: for sign-in codes the email and session come from the caller's verified token; code claimed atomically; one code = one session; 12 h expiry; sign-out revokes. App reads the server check, browser storage no longer counts. | Rights read back (table: no client rights, no client rules; record routine backend only). Signed-out and anonymous-key calls: verify 401, send 401, record routine 401 permission denied, check routine 401, table 401. Registration `checkOnly` path still answers 200. 11 unit tests. Build clean. | Full sign-in with a QA account that has two-step on: code accepted once, second session refused, expiry, sign-out revocation |
| DEF-E4-44 DS-2 stage 3 | 0061: two-step cannot be switched off by a session that has not passed the check (profiles and pre-licence accounts). Review correction: the approved draft tested the database role name, which never matches inside an owner-rights routine; the guard now relies on the server check only. | Triggers read back | Attempt to switch off from a password-only session refused |
| DS-2 stage 4 (direct API enforcement in `has_permission`, backend gate, restrictive table rules) | NOT applied: held until stages 1-3 are verified with a QA account that has two-step on, as planned | - | - |
| DEF-E4-50 (N2) | Correspondence message display now passes through a trusted sanitiser (allow-list of composer formatting; links forced to open safely) | 10 unit tests incl. unquoted event attributes, script, iframe, form, javascript: links. Build clean. | Thread with formatted message on screen |
| DEF-E4-52 (N4) | `fp-screening-run`: the assessment must be readable by the caller's own session before any privileged read | Deployed; signed-out 401 | In-scope run and out-of-scope refusal with a QA officer. Note: the public declaration page and the monitoring sweep call this function without a user session and were already refused by the permission gate before this change (pre-existing; logged) |
| DEF-E4-54 (N6, function part) | `resubmit-return`: named return must be readable by the caller (403 `RETURN_OUT_OF_SCOPE`) | Deployed; signed-out 401 | Own return resubmits; other institution's return refused. Database part in package v9 |
| Backend-to-backend | `evaluate-return-prudential` now forwards the caller's own token to `generate-return-analysis`, which re-checks permission and that return for that caller. No backend credential is used as an identity. (`resubmit-return` already forwarded the caller's token.) | Deployed | Analysis row appears after a QA return submission |

## Browser verification
- T15-01-C (public complaint intake, persistence): filed through the seven-step public form in a browser, respondent "cannot find the business" (no genuine institution linked). Screen: "Complaint lodged successfully", reference CMP-2026-000135, tracking access code shown. Read back: complaint `submitted`, 1 respondent, 1 tracking credential; two notices queued, both stamped QA origin (held; no email). Result: **Partial** - the case also requires inspection by the next authorised staff role. Files: `submit.py`, `7_before_submit.png`, `8_submitted.png`, `complaint-out.txt`.
- DEF-E4-38 (filing with one respondent): success path now exercised on screen.

## Not done this round
- Browser checks as qa-e3-primary and qa-s12-probe (no session).
- QA configuration roles, QA-B1/QA-B2 setup (needs a session able to grant roles; self-grant is blocked by design).
- Workflow final approval, Institution 360, notification and Web User deletion live checks (need staff sessions).
- S7: still not ready (58 readers classified; statement, screen changes, tests, rollback not written).
- Primary User integrity: last read-only result (EV-E4-29 section 5) stands; not re-run.

## Approval package
`consolidated-approval-v9.md` (Files: `OLRAS_E4_Consolidated_Approval_v9.md`): N1, N3, N5, N6 database part; C = v7 items 3-7; B (S7) not offered.

## Totals
85 PASS / 33 Partial / 7 Blocked / 220 Not tested / 24 Frozen (369).

## Addendum 10:12 UTC - second deep scan (ran on the save that includes "Security closure v8", not this round's changes; scanner status "incomplete")
- 22 Critical code findings, 1 database Critical (D1 structure flag); dependency and connector scans clear.
- No longer reported: DS-6 forged complaint quality review (DEF-E4-47).
- Still listed with their original 09:03 text, which describes code that has since changed (for example the return evaluation finding cites the gate without the per-return check that is now there; the email finding ignores the 403 `DIRECT_EMAIL_SERVER_ONLY` branch): DS-1 (3), DS-3/DS-4 (3), DS-5, DS-7. An incomplete scan carries earlier findings forward without re-examining them, so these are neither confirmed fixed nor confirmed open by this scan. They stay Fixed - Verification Pending.
- New 10:11: second sign-in bypass for role assignment (DS-2 family; stage 4 will close the direct path), return resubmission (function part fixed this round, after the scanned save; database part = package v9 N6).
- DEF-E4-55 (Critical, was Warning): `fp-ai-media-ingest` processed any named individual. Fixed and deployed 10:13 UTC: the individual must be readable by the caller's own session (403 `INDIVIDUAL_OUT_OF_SCOPE`); signed-in check pending.

## Local pipeline run (10:05-10:12 UTC) - local only; GitHub's own run not confirmed
typecheck pass; build pass; RBAC parity, namespace and centralisation oracles pass; tests 249 files / 2,197 pass; lint baseline first failed on two new violations in the sign-in code, corrected, re-run pass (7,066 existing against 7,068 recorded).

## QA session
Second attempt at 10:11 UTC to open a session for qa-e3-primary was refused again: the request must come from a workspace owner or admin.

## Addendum 10:41 UTC - third deep scan (status "complete"; scanned the save at commit a984a028, i.e. before commit 4c3b3a47 which holds N3/N5/N6 migration 0062)
Result: 13 Critical code findings (was 22), 59 Warnings; database 1 Critical (D1 structure flag, caller check in place), 38 Warnings; dependency and connector scans clear.

No longer reported at Critical: correspondence active content (DEF-E4-50), prudential detection routine (DEF-E4-51), fit-and-proper screening (DEF-E4-52), workflow suggestion writes (DEF-E4-53), return resubmission (DEF-E4-54), media screening (DEF-E4-55), return prudential evaluation (DS-4), forged complaint quality review (DS-6). Absence from a scan is not signed-in verification: all stay Fixed - Verification Pending.

Still reported at Critical (13):
| Finding | Count | Item | Reading against current code |
|---|---|---|---|
| Second sign-in check skipped (PortalRoute, RouteGuards, SupervisoryEnterpriseRoute, returnsRoutes, AuthContext role assignment) | 5 | DS-2 | Text still says the browser value is trusted; AuthContext now asks `second_factor_satisfied`. The remaining true part: data routines and policies do not themselves require the second factor = DS-2 stage 4, not applied (awaiting QA 2FA end-to-end test and approval of exact SQL). OPEN until stage 4. |
| Signed-in user can send custom email (send-notification) | 2 | DS-1 | First-seen 09:03 text unchanged; current code returns 403 `DIRECT_EMAIL_SERVER_ONLY` for non-server callers. Fixed - Verification Pending. |
| Return analysis written for another return (generate-return-analysis) | 2 | DS-3 | Current code calls `refuseUnlessReturnReadable`. Fixed - Verification Pending. |
| File extraction reads any upload (document-extract) | 1 | DS-5 | Current code applies `fileScopeDecision` via caller session. Fixed - Verification Pending. |
| Applicant can mark fees as paid (complete_or_get_application_payment) | 1 | DS-7 | Simulated payments are now labelled and fail production gates (0059); the routine still completes a payment without a provider event in non-production by design. Contained - Verification Pending (production refusal not exercisable here). |
| Invited account claimed by email (entity_access_request_decide) | 1 | N1 / DEF-E4-49 | OPEN - package v9 N1 awaiting approval. |
| Bulk intake creates applications in another person's name (bulk-intake) | 1 | DEF-E4-56 (new) | OPEN - confirmed in code: gate is `complaint_management.create`; `applicant_email` is resolved to any profile and inserted with the service role, no check that the caller may act for that person or institution. Needs an owner decision on who may file on behalf of whom. |

Findings were not marked fixed in the scanner: verification is pending.
Totals unchanged: 85 PASS / 33 Partial / 7 Blocked / 220 Not tested / 24 Frozen (369).

## Addendum 10:55 UTC - DEF-E4-56 bulk intake (owner decision 10:49 UTC: "Staff covering that institution")
- Change: `bulk-intake` names another person only for a Super Administrator or when `sec_actor_covers_entity` holds for that person's institution (`profiles.licensee_id`); a person with no institution, an uncovered institution, a failed coverage check and an unknown email are all refused with one identical message. Rows with no email, or the caller's own email, are filed under the caller as before. Rule in `supabase/functions/bulk-intake/onBehalf.ts`; 7 tests in `src/test/security/bulkIntakeOnBehalf.test.ts`.
- No database change. No existing application altered.
- Status: see deployment and call results below; signed-in permitted/refused check pending a QA staff session - Fixed - Verification Pending.
- Deployed 10:51 UTC (source sha256 073ac608b3ade478f07d153b3e4eef7f3fab75160f8946923c1c9d9ca880d212). Signed-out call: HTTP 401; anon-key call refused (see below). Build entry 10:50:11Z "build OK"; 7 new tests pass.

## Addendum 11:30 UTC - DEF-E4-57 applied; DEF-E4-58/59 prepared, not applied
Owner decisions 10:59-11:17 UTC: keep the DEF-E4-56 restriction; reuse Application Management "Import"; grant it to no role; never restore the complaint permission; Step 2 SQL needs final approval.

DEF-E4-57 (permission mismatch) - Fixed - Verification Pending
- Before: service gate `complaint_management.create` (held by 14 roles); screen route `application_management`; buttons labelled `application_management.import` (held by no role).
- Now: service gate `application_management.import`; the three screen actions sit inside `PermissionGate` for the same permission. No role grant made, so only a Super Administrator can use bulk intake.
- Deployed 11:26 UTC, source sha256 030b4c54349f595a55aaad18e3b89c7036617363784bdf31c36406f991b0daac. Signed-out and anon-key calls: 401. Build "build OK" 11:25:39Z. Tests: bulkIntakePermission (3), bulkIntakeOnBehalf (7) pass. RBAC parity OK. Lint baseline: no new violations.
- Not checked: signed-in refusal for a complaint-only officer and a permitted Super Administrator upload (no QA session).

Read-only findings that shape Step 2 (11:00-11:28 UTC)
- Bulk intake is disabled for all six workflow types (`bulk_intake_enabled=false`), so no batch can be committed today; `audit_logs` holds no `application.bulk_intake` entry and no application has an assigner.
- Normal creation (`create_application_draft`) requires an approved registration handoff; classification and regulator come from the registration.
- Approve/reject is set only by `perform_workflow_transition`, `perform_final_workflow_approval`, `reject_application_action`; all insert `approval_actions`; only the second publishes `app.workflow_actor_id`; none checks the filer or the applicant. No historical approve/reject by an application's own applicant (2 self-withdrawals only).
- NEW, affects the approved SQL: 11 of the 12 approved registrants have no `profiles` row (pre-licensee accounts live in `pre_license_users`) and none has an institution. The commit routine in the approved plan checks `profiles` and would refuse them; under the owner's rule (no institution = ordinary staff refused) only a Super Administrator could ever file for them. Step 2's commit routine is therefore held; the maker-checker guards and the actor resolver change are independent of it.
- No TEST super administrator account exists to run the cancelled-transaction fixtures; the dry run was not executed.

DEF-E4-58 (atomic audit, officer/applicant/institution/authority) and DEF-E4-59 (maker-checker on every decision path): OPEN - exact SQL in `.lovable/plan/bulk-intake-step-1-approved-and-corrected-step-2-for-final-a-2026-12-03.md`; nothing applied. Containment: feature disabled for every workflow type and usable only with Import (no role).

Totals unchanged: 85 PASS / 33 Partial / 7 Blocked / 220 Not tested / 24 Frozen (369).

## Addendum 12:00 UTC - DEF-E4-59 separation rule applied (owner choice: "Separation rule only")

Applied: migration `drizzle/migrations/0063_def_e4_59_application_decision_separation.sql`. Rollback: `.lovable/reviews/e4-b2/sql/v11/def-e4-59-rollback.sql` (guards are never dropped; nothing is granted).

- `applications.filed_by` (nullable, set only by backend at creation, immutable - `trg_application_filed_by_guard`). 60 applications, 0 with a filer, none updated (max `updated_at` 10:31:45 UTC, before the migration).
- `application_decision_separation(app, actor)`: refuses the applicant and the filing officer (Super Administrator included); refuses an unidentified actor when a filer is recorded.
- `trg_application_action_separation` (BEFORE INSERT on `approval_actions`, action types approve / reject, application rows only) and `trg_application_status_separation` (BEFORE UPDATE OF status on `applications`, to approved / rejected). Covers `perform_workflow_transition`, `perform_final_workflow_approval`, `reject_application_action` and any other path.
- `workflow_resolve_actor` now publishes the resolved actor (`app.workflow_actor_id`) so service-role decision calls are attributable.
- Not affected: submit, withdraw, save comment, return for correction, information request, resubmission, routing.
- `perform-workflow-action` returns 403 `MAKER_CHECKER` with a plain message; `bulk-intake` stores `filed_by` when filing for another person. Both deployed. Bulk intake still disabled for all six workflow types; no role holds Import.

Verification (in-migration self-test; a failed assertion would have aborted the migration; no probe persisted):
T1 unrelated officer passes; T2 unknown actor passes when no filer recorded; T3 applicant refused by rule; T4/T5 applicant refused recording approve / reject; T6 applicant refused on status change via published backend actor; T7 `filed_by` cannot be changed; probe application status unchanged. Read-back: three triggers enabled; 0 approval actions created in the window.

Pending: signed-in browser checks (officer approves normally; applicant/filer refused) - needs a QA staff session. Filer-specific refusal cannot be exercised with live data while bulk intake is off. Status: DEF-E4-59 Fixed - Verification Pending. DEF-E4-58 (atomic bulk audit) remains open, contained by the disabled feature.

## Addendum 12:20 UTC - items C and B applied; A and E prepared; reconciliations

Item C / DEF-E4-26 - APPLIED, migration `0064_def_e4_26_single_primary_membership.sql`. Trigger `trg_single_primary_membership` (insert; update of status, role, institution, person, end date; per-institution advisory lock shared with the replacement routine). In-migration self-test: T1 second approved Primary refused (PRIMARY_USER_EXISTS); T2 existing holder's row editable; T3 a row of the institution with two legacy Primary records editable; membership count unchanged. Apex rows untouched. Rollback: `sql/v8/def-e4-26-single-primary-membership.rollback.sql`. Status: Fixed - Verification Pending (screen check).

Item B / N1 / DEF-E4-49 - APPLIED (corrected per owner note 11:52 UTC), migration `0065_n1_def_e4_49_access_request_account_matching.sql`. New `entity_access_request_resolve_account` (service_role only; called inside the decision routine): exactly one profile; active; confirmed, undeleted, unblocked sign-in with the same address and no duplicate sign-in; ownership proof = current link or approved membership in the same institution, or a passed emailed sign-in code (`login_2fa`). A sign-in without an institution profile is refused (ACCOUNT_NOT_ELIGIBLE). No account -> APPROVED_PENDING_PROVISIONING, nobody attached; nothing consumes that status to attach later (checked: only the four request routines reference the table). Request fields cannot change after submission (no client write rule; routines only). In-migration self-test: T1 no account -> none; T2 linked account resolved for its own institution; T3 same account refused for an unrelated institution; T4 inactive refused; T5 missing address refused (11 eligible linked accounts exist, so T2/T3 ran). Previous text: `sql/v11/n1-entity_access_request_decide.before.sql`. Status: Fixed - Verification Pending (needs two staff sessions).

Item A - PREPARED, NOT APPLIED: `sql/v11/item-a-second-factor-enforcement.PREPARED-NOT-APPLIED.sql`. Outstanding before it can be applied: guard list for 1,218 client-callable owner-rights routines that bypass the shared checks; backend gate across 90 functions; QA account with the check on (owner question open).
Item E - PREPARED, NOT APPLIED: `sql/v11/item-e-all-regulators-shared-scope.PREPARED-NOT-APPLIED.sql`. Item D (S7): not advanced this round. Item F: on hold.

Staff count reconciliation (live, 12:05 UTC): 71 accounts, 66 active; 55 are staff (51 active); 2 Super Administrators; 1 has a regulator on the profile; 4 hold a regulator scope; 3 hold a portfolio; 49 non-Super-Administrator staff hold no regulator scope (45 active). The earlier "50 of 54" counted staff without a regulator on 2 Dec; today it is 51 of 55 including the 2 Super Administrators, or 49 of 53 excluding them.

Primary User reconciliation (live): 92 institutions; 17 with a current Primary User; 18 current records; one institution with two (Apex, contained).

Critical findings, scan of 10:41 UTC (13 code + 1 database), grouped by defect - none closed on age alone:
- Second sign-in decided in the browser: 5 findings (c48cbe, fd8ecf, 9e9832, df4e21, 9a65f4) = DS-2 stage 4 / item A. OPEN, prepared. No account has the check on.
- Direct email sending: 2 findings (ff0c4a, 95db58) = DS-1. Fixed and deployed; signed-out refusal verified; signed-in refusal NOT verified -> Fixed - Verification Pending.
- Return analysis: 2 findings (cbe025, a658e0) = DS-3. Same status.
- File extraction: 1 (5a66e9) = DS-5. Same status.
- Bulk intake on behalf: 1 (388ede) = DEF-E4-56/57. Same status; feature off.
- Invited account: 1 (357eb0) = N1. Fixed today; Verification Pending.
- Fees marked paid: 1 (bb4f78) = DS-7. Routine read today: refuses in production, labels `simulated`. Contained; Verification Pending.
- Database: 1 (a3ab1d) classification impact routine, caller check added in 0058; structural flag remains.
A new deep scan was started at 11:53 UTC (before today's 0064/0065), result pending.

QA session: `--user` sign-in for qa-e4-admin refused a third time (workspace admins and owners only). No browser case executed. Totals unchanged: 85 PASS / 33 Partial / 7 Blocked / 220 Not tested / 24 Frozen.

## Addendum 12:25 UTC - deep scan of 11:53 UTC reconciled (ran on code before 0064/0065)

13 Critical code + 1 Critical database; 61 Warnings. Compared with the 10:41 scan:
- No longer reported: direct email with caller HTML (ff0c4a), return analysis x2 (cbe025, a658e0), bulk intake on behalf (388ede), fees marked paid (bb4f78). Recorded as "not re-reported"; they stay Fixed - Verification Pending until signed-in checks.
- Still reported: second sign-in x5 (item A, open); invited account 357eb0 (fixed by 0065 after the scan started); send-notification queue path 95db58 (OPEN, not yet examined this round); file extraction 5a66e9 (re-worded: stored path taken from a caller-insertable row).
- New: DEF-E4-60 caller-chosen recipient/wording through the event dispatcher (c62de3, 2167a1); DEF-E4-61 screening provider "verified" flag writable by settings editors (9e96a6); DEF-E4-62 complaint duplicate confirmation allowed with view-only permission (9f3e2c); DEF-E4-63 staff guidance bundled into the manual page for external users (242188).

Fixed and deployed 12:20 UTC:
- DEF-E4-60: `dispatch-notification-event` strips recipient, template, wording and complainant fields from signed-in callers' requests and honours a request-named address only for trusted server callers (workflow action functions call it with the server credential and are unaffected). Test `src/test/dispatchCallerControlledFields.test.ts`; 30 related tests pass. Side effect to verify with a staff session: fit-and-proper determination and scheduled-report notices fired from a screen no longer reach an individual named only by address in the request.
- DS-5 follow-up (5a66e9): `document-extract` opens the stored object with the caller's own storage rights. To verify: legitimate extraction by staff still works.
Signed-out call refused. Signed-in checks pending. DEF-E4-61, 62 need database changes (approval); DEF-E4-63 and 95db58 open.
