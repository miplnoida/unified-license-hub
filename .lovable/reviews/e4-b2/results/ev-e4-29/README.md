# EV-E4-29 - stabilisation group 1 (3 Dec 2026, 08:20-08:50 UTC)

No e-mail sent, no payment, no publishing, no account created or changed, no role change, no Primary User or membership change, Apex records untouched, containment in place, AML/CFT functional freeze kept. Signed-in QA session was not available (named sign-in refused once, not retried), so no browser case was executed in this group.

## 1. Test and timing routines closed (DEF-E4-33, Critical) - change 0055
- Before (08:33 UTC): all 57 `cert_*` / `rc1_*` routines carried a direct run right for every signed-in account. `rc1_time_ms` ran any command it was given; `cert_reset_force_delete` emptied any named table; neither checked the caller.
- Dependencies checked before the change: no table rule, default value, trigger or view uses them; one screen calls `cert_verify_dataset_v1` (checks its caller - left unchanged); one backend function calls three of them with the trusted server key (unaffected); `supervisory_detect_run` calls one from inside its own rights (unaffected).
- After (08:35 UTC), read back from the database:
  - runnable by signed-in accounts: 1 (`cert_verify_dataset_v1`); by signed-out: 0; by the API connection role itself: 0; default public right: 0 routines.
  - role membership: signed-in and signed-out roles are members of no other role, so nothing is inherited; the API connection role can only switch to signed-out, signed-in or the trusted server.
  - remaining holders: database owner, trusted server, the certification runner role (no login) and the platform's read-only tooling role (managed by the platform; not altered).
- Direct API calls without sign-in, 08:35 UTC: `rc1_time_ms`, `rc1_time_as_user_ms`, `cert_reset_force_delete`, `cert_reset_detach_optional_links`, `cert_v2_verify`, `cert_v2_exec_unguarded` all answered 401 "permission denied for function".
- Not done: a live call as a signed-in QA account (no QA session). The effective-right read-back above is the authoritative check for that role.
- Rollback file grants the trusted server only.

## 2. Correspondence draft read rule (DEF-E4-31) - change 0056
- Rule read back: thread visible AND (not internal note OR staff) AND (not draft OR own OR staff).
- Data on the QA-E3 threads: 1 draft by another author and 1 internal note exist; the QA Primary User holds no staff role, so both are excluded; 2 sent messages by others and 1 own message remain readable.
- Not done: browser retest as the QA Primary User (no QA session).

## 3. Web Users listing scope (DEF-E4-35) - code, deployed 08:42 UTC
- `list-web-users` now returns an institution's accounts only to a Super Administrator or an officer assigned to every regulator of it; a request for one uncovered institution answers 403; a failed coverage check counts as not covered. Accounts with no institution are unchanged (S7).
- Tests: `webUsersListingScope.test.ts` (4). Effect to expect: the QA administrator (no regulator assigned) no longer sees institution accounts on Licensee Web Users.

## 4. Web-user deletion (DEF-E4-34) - code, deployed 08:42 UTC
- Before: links, roles and profile were deleted first, then the sign-in; when that last step failed the account was left half-removed. 12 sign-ins without a profile exist today (list in the tracker); none was touched.
- Now: nothing is changed before the sign-in is removed; that removal takes profile, links and roles with it in one transaction; memberships are revoked (kept as history) and role grants removed by repeat-safe steps; success is reported only when nothing is left. Refused unchanged: the institution's Primary User, an account owning applications or registrations, an account with audit history (told to deactivate).
- Tests: `webUserDeletion.test.ts` (11): failure forced at lookup, pre-check, sign-in removal, membership revocation, role removal and verification; each leaves a consistent state and a repeat completes.
- Not done: a live deletion (no account may be deleted in certification).

## 5. Primary User integrity (read-only)
- 8 active Primary links; no institution has two active links (unique rule in place).
- Membership store: only Apex Commercial Bank has two approved Primary memberships (one without an account profile) - unchanged.
- 2 active Primary links have no matching approved Primary membership; 13 approved Primary memberships have no active link (11 of them belong to one account). No expired or future-dated link is marked active. Nothing changed; containment trigger not altered.

## 6. Lint baseline
- `lint-baseline.json`: 1,024 file/rule entries, 7,068 recorded violations (6,821 explicit-any errors, 130 + 117 warnings). Rules unchanged.
- Proof it blocks new violations: the first run after today's edits failed on `manage-web-user/index.ts` (recorded 4, found 11); the new code was corrected and the baseline then shrank by 2.
- CI: typecheck, lint, build, tests and the three downstream jobs now run independently; the lint job also fails if the baseline file is enlarged compared with the base.

## 7. Security scans
- Quick scan before: 83 findings, 18 Critical. After (08:42 UTC): 72 findings, 5 Critical.
- Remaining Critical: `supervisory_evidence_source_resolve`, `returns_calculate_metrics` (package item 1b), `classification_dependency_impact` (cannot run arbitrary commands; no caller check; item 6), two supervisory reference read rules (item 6).
- Deep scan: not yet re-run.

## 8. Functional errors from monitoring
- Public complaint filing with an empty extra respondent row (DEF-E4-38, High): fixed and deployed 08:48 UTC. Empty rows are dropped; a row with details but no name is reported to the complainant. 5 tests. Direct call without a name on the second respondent: 400 `validation_failed` with the respondents message; nothing saved. A full successful filing was not run (it would create a complaint and queue notices).
- Complaint vulnerability review, Institution 360 business profile, entity-access "permission denied": live definitions and rights read back; the reported causes are no longer present (stale). Not re-exercised in the browser.
- Workflow final approval: live routine now handles an existing organisation record; the licence-before-institution ordering is not verified - needs a staff approval run.
- Notification health monitor: routine owner holds the scheduler rights; not re-run (worker secret required). Open.
- E-mail provider rejection: needs working mail credentials from the owner. Open. AML examination list: frozen.

## 9. Regression (08:44-08:49 UTC)
- Automated tests: 244 files, 2,151 tests passed; plus 5 new complaint tests run separately (245 files, 2,156).
- Build and typecheck: clean. Role, alias, central-authorisation, atomic-authorisation and navigation checks: pass (run 08:21 UTC, before today's code changes; none of the changed files are covered by them).
- Lint baseline check: pass, 7,068 recorded, no new violations.
