# Modules 01–02: complete the five remaining certification cases

## Goal
Module 01 at 18/18 PASS and Module 02 at 18/18 PASS, by completing T01-04-A/B/C (policy governance), T01-05-A (automatic workflow escalation) and T02-06-B (session and recovery refusals). The 31 cases already passed are not repeated.

## What was checked before writing this plan
- Code is at commit `c324ee485`, database changes through 0297, working tree clean. Latest workbook is v20.
- Workbook criteria read for all five cases. T01-04-A/B/C are "Not tested"; T01-05-A and T02-06-B are "Partial".
- This draft's data holds the app's configuration (6 regulators including QA-B1, 69 roles, 232 forms, 18 approval workflows, 11 workflow versions, 3 deadline settings in hours, 9 escalation tiers) but:
  - only one sign-in account (`demo@example.com`), and no registered QA test identities;
  - no policy records, and the list of policy types the policy screens depend on is empty;
  - no scheduled jobs, so the deadline sweep does not run on its own here.
- The full instructions have now been received and are followed below.

## Decisions already given in your instructions
- Policy: keep existing rules, version history, regulator isolation and independent approval; AML/CFT freeze unchanged; use a supported non-AML policy.
- Escalation: deadline units stay in hours and escalation delays in days; no minutes option is added. Automatic escalation is verified through the existing scheduler with a controlled test clock or supported simulated elapsed time in this draft only. Escalation status is never changed by hand. If time simulation is unavailable, the limitation is recorded and the other cases continue.
- Recovery: no real emails; authentication is not weakened; existing access roles, MFA and password rules stay unchanged.
- Account lockout (approved): password sign-in locks for 15 minutes after five consecutive wrong passwords within 15 minutes, for every role including Super Administrators, on every sign-in route, enforced by the server. It unlocks by itself after 15 minutes or after a securely verified password reset; a successful sign-in clears the count. Existing sign-in rate limiting stays, no lock is ever indefinite, sign-in errors stay generic, and failed attempts, locks and unlocks go to the security audit log.

## Steps

### 1. Environment preparation (10 minutes)
- Add example data to this draft only: the app's existing policy type list restored exactly as the app already defines it (no new policy types or settings are invented), and minimum single-role QA-B1 personas on `@qa.olras.invalid` addresses, registered as test identities so no email is sent: configuration maker, independent approver, workflow administrator, processing officer, escalation supervisor, security administrator, applicant, out-of-scope officer.
- Confirm email suppression for these accounts and that no outside service is called, before any test.

### 2. T01-04-A/B/C — policy governance (20 minutes)
- First confirm which policy type and supervision area can be used without AML/CFT. If the existing policy lifecycle only works for AML/CFT, stop these three cases, record the exact dependency for owner approval, and continue with the others. The AML/CFT freeze is not lifted.
- One connected browser journey:
  - A: draft with rules and effective dates, validate and simulate, submit, approve as a different officer, activate, confirm the running app uses it, create a replacement version, retire or supersede the old one, confirm earlier records keep their original basis.
  - B: refusals for self-approval, unauthorised or out-of-regulator approval, activating an unapproved or invalid version, conflicting dates, editing an active policy, deleting or altering history. Each must be refused by the server with a plain message and leave nothing changed.
  - C: reload, sign out and in as the next role, compare the saved record, history and connected screen or report.
- Any defect found is fixed (5–8 minutes each), then that step is rerun.

### 3. T01-05-A — automatic workflow escalation (15 minutes)
- Create and publish a QA-only workflow through the screens with stages, roles, branching, a deadline and an escalation threshold.
- Submit a valid QA application on it. Verify automatic assignment, the calculated deadline, and escalation to the correct supervisor.
- Confirm My Work, in-app notices, workflow history, audit records and the recorded workflow version.
- Run the escalation sweep again and confirm nothing is duplicated.
- Timing: the existing units are kept (hours and whole days). First look for a test clock or simulated-elapsed-time input that the existing scheduler already supports, and use it in this draft only so the scheduler itself decides the warning, breach and escalation. If the scheduler has no such input, the case is recorded as limited with the exact reason, everything that does not depend on elapsed time is still verified, and the remaining cases continue. No minutes option is built.
- Confirm the business-calendar calculation, the correct supervisor, notices, audit history and that a second run creates no duplicates.
- Separately verify the original 16 working hours plus 4-hour delay calculation against the working calendar, without waiting for it.
- Due times and escalation status are never edited in the database, items are never transferred by hand, and existing deadline settings are left as they are.

