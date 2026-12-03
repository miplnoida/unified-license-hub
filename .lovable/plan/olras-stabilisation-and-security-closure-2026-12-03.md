# OLRAS stabilisation and security closure

Goal: a secure, stable baseline so three developers and QA can work module by module without colliding. This continues from yesterday's unfinished security work; it is not a new assessment.

## What I confirmed today (read-only checks, 08:20 UTC)

| Area | Confirmed state |
|---|---|
| Certification | 85 PASS / 32 Partial / 7 Blocked / 221 Not tested / 24 Frozen (369) |
| Build and typecheck | Clean on the latest change |
| CI role and navigation checks | All five pass locally (role parity, alias names, central authorisation, atomic authorisation, navigation icons) |
| CI lint step | Fails: 6,823 errors, almost all the historical "explicit any" debt |
| Database rules | Every table has row security on; signed-out visitors hold no write access on any table |
| Applied yesterday | Sign-up closure, role authority, account functions, Primary User scope and containment, access requests, receipts, institution access integrity, certificate files, complaint attachments (changes 0041-0054) |
| Not applied | Correspondence draft read rule (DEF-E4-31); one-Primary-per-institution in the membership store (DEF-E4-26); profile visibility (S7, not ready); regulator scope on the Web Users listing |
| **New critical** | Two leftover test routines can be run by any signed-in account with no check: `rc1_time_ms` runs any command it is given with full access, and `cert_reset_force_delete` empties any named table. Two more (`cert_reset_detach_optional_links`, `cert_v2_verify`) have no caller check either. No screen or backend function uses them. |
| Security scan | 83 database findings (18 Critical); most Critical ones are the certification test routines. The scan predates yesterday's changes and must be re-run. |
| Monitoring | 9 open high findings: web-user deletion leaves a half-removed account, workflow final approval error, public complaint filing error, complaint vulnerability review error, Institution 360 business profile error, entity access "permission denied" errors, notification health monitor, email provider rejection, AML examination list |

## Work order (by priority, no dates; independent items run in parallel)

Approved by you on 3 Dec: package items 1 and 2 only. Everything else that touches the database waits for separate approval with exact statements, impact and rollback.

1. **Dangerous routines (approved).** Remove signed-in and public run rights from the unguarded test and timing routines, keeping them for the trusted server only. Then prove it: effective rights are read back for every role, including rights inherited through role membership and the default public grant, and a signed-in QA account is refused on each routine. The rollback never gives signed-in or public accounts these rights back; it only restores trusted-server access if that were ever lost.
2. **Correspondence drafts (approved).** Apply the reviewed read rule exactly as written; retest as the QA Primary User that the officer draft is no longer returned and own drafts still save and discard.
3. **All-regulators sweep.** Read every database routine, backend function, read and write rule on tables, and directly callable API that acts on an institution (portal users, access requests, Primary User, licence holders, correspondence, complaints, returns, examinations, enforcement) and classify each as: enforces all regulators, accepts any one regulator, or has no scope check. Row security being switched on is not taken as proof: each rule's actual condition is read, and direct API calls as an out-of-scope QA account confirm the refusals. Code-only gaps are fixed at once, including the Web Users listing; database gaps go into the package with exact statements.
4. **Web-user deletion.** Make deletion safe to repeat and recoverable: the sign-in is removed first, a failed step leaves the account fully intact, a repeated request finishes the job, and audit history is kept. A failure is forced at every stage in tests, and each must leave a consistent account that a repeat request completes. The code part is done at once; the audit-link change goes into the package.
5. **Primary User integrity.** Read-only check of every institution for more than one Primary, Primary without an account, and ended or expired links still counted. Results reported; no Apex record changed, containment not lifted.
6. **AML/CFT critical security only.** Check AML routines and read rules for unguarded run rights, missing caller checks and cross-institution reads, and fix or contain anything Critical. No AML functional work; the freeze and both TEST drafts are preserved.
7. **Both security scans re-run** after items 1-6, with every finding reconciled to: fixed and verified, intended public reference data (with reason), or contained. No Critical finding is left simply assigned to an owner.
8. **Lint baseline** (approved, below): put in place and proven by a deliberately added violation failing the check.
9. **QA access and cross-regulator prerequisites.** Written step lists for the four QA staff sign-ins, the QA-B2 regulator and institution C, and the QA-B1 return and post-licence setup, so they can be done in one sitting; cases that need none of these continue meanwhile.
10. **Functional blockers** from monitoring: workflow final approval, public complaint filing without a respondent name, complaint vulnerability review, Institution 360 business profile, entity access permission errors, notification health monitor.
11. **Tracker reconciliation.** The 369-case tracker and workbook are updated only from browser runs with saved evidence; nothing moves to PASS otherwise.
12. **Regression** after each group of changes: typecheck, build, automated tests, role and navigation checks, database role tests.

