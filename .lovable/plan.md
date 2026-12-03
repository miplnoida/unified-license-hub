# Security closure and functional execution - next round

The project is in plan mode, so this turn was read-only: nothing was changed, deployed or tested in the browser. The status below comes from this turn's reads. The steps start on approval.

## 1. Where things stand (read this turn)

### Deep security scan (finished 09:5x UTC, reconciled)
- The finished scan examined the project as saved before this morning's code fixes (it ran on the save just before "Security closure v8"). It reports 20 Critical code findings and 1 database Critical (D1 structure flag), 36 + 38 Warnings; dependency and connector scans clear.
- Still listed, but scanned before the fix was saved (cannot be judged from this scan): DS-1 (3 findings), DS-3/DS-4 (4), DS-5 (1), DS-6 (1), DS-7 (1).
- Still open, as expected: DS-2 second sign-in check (5 findings, one new location on the returns pages).
- New Critical issues, not seen before:

| New | Finding | Defect to open |
|---|---|---|
| N1 | Someone can register with an invited person's email and later be matched to that institution when staff approve the access request | DEF-E4-49 |
| N2 | A correspondence message can carry active content that runs when another participant opens it | DEF-E4-50 |
| N3 | Any signed-in account can run the prudential detection routine on any filing (reads and writes another institution's records) | DEF-E4-51 |
| N4 | Fit-and-proper screening can be run on an assessment the caller is not allowed to read | DEF-E4-52 |
| N5 | A workflow administrator can use "accept suggestion" to write to an unrelated record | DEF-E4-53 |
| N6 | Return resubmission checks the permission but not the specific return; the database routine can also be called directly with a chosen actor | DEF-E4-54 |

- A fresh deep scan on the current saved project was started this turn; it reports on its own when it ends and gives the first real reading of this morning's fixes.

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

## 3. Approvals

Received 09:56 UTC: DS-2 staged implementation; temporary QA-only configuration roles (minimum, removed after testing); QA-B1/QA-B2 test-data setup.

Still needing your individual yes (exact statements, impact and rollback will be in one consolidated package; nothing in it is applied before approval):

| # | Change |
|---|---|
| B | S7 profile visibility |
| C | Package v7 items 3-7 (includes the Web User deletion audit link and the all-regulators shared rules) |
| N1 | Invited-account email claim: bind approval to a verified account, not an email match |
| N3 | Close the detection routine to ordinary accounts (same pattern as item 1) |
| N5 | Restrict "accept suggestion" to an allow-list of record types |
| N6 (database part) | Close direct calls to the resubmission routine; it keeps working through the checked backend path |

Not done under any item: assigning regulators to existing staff, Apex memberships, Primary User containment, genuine business records, real email.

## 4. Execution order (build starts on approval of this card)

1. DS-2, stage by stage. Before each stage the exact enforcement statement is re-read against the live definitions; after each stage: read-back, a refused direct call, and a normal sign-in still working. Stages: (1) session record + predicate, (2) verification bound to the caller's session, single-use code, 12-hour expiry, revocation at sign-out, (3) two-step setting cannot be switched off without the second check, (4) direct-access enforcement in the shared permission check and backend gate. Stage 4 is applied only after stages 1-3 are verified with a QA account that has two-step switched on.
2. Code fixes that need no database approval, each with tests and deployment: N2 (trusted sanitiser for message display), N4 (assessment must be readable by the caller's own session), N6 function part (per-return check), backend-to-backend return calls (the original caller's token is forwarded and re-checked for that return; no privileged bypass), correspondence refresh after reply.
3. Browser verification with existing accounts: qa-e3-primary (draft visibility, invitation and reminder screens under QA hold, institution pages, refusals for DS-1/DS-5/DS-6 and closed routines), qa-s12-probe (application, simulated payment label, submission gate), public complaint filing success with a QA complaint.
4. QA configuration roles on qa-e4-admin through the normal role screen (needs a Super Administrator or qa-e4-admin session able to grant them; self-grant is blocked by design), then QA-B1 services, forms, return setup and fees through the browser; QA-B2 as far as the screens allow. Roles removed after testing and the removal read back.
5. Blockers: workflow final approval and Institution 360 (reproduce with available sessions, fix what reproduces), notification errors from live logs, Web User deletion live run on one QA account once item C's audit link is approved.
6. S7 and package v7 technical work completed; consolidated package (B, C, N1, N3, N5, N6) presented for individual approval.
7. Primary User integrity check completed read-only and reported.
8. Pipeline: the five jobs' exact commands run locally one at a time, results reported as "local". GitHub's own run cannot be read from here; it is reported as "not confirmed" until you check the Actions tab.
9. Fresh scan results reconciled when they arrive; every Critical fixed, contained, or listed with its approval item.
10. Certification cases run as prerequisites appear; tracker, workbook, defect register and evidence updated after each group. No PASS without a browser run.

## Technical details
- DS-2: `auth_second_factor_sessions` (keyed by token `session_id`), `second_factor_satisfied()`, `second_factor_revoke_current()`, trigger on `profiles.two_factor_enabled`, `verify-registration-otp` takes the email from the token for `login_2fa`.
- N2: replace the regex filter in `MessageThreadPanel` with DOMPurify on render.
- N4: `fp-screening-run` reads the assessment with the caller's client first (`fp_assessments_read`).
- N6 / backend-to-backend: `resubmit-return` and `evaluate-return-prudential` forward the caller's Authorization header downstream; each function calls `refuseUnlessReturnReadable` with that token.
- N3: `REVOKE EXECUTE ... _prudential_canonical_detect_run FROM PUBLIC, anon, authenticated`; N6 database part: same for `resubmit_return`, after confirming no screen calls it directly.
- Local pipeline commands: `bunx tsgo --noEmit`, `node scripts/lint-baseline.mjs`, `bun run build`, `bun run test`, three RBAC oracle scripts.
