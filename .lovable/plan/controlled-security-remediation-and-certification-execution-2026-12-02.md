# Controlled security remediation and certification — execution order

Your instruction is read as approval to execute. This is the order of work, not a new design; approving it lets me start at once.

## Rules that stop a package
Each package runs only if its prechecks pass, its undo script is confirmed against the live state, and the applied text matches the approved file. A failed precheck or verification stops that package only; it is reported and unrelated work continues. Each package is applied, verified and recorded on its own.

## 1. S12 — public sign-up (first)
1. Recompile the final statement and the affected account-creating functions in a cancelled test.
2. Confirm the email-based Super Administrator bootstrap rule is gone and that sign-up data supplied by a user cannot set role, type, regulator or institution.
3. Snapshot current definitions, apply, deploy the affected functions.
4. Verify with synthetic QA records: public registration, pre-licence registration, employee creation, Primary User provisioning. Check zero unauthorised privileges and zero real emails.

## 2. S2 / S3 / S4 — role and account authority
1. Two-session concurrency test for last-Super-Administrator protection, before applying.
2. Apply S2 (dedicated "assign role" permission, protected roles Super-Administrator-only, all-regulators scope, no self-elevation), then deploy S3/S4 function changes.
3. Hide "Save Roles" for users without the permission; test both a holder and a non-holder.
4. Deliver the administrator scope-transition checklist. No regulator is assigned automatically to any genuine account.

## 3. S6 and S13
Apply after S2. Keep all-regulators rule, institution restrictions and maker-checker separation. Browser verification with a synthetic two-regulator institution runs as soon as the QA accounts and QA-B2 exist; until then those cases are recorded as waiting, with backend verification only.

## 4. S7 — narrow staff-wide profile visibility
1. Read-only review of every profile reader: policies, database functions, service-role functions, searches, detail screens, exports.
2. Write the revised policy that replaces the unrestricted staff rule (Super Administrator global; others by permission, regulator and institution), with minimal-field name lookups where screens only need a name.
3. Show you the exact policy and impact assessment. S7 is not applied until you confirm that text.

## 5. Remaining packages
S9, S10, S11, S14, S15 and DEF-E4-15: run prechecks, apply, verify, one at a time. S10 makes no historical retries. S8 stays deferred.

## 6. Flagged test Super Administrator
Confirm both legitimate Super Administrator accounts work, then remove all privileged assignments from agent-test+ffde361b@example.com. Account, blocked status and history are kept; no deletion, reactivation or sign-in. Recorded in the security audit log.

## 7. Defects and regression
- Automated test for DEF-E4-19 (rapid filter changes, stale response ignored).
- Signed-in unauthorised-user tests for DEF-E4-18.
- Full regression, typecheck and build after all changes.
- Continue independent functional cases and defect fixes alongside the packages.

## 8. Reporting
Tracker, workbook and defect register kept consistent. The report lists what was executed, security defects closed, functional defects fixed and retested, case IDs completed, new totals against 77 / 33 / 8 / 227 / 24, and regression results.

## Unchanged restrictions
No real emails, real payments, publishing, scheduler activation, scanner bypass, AML/CFT changes or changes to unrelated genuine records. No replacement QA accounts. CI checks untouched.

## Still needed from you
- Reset of the four existing QA staff accounts.
- Creation of QA-B2.
- Confirmation of the S7 policy text once shown.

## Technical details
- Package files: `.lovable/reviews/e4-b2/sql/v3/` (each with a rollback file) and proposed function changes in `.lovable/reviews/e4-b2/proposed/`.
- S14 and S9 statements are not in `sql/v3/`; their text is located and compiled as the first step of section 5.
- Database and preview share one instance, so each applied package takes effect on the test server immediately.
- Order of dependency: S12 → S2 → S3/S4 → S13 → S6 → S7 → S9/S10/S11/S14/S15/DEF-E4-15 → flagged account.
