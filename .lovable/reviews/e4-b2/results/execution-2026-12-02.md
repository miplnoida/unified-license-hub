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
