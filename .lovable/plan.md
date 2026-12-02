# Complete the existing 369-case functional certification programme

Continues the existing programme. Nothing is restarted, no case ID is invented, no screen-load check is scored as a pass, and no held change runs without your approval.

## Baseline confirmed today (read-only)

- Workbook `OLRAS_Master_Certification-E3.xlsx`: 369 unique test IDs, 123 features (3 cases each), 26 journeys.
- Test cases: 75 PASS, 26 Partial, 8 Blocked, 24 Frozen, 236 Not tested, 0 FAIL. This matches your recorded baseline exactly.
- Journeys: 8 Partial, 5 Blocked, 1 Frozen, 12 Not tested; 0 of 26 fully passed.
- The "370th case": the Test Cases sheet has 370 rows because of its header row. There is no 370th requirement, so none is added.
- One mismatch to correct: the Features sheet still shows all 123 as "Unverified", while the tracker reports 8 fully passed. The workbook will be brought in line using one stated rule (a feature passes only when all three of its cases pass with evidence).
- Defect register: 98 entries; DEF-E4-01 to 05 and DEF-E3-84/85 are open.

Remaining work by module (Not tested / Partial / Blocked):

| Module | NT | Par | Blk |
|---|---|---|---|
| 01 Configuration | 14 | 0 | 0 |
| 02 Identity and access | 13 | 0 | 0 |
| 03 Registration, Entity 360 | 15 | 0 | 0 |
| 04 New licence | 11 | 1 | 0 |
| 05 Fit & Proper | 10 | 2 | 1 |
| 06 Licence lifecycle | 13 | 4 | 0 |
| 07 Portal, public services | 16 | 1 | 1 |
| 08 Fees and payments | 12 | 3 | 0 |
| 09 Returns | 18 | 0 | 2 |
| 10 Prudential | 18 | 2 | 0 |
| 11 AML/CFT | 24 frozen | | |
| 12 Planning, thematic | 13 | 1 | 1 |
| 13 Examination | 6 | 5 | 0 |
| 14 Findings, remediation | 9 | 3 | 0 |
| 15 Complaints, enforcement | 12 | 1 | 1 |
| 16 Correspondence, notices | 13 | 1 | 0 |
| 17 Documents | 11 | 0 | 2 |
| 18 Reports | 13 | 1 | 0 |
| 19 Workflow, operations | 19 | 1 | 0 |

Environment state today:
- QA administrator exists and has signed in. The four QA operational accounts created yesterday have never signed in.
- QA-B2 Regulator does not exist yet; the approved Fit & Proper setting for it is therefore not applied.
- Destructive reset is off. Since yesterday only four notices were queued, all genuine scheduled prudential notices, none from QA activity.
- GitHub CI results cannot be read from this workspace. The workflow file shows the cause of the typecheck failure: it runs `tsgo`, which is not among the project's dependencies.
- The four known regression failures are 16 buttons without a permission wrapper, in six screens (access requests, enforcement obligations, My Institution, payment receipt, supervisory plan).

## Step 1 — Reconciliation deliverables

- Case-by-case inventory of all 270 open cases (ID, module, feature, status, what blocks it, which QA identity it needs), added to the existing tracker and as a workbook sheet. No status changes in this step except the Features alignment above.

## Step 2 — Finish E4 Batch 1

1. **Replacement QA operational accounts.** Your new instruction asks for replacement accounts; yesterday you chose to reset the existing four instead. This plan follows the new instruction: four new accounts (`qa-e4-officer2@`, `-supervisor2@`, `-analyst2@`, `-approver2@qa.olras.invalid`) created through Employee Management by the QA administrator, each with the same single role as its original. Passwords are held only in the running browser session, never written to the repository, tracker, logs or chat. The four unused originals are left untouched and added to the cleanup register.
2. Sign in as each account, complete the forced password change, and compare effective permissions with the role definition.
3. Institution B under QA-B1 through registration, approval and application, using the normal screens.
4. Institution C under QA-B2 once you have created QA-B2. Before the approved Fit & Proper setting is applied: confirm QA-B2 holds only QA-named records. After: confirm three rows, the two existing rows unchanged, no other regulator's application matched.
5. Applicant, Primary User and Secondary User for B and C; Primary provisioning is verified, not assumed.
6. Isolation tests in both directions (B cannot see C, C cannot see B, QA-B1 staff cannot act on QA-B2 records, and the reverse), plus refusal tests from a non-administrator QA account for DEF-E4-01 and 02. No Super Administrator grant is attempted.
7. One simulated payment on a synthetic application, with a check that nothing leaves the system.
8. Notification check per activity from the queue, delivery log, in-app list and mocked provider. Simulated and actual delivery recorded separately; actual delivery stays "not performed".
9. Scanner-dependent cases stay Blocked.
10. Batch 1 exit evidence and GO/NO-GO for Batch 2.

