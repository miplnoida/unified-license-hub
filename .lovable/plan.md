# Security closure and functional execution - next round

The project is in plan mode, so this turn was read-only: nothing was changed, deployed or tested in the browser. The status below comes from this turn's reads. The steps start on approval.

## 1. Where things stand (read this turn)

### Deep security scan
- Still running (started about 13 minutes before this plan was written).
- The saved results (13 Critical code findings, 1 database Critical) are dated 09:03 UTC, before this morning's fixes were deployed. They are not evidence that the fixes failed, and not evidence that they worked.
- Reconciliation happens when the scan ends (step 1).

### Item-wise status

| Item | Defect | Implemented | Deployed / applied | Verified so far | Not yet verified |
|---|---|---|---|---|---|
| Item 1 - 56 test/timing routines | DEF-E4-33 | Yes (0055) | Yes | Rights read back; signed-out call refused | Signed-in call |
| Item 1b - two internal routines | DEF-E4-36/39 | Yes (0057) | Yes | Rights read back; signed-out refused; quick scan no longer reports them | Signed-in call; evidence linking and return submission on screen |
| Item 2 - correspondence drafts | DEF-E4-31 | Yes (0056) | Yes | Rule read back | Browser retest as QA Primary User |
| D1 - classification impact count | DEF-E4-40 | Yes (0058) | Yes | Signed-out refused | Settings user preview; non-settings refusal. Quick scan still flags its structure (the one remaining database Critical) |
| D2 - methodology question rules | DEF-E4-41 | Yes (0058) | Yes | Rule and rights read back; signed-out refused | Supervisory officer still sees rules; institution user refused |
| D3 - evidence basis types | DEF-E4-42 | Yes (0058) | Yes | Same as D2; 11 rows unchanged | AML evidence panel for a supervisory officer |
| DS-1 - open email sending | DEF-E4-43 | Yes | Yes | 10 unit tests; signed-out 401 | Signed-in direct attempt refused; invitation/reminder from three screens (QA hold, no real email) |
| DS-2 - second sign-in check | DEF-E4-44 | No | No | 0 accounts have two-step enabled | Awaits approval (section 3) |
| DS-3 / DS-4 - return analysis and evaluation | DEF-E4-45 | Yes | Yes | 10 unit tests; signed-out 401 | In-scope 200 / out-of-scope 403 as QA officer; cross-regulator needs QA-B2 |
| DS-5 - file extraction | DEF-E4-46 | Yes | Yes | Unit tests; signed-out 401 | Signed-in permitted and refused file |
| DS-6 - forged complaint quality review | DEF-E4-47 | Yes (0058) | Yes | Rights read back; signed-out insert refused; 19 rows unchanged | Signed-in insert refused; closure and QA screens |
| DS-7 - simulated payments | DEF-E4-48 | Yes (0059) | Yes | Routine read back; 35 payment rows unchanged | Applicant payment on screen; production refusal cannot be exercised here |
| Web Users listing scope | DEF-E4-35 | Yes | Yes | 4 tests; direct call | Browser as scoped staff |
| Web User deletion | DEF-E4-34 | Code yes; audit-link database part no | Code yes | 11 failure-stage tests | Live deletion; database part awaits approval |
| Complaint filing (empty respondent row) | DEF-E4-38 | Yes | Yes | 5 tests; refusal by direct call | Successful public filing on screen |
| Lint baseline | - | Yes | In the repository | Local check clean | GitHub run |

All rows except DS-2 stay "Fixed - Verification Pending".

### GitHub pipeline
I can't confirm that from here: the sandbox has no access to GitHub's run history. The pipeline definition has five independent jobs (typecheck, lint baseline, build, frontend tests, permission oracles). To check: the Actions tab of the GitHub repository, run for the latest commit ("Security closure v8 ..."). Step 6 reproduces every job's exact command locally so any failure is known before you look.

### Certification totals
Unchanged: 85 PASS / 32 Partial / 7 Blocked / 221 Not tested / 24 Frozen.

## 2. One consolidated unblock list (owner actions)

Read from the live account list this turn.