A progress report follows each completed group, in the format below, and any real blocker is reported as soon as it is found, with a recommended way through.

## Lint baseline (approved 3 Dec)

Today the lint step fails on 6,823 historical errors, and because it runs before the build and tests, those and the whole role-check job never run in CI.

- Every lint rule stays switched on at its current strictness.
- A recorded baseline lists the existing violations per file and rule.
- CI fails if any file gains a violation or a file not in the baseline has one; the baseline may only shrink.
- The baseline is never regenerated automatically; it changes only by a reviewed, deliberate edit that removes entries.
- Typecheck, build, tests and role checks each run independently, so one failing does not hide the others.
- No historical violation is edited.

## One approval package (v7) - exact statements, impact and rollback

Items 1 and 2 are approved. Items 3-7 are written up with exact statements, impact and rollback and wait for your separate approval; each is approvable alone.

| # | Item | Effect on users |
|---|---|---|
| 1 | Remove run rights on unguarded test and timing routines | None; nothing in the app uses them |
| 2 | Correspondence draft read rule | Institution users stop seeing officers' unsent drafts |
| 3 | One Primary User per institution in the membership store | A second Primary is refused |
| 4 | Audit link keeps history when an account is deleted | Deletion completes; history kept |
| 5 | Any database gap found in the all-regulators sweep | Officers not assigned to every regulator are refused |
| 6 | Database parts of the functional error fixes and any AML security fix | Listed per fix |
| 7 | S7 profile visibility | Separate yes required |


## Ownership boundaries for three developers and QA

| Owner | Modules | Shared pieces only this owner changes |
|---|---|---|
| Developer A - Access and platform | Sign-in, roles, People and Access, Web Users, audit, settings, notifications | Role and permission library, route guards, sidebar and menu, all database changes, shared backend helpers, CI file |
| Developer B - Licensing | Registration, applications, forms, workflow, fees and payments, licences, post-licence, Institution 360 | Form renderer and builder, workflow engine, fee resolution |
| Developer C - Supervision | Returns, prudential, examinations, complaints, conduct, enforcement, correspondence, reports | Returns workspace, correspondence hooks, report generator |
| QA analyst | Executes cases, records evidence | Tracker, workbook, evidence register, defect register |

Rules: a change to another owner's shared piece goes through that owner; one database change at a time, numbered in sequence by Developer A; generated files are never hand-edited; every defect fix carries its case ID; AML/CFT stays frozen for everyone.

## Daily report format

Issues resolved (with defect IDs) / verification evidence / pending issues / blockers / approvals required / remaining effort / totals reconciling to 369 / automated regression / emails actually sent.

## Not in this plan

- AML/CFT functional work (frozen), including the AML examination list error; critical AML security issues are in scope.
- Email provider rejection: needs working mail credentials from you; no real email is sent meanwhile.
- New features, refactoring, new QA accounts, role changes on QA accounts, Primary User changes or request decisions, publishing, payments, schedulers.

## Dependencies on you

- Sign-in for the four QA staff accounts (or a session as each) for officer-side and approval cases.
- QA-B2 regulator for cross-regulator cases.
- QA-B1 return and post-licence setup (steps already written).
- Decision on Apex Commercial Bank's two Primary memberships.

## Technical details

- Item 1: `REVOKE EXECUTE ... FROM PUBLIC, anon, authenticated` on `rc1_time_ms(text,int)`, `cert_reset_force_delete(text[])`, `cert_reset_detach_optional_links(text[])`, `cert_v2_verify(text)`, `cert_v2_zero_message_runtime()`, and the `cert_v2_*` routines guarded only by `cert_v2_assert_allowed`; `GRANT EXECUTE ... TO service_role`. Rollback is `GRANT EXECUTE ... TO service_role` only; it never re-grants to `authenticated`, `anon` or `PUBLIC`. Verification reads `has_function_privilege` for `anon`, `authenticated`, `service_role` and every role they are members of, plus `proacl` for the PUBLIC default.
- Item 2: statement and rollback exactly as in `e4-b2/consolidated-approval-v6.md` addendum (`corr_messages_read`).
- Item 3: `e4-b2/sql/v8/def-e4-26-single-primary-membership.sql` and its rollback (cancelled run, 10 checks).
- Item 4: `audit_logs_user_id_fkey` currently `ON DELETE SET NULL`, blocked by the immutability triggers; change to a plain historical reference; reorder steps in `manage-web-user`.
- Listing scope: `list-web-users` filters by the caller's fully covered institutions using the existing scope routines from 0048-0051.
- Evidence under `.lovable/reviews/e4-b2/results/`; tracker `.lovable/reviews/functional-tracker.md`; workbook `/mnt/documents/OLRAS_Master_Certification-E3.xlsx`.
