# Modules 01–02: finish policy governance, add account lockout, report

## Goal
Complete T01-04-A/B/C (policy governance) on a supported non-AML policy, build the approved account lockout with a targeted sign-in regression, then reconcile the records and give a merge-readiness verdict. Total time 45–60 minutes.

## What was checked before writing this plan
- This draft is now up to date with the main app: database changes run through 0317, working tree clean. New changes here will be numbered from 0318.
- Workbook v24 is the latest. It records T01-05-A and T02-06-B as PASS on the main app; both results are kept as they are and neither case is rerun in full. T01-04-A/B/C are "Not tested".
- The workbook lists "no account lockout" as open, waiting for the owner decision that has now been given.
- This draft still has one sign-in account, no policy records and an empty policy type list. The app's own list of 13 policy types exists in the app's earlier set-up and can be restored as it is.
- The policy "create" command takes the supervision area as an input and is not tied to AML/CFT by name; whether a non-AML area passes its permission and validation checks is confirmed in step 2.
- Sign-in and the "current password" check on the profile page both call the sign-in service straight from the browser. Every other request passes through an existing server gate, which is where a lock can also be enforced.

## Steps

### 1. Preparation (5 minutes)
- Restore the app's existing policy type list as example data in this draft, unchanged.
- Create the minimum QA-B1 test accounts on reserved test addresses that receive no email: policy maker, independent approver, out-of-regulator officer, read-only user, and two accounts for the lockout checks (one a Super Administrator).

### 2. T01-04-A/B/C — policy governance (20 minutes)
- Confirm a non-AML supervision area works with an existing available policy type. If only AML/CFT works, the three cases are recorded as blocked with the exact reason; the freeze is not lifted.
- A (in the browser): draft with effective dates, validate, submit, approve as a different officer, activate, confirm the app uses the active version, create a replacement version, confirm the old one is superseded and earlier records keep their original basis.
- B: self-approval, approval without the right or from another regulator, activating an unapproved or invalid version, conflicting dates, editing an active policy, altering history — each refused by the server with a plain message and nothing changed.
- C: reload, sign in as the next officer, compare versions, dates, approvals and audit history.
- Confirmed defects are fixed and that step rerun; a blocker is parked after 5–8 minutes.

### 3. Account lockout (20 minutes)
- Rule: five consecutive wrong passwords within 15 minutes lock password sign-in for 15 minutes, for every role including Super Administrators.
- The lock ends 15 minutes after it started, or when a verified password reset completes. Attempts during a lock are refused and logged but never extend it. A successful sign-in clears the count.
- Sign-in and the profile "current password" check go through one server sign-in step that counts failures and refuses while locked.
- The existing server gate also refuses any session created during a lock, so calling the sign-in service directly gains no access to data, files or live updates.
- The same generic message for wrong password, unknown address and locked account.
- Failed attempts, lock and unlock (timed or by reset) are written to the security audit log.
- Existing rate limiting, access roles, MFA and password rules are unchanged.
- Targeted regression with QA accounts: four wrong then right; five wrong then right refused; Super Administrator locks the same way; extra attempts leave the end time unchanged; lock ends on time; reset unlocks; unknown address gets the same message; direct call during a lock gains nothing; another account is unaffected; normal sign-in, two-step sign-in, forced password change and profile password change still work.
- A focused test is kept for the rule.

### 4. Records and verdict (10 minutes)
- Focused tests, app check and type check.
- Workbook v25 from v24: T01-04-A/B/C results from this draft's evidence, the lockout item updated, T01-05-A and T02-06-B left as recorded; isolated-draft and main results kept separate. Functional tracker, defect register, roadmap and rollback notes updated.
- One report: Module 01 out of 18, Module 02 out of 18, case results, open items and a merge-readiness verdict.
- Nothing is accepted, merged or published.

## Limits
- QA-B1 and invented test accounts only; no real emails.
- Security is never weakened to make a case pass.
- One limit is already known and will be stated in the report: wrong passwords sent straight to the sign-in service, bypassing the app, cannot be counted by the app. They stay covered by the service's own rate limiting, and a lock still blocks any session made that way. Counting them too needs a sign-in service setting that is not available from here.
- This draft's test data never moves to the app. The lockout's change to how data is structured does reach the app if the draft is accepted.

## Technical details
- Policy: `supervisory_policy_component_type` restored from `supabase/migrations/20260908154713…` (later capability columns from the following migrations) into a `db/snapshots` file with the QA personas, per `db/AGENTS.md`; lifecycle via `supervisory_policy_component_create` / `_lifecycle` / `_new_version` / `_content_validate`.
- Lockout: migration 0318 adds a service-only table keyed by a hash of the lower-cased address (count, window start, locked at, locked until, user id), owner-rights routines for check / record failure / record success / clear, new `security_event_type` values, and a lock test inside `second_factor_request_gate` and `second_factor_satisfied` (session issued at or after lock start while the lock is active).
- New edge function `secure-sign-in` (Zod-validated; calls the sign-in service with the publishable key, returns the session; `verify_only` mode for the profile check); `AuthContext.login` and `Profile` use it; `complete-password-change` and the reset completion path call the clear routine.
- The 5 / 15 / 15 values are constants in the database routine.
