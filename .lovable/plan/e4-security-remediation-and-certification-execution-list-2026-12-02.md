# E4 security remediation and certification - execution list

This mode cannot change the database or project files, so nothing below has been executed yet. Approving this list starts the work in the order shown. Only S5 is executed; every other security package is prepared for your item-by-item approval.

## Confirmed in this turn (read-only)

Unexpected Super Administrator `agent-test+ffde361b@example.com`
- Created 30 Nov 2026 08:01:36 UTC, email auto-confirmed, no invitation, email-and-password identity only.
- Provisioning source: server-side metadata reads `created_by: lovable-agent`, `thread_id: main`. It was created by earlier automated testing, not through User Management or public sign-up.
- Roles: `applicant` at creation; `super_admin` added 6 seconds later (08:01:42) in the legacy role table. No entry in the current role-assignment table. Profile shows applicant, no regulator, no institution.
- Last sign-in: never recorded; zero active sessions. Blocked until the year 2126.
- Audit history: one entry, 08:01:57 UTC, creating the "QA-E1 Workflow" registration workflow. No audit entry records the Super Administrator grant itself.
- It is one of three accounts holding Super Administrator (with `rohit@` and `super_admin@mishainfotech.com`), and the only `@example.com` account. Not used and not changed.

S12 inputs
- The bootstrap Super Administrator setting has no stored value today, so the email rule is currently inert, but it would activate the moment a value is saved. It will be removed from the sign-up routine.
- The public sign-up call in the app passes a caller-chosen role.
- Account-creation paths found: public sign-up, pre-licence registration, pre-licence approval, create-web-user, break-glass bootstrap, certification fixtures.

S5 inputs
- Execute is currently granted to signed-in users, the backend service, the certification runner and the sandbox reader; not to signed-out visitors.
- Legitimate callers: pre-licence registration and approval (backend service) and the role-seeding trigger (runs with owner rights, unaffected by the restriction).

T02-06-B
- Recorded evidence states expired-code and lockout were not covered. It will be checked against the original acceptance criteria in the workbook and restated as Partial unless those criteria exclude both.

## Execution order

1. S5 - controlled execution (approved)
   - Snapshot existing grants to the evidence folder.
   - Apply the reviewed restriction: remove execute from signed-in users; keep backend service.
   - Rolled-back tests: signed-in call refused; backend call succeeds; role-seeding trigger still seeds.
   - Verify pre-licence registration reaches the seeding step at the safe test boundary (no real email), and confirm zero unintended row changes by before/after counts.

2. Flagged test Super Administrator - removal package (prepared only, not executed)
   - Confirm both legitimate Super Administrator accounts are operational (active, not blocked, current role entries).
   - Snapshot the flagged account's role entries; list every effective source of its authority (legacy role table entry found; current role-assignment table, profile role and dynamic roles re-checked).
   - Exact removal statement for the Super Administrator entry only, with rollback restoring the identical row.
   - Blocked status, account record and audit history preserved; no deletion, no reactivation.
   - New security defect recorded: the Super Administrator grant left no audit entry.

3. S12 - final package for execution approval (highest priority)
   - Confirm the server-only provisioning mark cannot be supplied at sign-up or changed later by an ordinary user, with a negative test.
   - Sign-up routine: role and account type honoured only for server-marked provisioning; all other sign-ups become applicant or pre-licence registrant. Remove the bootstrap email rule entirely; Super Administrator is granted only by the existing break-glass function and the Super-Admin-only assignment path.
   - Add the server mark to create-web-user and pre-licence approval; this is the S12/S3 dependency, so S12 ships the mark and S3 builds on the same file version.
   - App sign-up call stops sending a role.
   - Compile every affected backend function; rolled-back tests for applicant registration, pre-licence registration, employee creation and Primary User provisioning.
   - Read-only report of all privileged accounts and any unexpected assignments.

4. S2 + S3 + S4 - corrected coordinated package
   - Portfolio checks use effective-from, effective-to and active status.
   - Self-assignment of portfolios and self-expansion of scope refused.
   - Authority resolved across canonical, dynamic, legacy and profile-based roles; obsolete profile role references cannot retain removed privileges.
   - Guards on every insert, update and delete of role assignments, covering assignment, removal, reactivation and role-definition edits.
   - Invalid, missing and duplicate role identifiers rejected.
   - Last-Super-Administrator protection uses one shared lock taken by every privilege-removal path (role removal, deactivation, expiry, account blocking, role-definition edits), not a lock on the target account; verified with a two-session test.
   - S3 validates all authority before any account is created; S4 protects privileged targets with operation-specific permissions.
   - Full executable rollback including S1 trigger restoration. Strict regulator scope kept; no regulators auto-assigned.
   - All functions compiled.

5. S6 - revised package
   - Target membership and requested role validated against the request's institution; staff and protected accounts excluded; requester, reviewer and decider all distinct; institution-level restrictions and regulator scope; missing institution rejected; all checks fail closed on NULL; submission and provisioning paths reviewed.
   - Cross-institution and cross-regulator refusal tests on synthetic QA data, rolled back.

6. S7 - review every existing profile-read policy and every backend listing, search, detail and export path; restate the package as a replacement of over-broad access rather than an added policy. Held until S2 and the regulator transition are ready.

7. S9, S10, S11, S13, S14, S15 and DEF-E4-15 - exact changes and rollback per your stated conditions, prepared only. DEF-E4-15 audit entry: actor, target, changed field names, timestamp; no passwords, tokens or field values that are sensitive.

8. Functional certification, in parallel
   - Restate T02-06-B per the acceptance criteria.
   - Real permission-based button hiding where the backend already enforces the same permission.
   - Priority order: Master Configuration, Regulatory Management, Roles & Permissions, Form Builder, Workflow Designer, Fit & Proper, Primary User provisioning, Regulatory Returns, supervisory plan creation, examination and corrective actions, complaints and conduct signals, reports and audit logs.
   - A case passes only on an exercised browser journey with a persisted outcome; rendering, source reading or regression alone never counts.
   - Diagnose and fix frontend-only causes for: Primary User provisioning, Fit & Proper, supervisory plan creation, returns, payment visibility, examination closure, conduct signals, permission preservation.
   - Execute every independent case reachable with the QA administrator and signed-out browser; record case ID, evidence and actual outcome; move on when blocked.
   - Full regression, typecheck and build; CI and assertions unchanged.

9. One consolidated approval document listing every package as an independently approvable item, issued only after all proposed backend functions compile.

10. Report (actual results): S5 results, final S12, corrected S2/S3/S4 and S6, flagged-account removal package, cases executed, defects fixed, totals, regression, owner dependencies.

## Restrictions kept

No unapproved database change (S5 only), no backend deployment, no real email or payment, no publishing, no scheduler activation, no scanner bypass, no genuine record changes, no AML/CFT work, no CI or assertion changes, no explicit-any work. The flagged test account is not used or altered.

## Owner dependencies

- Separate approval to execute the flagged-account privilege removal once the package is delivered.
- Reset of the four existing QA staff accounts; creation of QA-B2.
- Item-by-item execution approval for S12, then S2/S3/S4, S6 and the rest once delivered.