Registration code capture is switched on for QA addresses only for the B and C registrations and off again immediately afterwards, as already approved.

## Step 3 — Technical blockers

Done under this plan (screens and tooling only, no backend change):
- CI typecheck: add the missing typecheck tool to the project's development dependencies so the existing CI step resolves. Confirmed by running the same command locally.
- The 16 unguarded buttons: wrap each in the existing permission wrapper using the permission the server already enforces for that action. Any button whose correct permission is not clear from the server rule is left open and reported rather than guessed. The four failing tests must then pass, with no new failure in the full regression.

Prepared for your approval, not applied (each with root cause, exact change, impact, tests, undo):
- DEF-E4-01: account creation applies whatever roles the caller sends. Proposed: check the caller's authority for each requested role before any account is created, with privileged roles reserved to the Super Administrator.
- DEF-E4-02: password reset and status change have no restriction on the target account. Proposed: refuse targets holding a higher role than the caller.
- DEF-E4-03: Security Administrator sees only its own row in Employee Management.
- DEF-E4-04: internal overdue-action emails with no confirmed delivery.
- DEF-E4-05: forgot-password email runs outside the test-origin check.
- DEF-E3-84 remainder: correspondence sending does not check that the sender may act on the source record or that the recipient belongs to it.
- Any cross-regulator, role-scope, provisioning or maker/checker defect confirmed in Step 2.

## Step 4 — Remaining functional cases

Run in your dependency order, using the workbook's own IDs:
1. Modules 01, 02, 19 (administration, security, configuration)
2. Modules 03, 04 and workflow
3. Modules 05, 08, 06, 07
4. Modules 09, 10, 12, 13, 14
5. Module 15
6. Modules 16, 17, 18 and the remaining operations cases
7. Closure of earlier Partial and Blocked cases, then full regression

Positive scenarios run through the screens as QA identities, with separate maker, checker and approver. Direct requests are used only to read or to prove a refusal. Additional operational roles are requested from you only when a group needs them. A case that needs a held change, a real scanner, a real payment or real email stays Blocked with its reason. Module 11 stays Frozen and is reported separately.

## Step 5 — Restrictions kept

No change to genuine or demonstration records. No real email (at most 1–2 in the whole programme, only with separate approval). No real payment. No publishing. No scanner bypass. SEC-01 A/B/C, D2, AML-CLOSE-08/09 and all other holds unchanged. No scheduler activation, no retry of historical emails. Every QA record, account, setting and role goes into the cleanup register with its undo.

## Step 6 — Reporting after each group

The existing tracker and workbook are updated (no second tracker) with: totals reconciling to 369, features out of 123, journeys out of 26, remaining case IDs per module, new defects, code changes and regression result, QA records and cleanup obligations, emails actually delivered (separately from simulated), and GO/NO-GO.

Full certification is not claimed while any case lacks a final disposition, any journey is incomplete, a critical defect is open, CI fails, or frozen cases remain unauthorised.

## What I need from you

1. Sign in once as the QA administrator in the preview, so the replacement accounts can be created.
2. Create QA-B2 as Super Administrator using the sheet already in your Files.
3. Approve or reject each remediation package when it is presented.

Work that needs none of these (inventory, CI fix, button wrappers, remediation packages, signed-out public cases) starts first.

## Technical details

- CI: `.github/workflows/ci.yml` runs `bunx tsgo --noEmit`; `package.json` has no `@typescript/native-preview`. Add it as a devDependency and refresh the lockfile.
- Button sites: `AccessRequestsPanel.tsx` (4), `UserAccessRequests.tsx` (6), `EnforcementWorkspace.tsx` (2), `MyInstitution.tsx` (2), `PaymentDetail.tsx` (1), `SupervisoryPlanRecord.tsx` (1); test `src/test/rbac/actionCoverage.test.ts`.
- DEF-E4-01: `supabase/functions/create-web-user/index.ts` writes `sec_user_roles`, `user_dynamic_roles` and `user_roles` with the service role from caller-supplied `role_ids`; fix needs a function redeploy and possibly one database rule shared with `sec_assign_user_roles`.
- DEF-E3-84: `supabase/functions/send-correspondence/index.ts` loads the source with the service role and accepts any `recipient_user_id` / `recipient_email`; the origin hold added in E4 B1 stays.
- QA-B2 setting: `.lovable/reviews/e4-b1/qa-b2-fp-gate.sql` and `.rollback.sql`, unchanged.
- Evidence under `.lovable/reviews/e4-b1/` and a new `.lovable/reviews/e4-b2/`; workbook backed up before each edit.