### 4. T02-06-B — session and recovery refusals, with account lockout (25 minutes)
- Applicant, primary user, security administrator and reviewer personas.
- Invalid credentials and malformed recovery requests are refused.
- Expired, reused and tampered recovery links are refused; a link for another account does not work.
- Password rules are enforced on reset and change.
- Build the approved lockout first (about 15 minutes of the session):
  - Confirm every route that accepts a password (main sign-in, forced password change, signed-in password change, any staff or institution variant) and put the check where none of them can skip it.
  - Count wrong passwords per account on the server; the fifth within 15 minutes starts a 15-minute lock. While locked, the correct password is refused too.
  - The lock ends 15 minutes after it started, or when a verified password reset completes. Attempts made while locked are refused and logged but never push the end time back. A successful sign-in clears the count. No setting can make a lock permanent.
  - The sign-in screen shows the same generic message for a wrong password, an unknown address and a locked account, so nothing reveals whether an account exists.
  - Failed attempts, lock start and unlock (timed or by reset) are written to the security audit log.
  - Existing rate limiting, access roles, MFA and password rules are not touched.
- Verify with QA accounts only: repeated attempts during a lock leave its end time unchanged; four wrong then correct (signs in, count cleared); five wrong then correct (refused); Super Administrator persona locks the same way; attempts spread over more than 15 minutes do not lock; lock ends after 15 minutes (through simulated time if supported, otherwise by waiting once); verified reset unlocks; unknown address gets the same message; a direct server sign-in call while locked is refused; one account's lock does not affect another; audit entries present for each event.
- A focused test is kept for the rule: five within 15 minutes locks, 15 minutes later unlocks, success clears the count.
- Expired, forged and signed-out sessions are refused on protected pages and server calls; a deactivated account's session stops working; forced password change cannot be skipped.
- Security events and refusals appear in the audit trail where the app records them; any gap is logged as a defect and fixed if small.
- Recovery links come from this draft's own sign-in service for QA addresses through secure test capture; no real mailbox is used.

### 5. Records and report (10 minutes)
- Save to the draft's history after each case group.
- Focused regression tests, app check and type check; compatibility of any new database change with the latest app version.
- Workbook v21, functional tracker, defect register, roadmap and rollback notes; isolated-draft results kept separate from main.
- One consolidated report: Module 01 out of 18, Module 02 out of 18, the five case results with evidence, remaining blockers and a merge-readiness recommendation.
- Nothing is accepted, merged, published or deployed.

## Working rules
- Target 36/36 within 60–90 minutes in total, including testing, fixes, regression, migration reconciliation and reporting; a blocker is parked after 5–8 minutes without progress and independent cases continue, including when one case meets an outside dependency.
- The 31 cases already passed are preserved; the latest workbook and functional tracker are updated only with evidence actually gathered.
- Before any new database change, the latest main migration numbering is checked so the draft's numbers follow it.
- Work proceeds without further confirmation unless a genuine business or security policy decision is needed.
- Confirmed defects are fixed and retested immediately.

## Limits
- QA-B1 and synthetic accounts only; no production data or real passwords.
- Security rules are never weakened to make a case pass.
- A case is PASS only with browser evidence, saved-record confirmation and the permission/refusal checks.
- This draft's test data never moves to the app. Any change to how data is structured does reach the app if the draft is accepted.

## Technical details
- Policy lifecycle in place: `supervisory_policy_component` (DRAFT → SUBMITTED → APPROVED → ACTIVE → SUPERSEDED/RETIRED, `effective_from`/`effective_to`, `supersedes_id`), commands `supervisory_policy_component_create` / `_lifecycle` / `_new_version` / `_content_validate`, screens `SupervisoryPolicyComponentRegister` / `Detail`. `supervisory_policy_component_type` has 0 rows here: it was filled by a pre-Drizzle migration (`supabase/migrations/20260908154713…`) and is not in `db/seed.sql`.
- Personas and the type list go into `db/seed.sql` (plain INSERTs, applied in one transaction); `qa_identity_registry` rows for each persona. Sign-in users are created through the draft's local auth admin API, not by SQL.
- Escalation: `sla_configurations.sla_unit` holds only `hours`; `sla_escalation_tiers.delay_days` is an integer; `sla-escalation-sweep` is invoked directly through its worker gate because `cron.job` is empty in this draft.
- No change to `sla_unit` or `delay_days`. Time simulation is checked first in `sla-escalation-sweep` and the `sla_stage_*` commands (an accepted "as of" time or equivalent); it is used only if it already exists and is limited to the worker gate in this draft. Whether it exists is the first thing confirmed in step 3.
- Lockout: server-side counter and refusal, never a browser-only check. Step one is reading how each sign-in route reaches the sign-in service; the preferred enforcement point is the sign-in service's own password-check stage so direct calls cannot bypass it, with a server-side sign-in route as the fallback if that stage is not available here. Attempts and lock state live in a new table no browser role can read or write (additive change through `lov_database--migration`); the 5 / 15 minutes / 15 minutes values are fixed in the server rule, not a browser setting. This change to how data is structured reaches the app if the draft is accepted; the QA accounts and attempt records do not.
