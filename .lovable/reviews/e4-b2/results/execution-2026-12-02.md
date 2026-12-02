# Security remediation execution - 2 Dec 2026 (08:50-09:20 UTC)

Stopped early at the owner's request (credit check-in). Everything below is what was actually executed.

## Applied and verified
| Package | What ran | Verification |
|---|---|---|
| S12 sign-up | migration 0037 (exact file text); marker in create-web-user, approve-pre-licensee | Cancelled compile test with 8 synthetic sign-ups; undo matched live. Outsider API probes: staff/institution role requests became applicant, marker cannot be set, privilege self-change refused. Browser: pre-licence account creation (QA code capture on, then off) and employee creation. Bootstrap email rule gone. |
| DEF-E4-20 (found by S12 verification) | The server marker is written AFTER the account row exists, so the sign-up routine never sees it; first QA employee was labelled applicant/primary. Fixed in create-web-user and approve-pre-licensee: trusted type and role label are stamped server-side after the authorization gate. SQL unchanged. | Second QA employee created through the screen: analyst / employee, correct roles. approve-pre-licensee path NOT exercised. |
| S2 | migrations 0038-0040 (line-identical to file apart from comments and one block order) | True two-session test before applying: second session waited 6.2 s for the first to release the shared lock, then removing the last Super Administrator was refused. Undo file corrected (profile protection now restores the live text). 19 signed-in refusal checks as QA administrator all refused. |
| S3 / S4 | create-web-user, toggle-user-status, manage-web-user deployed | Included in the 19 checks (status, reset, edit, delete, create without regulator, protected role, institution out of scope). |
| Save Roles | Hidden unless role_management.assign_role; "Edit roles" row action follows the same key; regulator choice added to Create Employee | Source test added. Browser check as holder / non-holder NOT run. |
| S13 | migration 0041 | Undo matched live. Only the earlier "Admin only" refusal was reached. |
| S6 | migration 0044 (authority rule + review + decide; helpers already identical from S2) | Undo matched live. Only unknown-request and direct-call refusals checked. |
| S10 | one settings row: overdue notice in-app only | Row now {in_app}; no historical row touched. |
| S11 | migration 0045 | Undo matched live. Non-finance staff and applicant refused. Finance-staff and payer success paths NOT exercised. |
| S15 | migration 0042 | QA Security Administrator now reads 889 events; applicant reads 0. |
| DEF-E4-15 | migration 0043 | Trigger present. No profile edit made afterwards, so no entry observed yet. |
| S9 | send-correspondence deployed | Callers without send permission refused at the existing gate; the new source and recipient rules were NOT reached by any test. |
| S14 | dispatch-notification-event deployed | QA-origin event at 09:17:51 produced no in-app notice for genuine staff; 3 withheld entries logged. Before S14, today's QA activity created 5 in-app notices each for 4 genuine staff accounts. |
| Flagged account | Super Administrator row removed from agent-test+ffde361b@example.com | Two operational Super Administrators remain; account, block and applicant role kept; activity-log entry written. Sign-in as the two genuine accounts not performed. |

## Not done
- S7: no review, no policy text. Not applied.
- Full regression not re-run. Only the RBAC folder and the new activity-log test ran (86 passed).
- DEF-E4-18 signed-in checks: API only (applicant refused on save/delete/assign); no browser check.
- Primary User provisioning through the screen: QA administrator has no access to institutions.
- Browser multi-regulator journeys: need regulators assigned to QA accounts by a Super Administrator.
- Tracker, workbook and defect register not updated; totals unchanged at 77 / 33 / 8 / 227 / 24.
- Administrator scope-transition checklist not written.

## Emails
Actual: 0 (no outbox rows since 08:40 UTC). 13 QA-origin queue rows dispatched in-app only.

## New defects
- DEF-E4-20 fixed (above).
- DEF-E4-21 open: assign_primary_user sets the previous Primary User's account type to 'applicant', which is not a valid account type, so replacing an existing Primary User fails. Pre-existing; left as approved.
- Observation: pre-licence QA accounts have no profile, so they are not in the QA identity register.

## Synthetic accounts created (cleanup list)
qa-s12-employee (mislabelled applicant/primary, kept as evidence), qa-s12-employee-2, qa-s12-prelicence, qa-s12-probe-1..4 - all @qa.olras.invalid. QA role "QA-E4 Application Review Clerk" now has two holders.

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

### Regression 11:19-11:40 UTC (after the button label and Primary User screen changes)
- Full suite: 2,091 passed / 0 failed (233 files). Typecheck: clean. Production build: succeeded.
- Lint: fails with 7,055 existing problems (historical debt, untouched by instruction); in the three files changed today only existing `any` findings appear, none on the changed lines.
- CI scripts: RBAC parity, namespace aliases, authorization centralization, atomic authorization, runtime ownership, traceability pass. Navigation-icon check fails on `nav_sup_portfolio_intelligence -> ChartNetwork` (existing since September, not touched). Database-backed CI checks (pgTAP, psql verifiers) were not run - they need a local database reset.
