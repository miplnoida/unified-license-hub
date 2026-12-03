# OLRAS stabilisation - 3 working days (3, 4, 7 Dec 2026)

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

## Day 1 (3 Dec) - close the open security holes

1. **Test routines (Critical).** Remove signed-in and public run rights from the unguarded test and timing routines; keep them for the trusted server only. Re-check every routine of the same kind (26 run commands built at run time) and record which already verify the caller.
2. **Correspondence drafts (DEF-E4-31).** Apply the prepared read rule, then retest as the QA Primary User: the officer draft is not returned, own draft save and discard still work.
3. **Web Users listing scope.** Limit the listing to institutions whose regulators the officer is fully assigned to (all regulators, otherwise Super Administrator only); add a test for the rule.
4. **All-regulators rule sweep.** Read every routine and backend function that changes institution portal users, access requests, Primary User and licence-holder records, and list any that still accept "any one regulator". Fix code-only gaps directly; database gaps go in the package.
5. **Web-user deletion.** Reorder the deletion so the sign-in is removed first and nothing is left half-deleted; the audit-link change goes in the package.
6. **Re-run both security scans** after the changes and reconcile every finding to: fixed, intended public reference data, or open with an owner.
7. **Daily report 1.**

## Day 2 (4 Dec) - functional blockers and remaining access items

1. Fix the monitoring errors that block journeys: workflow final approval, public complaint filing without a respondent name, complaint vulnerability review, Institution 360 business profile, entity access permission errors, notification health monitor.
2. DEF-E4-26: apply the tested one-Primary rule; then prepare (not apply) lifting the Primary User hold. The pending Apex request and its two memberships stay untouched.
3. S7 profile visibility: finish statements, screen changes, tests and rollback; apply only on your separate yes.
4. Low items: Activity Logs show a name instead of an account id (DEF-E4-32); own-profile label (DEF-E4-23).
5. Browser verification of each fix as an authorised and an unauthorised QA user, with reload and read-back.
6. Daily report 2.

## Day 3 (7 Dec) - regression, tracker, handover

1. Full run: typecheck, build, 2,132 automated tests, role and navigation checks, database role tests, both security scans.
2. Reconcile the 369-case tracker and workbook; a case moves to PASS only with browser evidence.
3. Final stabilisation report with evidence references. Stabilisation is declared only if every Critical item is closed or has a named owner decision.

## One approval package (v7) - exact statements, impact and rollback

Written on Day 1 before anything is applied; each item approvable alone.

| # | Item | Effect on users |
|---|---|---|
| 1 | Remove run rights on unguarded test and timing routines | None; nothing in the app uses them |
| 2 | Correspondence draft read rule | Institution users stop seeing officers' unsent drafts |
| 3 | One Primary User per institution in the membership store | A second Primary is refused |
| 4 | Audit link keeps history when an account is deleted | Deletion completes; history kept |
| 5 | Any database gap found in the all-regulators sweep | Officers not assigned to every regulator are refused |
| 6 | Database parts of the Day 2 error fixes | Listed per fix |
| 7 | S7 profile visibility | Separate yes required |

Approving this plan authorises items 1 and 2 now (both already specified above and in the existing package). Items 3-7 wait for the written package.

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

- **Lint debt.** The CI lint step can only pass by fixing the 6,823 historical errors or changing the check. Your standing rule (2 Dec) forbids both, so it stays recorded as known debt and every other CI step is kept green. Tell me if you now want it handled differently.
- AML/CFT (frozen), including the AML examination list error.
- Email provider rejection: needs working mail credentials from you; no real email is sent meanwhile.
- New features, refactoring, new QA accounts, role changes on QA accounts, Primary User changes or request decisions, publishing, payments, schedulers.

## Dependencies on you

- Sign-in for the four QA staff accounts (or a session as each) for officer-side and approval cases.
- QA-B2 regulator for cross-regulator cases.
- QA-B1 return and post-licence setup (steps already written).
- Decision on Apex Commercial Bank's two Primary memberships.

## Technical details

- Item 1: `REVOKE EXECUTE ... FROM PUBLIC, anon, authenticated` on `rc1_time_ms(text,int)`, `cert_reset_force_delete(text[])`, `cert_reset_detach_optional_links(text[])`, `cert_v2_verify(text)`, `cert_v2_zero_message_runtime()`, and the `cert_v2_*` routines guarded only by `cert_v2_assert_allowed`; `GRANT EXECUTE ... TO service_role`. Rollback re-grants to `authenticated`.
- Item 2: statement and rollback exactly as in `e4-b2/consolidated-approval-v6.md` addendum (`corr_messages_read`).
- Item 3: `e4-b2/sql/v8/def-e4-26-single-primary-membership.sql` and its rollback (cancelled run, 10 checks).
- Item 4: `audit_logs_user_id_fkey` currently `ON DELETE SET NULL`, blocked by the immutability triggers; change to a plain historical reference; reorder steps in `manage-web-user`.
- Listing scope: `list-web-users` filters by the caller's fully covered institutions using the existing scope routines from 0048-0051.
- Evidence under `.lovable/reviews/e4-b2/results/`; tracker `.lovable/reviews/functional-tracker.md`; workbook `/mnt/documents/OLRAS_Master_Certification-E3.xlsx`.