| Account | State now | Needed |
|---|---|---|
| qa-e4-admin | Active, signs in, no regulator | Add temporarily: Regulatory Data Administrator, Workflow Administrator, Rule Engine Administrator, Notification Administrator, Auditor. No regulator. |
| qa-e4-officer | Active, never signed in, temporary password | Password reset by a Super Administrator; QA-B1 Regulator; roles as in the assignment matrix |
| qa-e4-analyst | Same | Same |
| qa-e4-supervisor | Same | Same |
| qa-e4-approver | Same | Password reset; QA-B1 Regulator; add Committee Member, Executive Management, Workflow Administrator |
| qa-e3-primary | Active, signs in | Nothing |
| qa-s12-probe-1 to 4 | Active applicants | Nothing |
| qa-e1-* (4), qa-e3-applicant | Inactive, sign-in disabled | Leave as they are |

Test-data prerequisites (normal screens, QA-B1 records only; exact steps are in the QA prerequisites sheet):
1. Three active QA-B1 post-licence services (renewal, variation, surrender), each with a published QA-B1 form.
2. QA-B1 return type, configuration, one open period (Q3 2026) and Q4 2026, two validations, one obligation rule for QA-B1 Sector.
3. Two extra QA-B1 fees (Licence Fee XCD 25.00 active; Application Fee USD 5.00 inactive).
4. QA-B2 regulator and Institution C for cross-regulator cases.
5. One QA staff browser session at a time in the preview, or passwords set so sessions can be opened without your genuine account.

Items 1-3 can be done by qa-e4-admin once it holds the configuration roles above; I will do them through the browser in that case.

## 3. Sensitive changes awaiting your approval (nothing else is asked)

| # | Change | Document |
|---|---|---|
| A | DS-2: server-side second sign-in check, in stages; no account uses two-step today, so no lock-out | Approval package v8 (DS-2) |
| B | S7 profile visibility: final statement, screen changes, tests and rollback to be completed first (step 4), then shown | S7 final review |
| C | Package v7 items 3-7, including the Web User deletion audit link and the all-regulators shared rules | Approval package v7 |
| D | Staff regulator assignment (50 of 54 staff have none) - your decision, made in the application | Staff regulator report |

## 4. Steps on approval of this plan

1. Scan: when the deep scan ends, map every Critical and High finding to its item above; mark "no longer reported", "still reported - why", or "new". New Critical/High findings go into one approval list with exact change and rollback. No finding is closed on scan output alone.
2. Independent work that needs no QA staff session:
   - As qa-e3-primary (browser): correspondence draft retest (item 2), invitation/reminder screens under QA hold, signed-in refusals for DS-1, DS-5, DS-6 and the 0055/0057 routines (negative tests only).
   - As qa-s12-probe (browser): application, simulated payment shows "simulated", submission gate (DS-7); signed-in refusals.
   - Public complaint filing success path on screen (DEF-E4-38), QA complaint only.
   - Fix the two backend-to-backend calls that the user-permission gate rejects (return resubmission → evaluation → analysis), with tests.
   - Institution 360, notification and vulnerability-review errors: reproduce or close as stale from live logs; fix what reproduces.
   - Correspondence refresh after reply (small fix already noted).
3. Primary User integrity: complete the check against live records (one active Primary per institution, ended links, Apex untouched); report only, no record change.
4. S7: finish the reader classification, exact statement, screen changes, tests, rollback; present as item B.
5. DS-2: if item A is approved, apply stage by stage with read-back and a refused direct call after each stage.
6. Pipeline: run each of the five jobs' exact commands locally, one at a time, and record results next to the GitHub run you confirm.
7. As QA staff sessions become available: workflow final approval, returns review, access-request review, cross-scope refusals, then the open certification cases in dependency order.
8. After each group: tracker, workbook, defect register and evidence updated; totals reported; nothing marked PASS without a browser run.

Unchanged throughout: business records, Apex memberships, Primary User containment, AML/CFT functional freeze, D2 (earlier hold), SEC-01, no real email, payment, publishing or scheduler.

## Technical details
- Migrations applied so far: 0055-0059. DS-2 would add `auth_second_factor_sessions`, `second_factor_satisfied()`, a guard on `two_factor_enabled`, and session binding in `verify-registration-otp`.
- Backend-to-backend fix: `evaluate-return-prudential` → `generate-return-analysis` and `resubmit-return` → `evaluate-return-prudential` are invoked with the backend credential, which `refuseUnlessReturnReadable` rejects; add a trusted-server-caller branch that carries the original caller's scope decision.
- Local pipeline commands: `bunx tsgo --noEmit`, `node scripts/lint-baseline.mjs`, `bun run build`, `bun run test`, and the three RBAC oracle scripts.
