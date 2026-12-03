# Security closure — execution order

The project is still in plan mode, which blocks every change. Approving this switches to build mode and execution starts at step 1 with no further planning round.

## Where things stand (read today, 13:15 UTC)

Latest completed deep scan: 13 Critical code findings, 1 Critical database finding, 99 warnings, 29 informational. Dependency and connector scans are clear. That scan started before the last two fixes were saved, so some entries are out of date.

| Critical finding (scan) | Count | Status |
|---|---|---|
| Second sign-in check can be skipped (DS-2 stage 4) | 5 | Server record exists; enforcement on data, files, routines and backend functions prepared, not applied |
| Caller-chosen email recipient or wording (DEF-E4-60, send path, complaint updates) | 3 | Fixed and deployed after the scan started; re-scan and signed-in check pending |
| Invited account claimed by email (N1 / DEF-E4-49) | 1 | Database rule applied (0065); sign-up confirmation setting still to verify |
| File extraction trusts a stored path | 1 | Fixed and deployed after the scan started; re-scan pending |
| Screening provider "verified" flag (DEF-E4-61) | 1 | Open, needs a database change |
| Complaint duplicate confirmation with view-only access (DEF-E4-62) | 1 | Open, needs a database change |
| Staff guidance reachable by external users (DEF-E4-63) | 1 | Open, screen change |
| Classification impact routine builds commands from input (database) | 1 | Caller restricted (0058); command building itself not yet rewritten |

## Execution steps

1. **Second sign-in enforcement (DS-2 stage 4).** One central gate that runs before every data and routine request, refusing a signed-in session whose account requires the check and has not passed it. Only the challenge, verification, status and sign-out calls are exempt. This replaces editing 1,218 routines one by one. First action: confirm the central gate can be installed here; if it cannot, fall back to the prepared per-table rule plus generated per-routine guard. Add the same rule to file storage and to live updates. Add one shared check to all 90 backend functions, before any full-rights access, exempting only the two code functions. Super Administrators are not exempt. No account is switched on; with none switched on the gate changes nothing for current users.
2. **Email paths.** Re-read the direct send path, the queued-email path and complaint-update path against the current code; close whatever still lets a signed-in caller choose recipient, subject or wording, using the existing trusted-caller rule.
3. **DEF-E4-61.** Protect the "verified" flag and verification fields on screening connections so only the server verification routine can set them.
4. **DEF-E4-62.** Require the complaint duplicate-review permission, not view, to confirm or dismiss a duplicate pair, in the rule and in the routine.
5. **DEF-E4-63.** Load staff-only guidance only for staff; external users never receive it.
6. **Classification impact routine.** Replace input-built commands with a fixed allow-list of table and column names.
7. **N1 remainder.** Verify the sign-up confirmation setting and the invitation path; correct if an unconfirmed sign-up can still occupy an invited address.
8. **Routine and function sweep.** Finish the catalogue review of routines callable by signed-in or signed-out roles and the 90 backend functions for missing permission, institution or all-regulators checks; close each gap with the shared authority routines; record each in the defect register.
9. **Warnings.** Assess all 99 individually: fix, or record why it is intended (for example public reference lists), with evidence. Nothing is suppressed without a written reason.
10. **Verification.** Signed-out and direct-call refusal tests for every change; migration self-tests inside rolled-back transactions for positive, negative, cross-regulator, cross-institution and self-elevation cases; full regression, typecheck, build, lint baseline, permission parity; both scans re-run and every finding reconciled.
11. **Records.** Defect register, tracker, EV-E4-31, roadmap, one QA checklist for signed-in checks, and the closure report with GO or NO-GO.

## Approval covered by approving this plan

Database changes for steps 1, 3, 4 and 6. Each is saved with its exact text, self-test result and rollback before the next begins; rollback never re-opens access.

## Stays in one separate approval package (exact text, impact, rollback)

- **S7 profile visibility** — narrows which staff and institution users can see other people's profile details today; screens that list people depend on it.
- **All-regulators shared scope (item E)** — 45 active staff have no regulator assignment; applying it removes their access to institution records, and assigning regulators automatically is prohibited.
- Package v7 items 3–7 as already listed.

## What I cannot close alone

- Signed-in positive and negative checks: opening a named QA session has been refused three times. Fixes stay "Fixed — Verification Pending" until a QA analyst runs the checklist or a session is granted.
- GitHub pipeline result: not readable from here; local results are reported separately.
- A GO needs zero Critical findings on a fresh scan plus those signed-in checks. Until both exist the report will say NO-GO with the exact remaining items.

## Safeguards kept

No change to business records, genuine accounts, regulator assignments, role grants, Apex memberships or Primary User containment. Bulk intake stays off. AML/CFT functional freeze stays; security-only changes there. No external emails. No second sign-in check enabled for anyone.

## Technical details

- Central gate: a pre-request function for the Data API role (role-level setting, then configuration reload), calling `second_factor_satisfied()`; exempt list `second_factor_satisfied`, `second_factor_revoke_current` and signed-out public routines.
- Storage and live updates: restrictive policy on `storage.objects`; restrictive `second_factor_required` policy on tables published for live updates.
- Backend functions: `_shared/secondFactor.ts` gate with the caller's own token; exempt `send-registration-otp`, `verify-registration-otp`.
- DEF-E4-61: BEFORE UPDATE/INSERT trigger on `integration_connections` (same pattern as `trg_profiles_protect_privileged_columns`).
- DEF-E4-62: write policy and routine on `complaint_duplicate_pairs` keyed to the duplicate-review permission through `sec_has_permission`.
- Classification: `classification_dependency_impact` rewritten with a static mapping and `format('%I')` over allow-listed identifiers only.
- Migrations continue from 0066, one group per item.
