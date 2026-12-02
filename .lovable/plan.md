# Execution order for this cycle (369-case certification)

This is a work order, not a new strategy. Plan mode stops me from changing files, running browser journeys or preparing packages, so approving this starts the work below immediately.

## 1. Security packages ready for your review now

Exact statements and undo files, not applied, in `.lovable/reviews/e4-b2/sql/v2/`:

| Item | Defects | Statement | Undo |
|---|---|---|---|
| S2 Role authority (strict scope, operation-specific permissions, protected roles Super-Admin-only, older role list closed) | DEF-E4-01, 02, 12 | `s2-role-authority.sql` | `s2-role-authority.rollback.sql` |
| S5 Portal defaults closed to signed-in users | DEF-E4-09 | `s5-seed-portal-defaults-revoke.sql` | `s5-seed-portal-defaults-revoke.rollback.sql` |
| S6 Access-request review and decision (permission + strict regulator scope) | DEF-E4-06 | `s6-entity-access-request-authority.sql` | `s6-entity-access-request-authority.rollback.sql` |
| S7 Scoped account visibility | DEF-E4-03 | `s7-profiles-read-for-user-admins.sql` | `s7-profiles-read-for-user-admins.rollback.sql` |

Summary and expected effects: `.lovable/reviews/e4-b2/consolidated-execution-request.md`. Known effect of S2 strict scope: only 1 of 65 accounts carries a regulator, so account administration is Super-Administrator-only until staff are assigned regulators. S7 depends on S2. Nothing is applied until you approve each item.

First step after approval: one review document per item (S2, S5, S6, S7) holding the full statement, the undo, the rolled-back test list and the effect, so you can approve without opening the folder.

## 2. S1 security confirmation (separate from the regression run)

From `.lovable/reviews/e4-b2/s1/s1-results.md`, rolled-back tests on synthetic QA accounts:

| Check | Result |
|---|---|
| Eight privileged fields protected | Confirmed: each refused individually |
| Profile ID protected | Confirmed |
| Unauthorized cross-account updates | Confirmed refused: ordinary user reaches no other account; built-in admin (not Super Admin) refused on role, regulator, password requirement; signed-out refused |
| Legitimate profile updates | Confirmed: own name, phone, photo, department, bio saved; Super Administrator regulator change allowed |
| Forced password change | Confirmed in the browser end to end; invalid/no session, inactive account, weak or missing password, supplied target user all refused. Not exercised: a blocked account |
| No bypass through backend operations | NOT confirmed. Open: sign-up routine trusts supplied role (DEF-E4-11 Critical), older role list writable by built-in admins (DEF-E4-12 High), `assign_primary_user` lacks scope, and three account-creating functions not yet re-read |
| Actual emails delivered | 0 (one QA notice suppressed; in-app notices reached administrators, DEF-E4-13) |

## 3. Work to do, in this order

1. S3 and S4 (depend on S2): update the three account-function changes in `proposed/` so creation passes regulator, institution and operation `create`; reset, status and edit pass `edit`; delete passes `delete`. Prepared only, not deployed.
2. In parallel, exact text for S9 (recipient binding and audited exception), S10 (internal overdue notices in-app only), S11 (receipt issue, keeping the automatic receipt after payment working), and S12 (sign-up cannot produce a staff profile) after re-reading the remaining account-creating functions. Prepared only.
3. Functional execution with what exists today: the verified QA administrator account, signed-out public pages, and negative authorization requests. I select from the open-case inventory every case whose roles and data need neither the four QA resets, QA-B2, nor an applicant or portal sign-in, run each through the browser, and record the real outcome with its ID. A page that only renders is not a pass.
4. Defect work beyond S2-S11: diagnose and fix the open functional defects that need only screen or app-code changes, retest each in the browser, and convert the seven label-only buttons to real hiding where the matching server rule already exists (the rest wait on S6 and S11). Review the hook-dependency warnings for real faults only.
5. After each group: update the tracker, workbook and defect register, then report in the format you listed.

### Added by your approval note (2 Dec, 06:19 UTC)

- S2, S5, S6, S7 review documents each carry: complete statement, undo, dependencies, operational impact, test cases. Not executed until you approve each separately.
- S2 read-only impact assessment: which legitimate administrative operations stop working while only 1 of 65 accounts has a regulator, and a safe transition proposal. No account is modified automatically and strict scope is not weakened.
- S12 / DEF-E4-11 as critical priority: review every account-creation and profile-provisioning path; confirm supplied role, account type, regulator, institution and status cannot raise privileges; account type decided on the server; ordinary registration and employee creation preserved. Exact correction prepared, not applied.
- DEF-E4-12 closed inside S2, covering every older role-assignment path.
- `assign_primary_user`: review and prepare the missing scope correction (not applied).
- Remaining S1 verification: blocked-account refusal and the backend bypass paths.
- DEF-E4-13: find why QA-generated in-app notices reach genuine administrators and prepare a correction that keeps genuine operational notices.
- Blocked cases: record the dependency and move straight to the next independent case.
- Report additionally: regression, typecheck and build results; totals reconciling to 369.
- These tasks are added to the task list as the first action once building starts.

## 4. Limits kept

- No database change, backend deployment, real email, real payment, publishing, scheduler activation, scanner bypass, genuine record change or AML/CFT work without your approval; the 24 AML cases stay Frozen.
- No change for the historical explicit-any lint debt; CI checks and test assertions untouched.
- No replacement QA accounts, no role changes; positive journeys only through the browser.
- Applicant and portal journeys stay held while DEF-E4-11 is open.

## 5. Waiting on you

- Reset the four QA accounts at Employee Management.
- Create QA-B2 (then I share the approved gate row for final confirmation and continue Institution C).
- Approve or reject S2, S5, S6, S7.

## Current totals

76 PASS / 26 Partial / 8 Blocked / 235 Not tested / 24 Frozen = 369. Features 8/123, journeys 0/26. No new case has been executed since T15-01-B.
