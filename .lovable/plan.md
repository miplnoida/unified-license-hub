# Execution on approval: security closure, functional blockers, certification

Your approval note of 11:52 UTC is incorporated below. The project is still in plan mode, where I cannot change code or the database, so nothing below has run. Approving this card switches to build mode and I execute it top to bottom without another planning round. Bulk intake is closed for now: migration 0063 accepted, DEF-E4-59 Fixed - Verification Pending, DEF-E4-58 contained, feature off.

## What I confirmed just now (read-only)
- Latest deep scan is complete: 13 Critical code findings, 1 Critical database finding, 59 Warnings. Dependencies and connectors are clear.
- 9 of the 13 are dated before the fix that addresses them (email sending, return analysis, file extraction, bulk intake) and need a fresh scan to drop off.
- 5 concern the second sign-in check being decided in the browser on some pages. No account has the second sign-in check switched on today (0 of 71), and no second-check record exists, so no real user is exposed, but the gap is real.
- 1 is N1: approving an access request still attaches whichever account holds the invited email.
- 1 is the simulated payment: the routine now refuses in production and labels payments "simulated", so the finding should clear on re-scan; I will confirm rather than assume.
- The database Critical is the structural flag on the classification impact routine, already restricted to Super Administrator or settings access.
- Primary Users: 92 institutions, 17 have a current Primary User, 18 records in total. The one extra is Apex Commercial Bank (two), unchanged and under containment. No other institution has more than one.
- Certification stands at 85 PASS / 33 Partial / 7 Blocked / 220 Not tested / 24 Frozen.

## Order of execution

### 1. Security closure
1. Re-run both scans and reconcile each finding one by one, by testing the described route against the live system. A finding is never closed because it is older than a fix. Overlapping findings (several describe the same second sign-in gap or the same email route) are grouped under one defect with every finding id listed, so the counts add up.
1a. Recount staff regulator assignments from the live records and explain the earlier "50 of 54" figure against today's 71 accounts (which accounts count as staff, which hold a regulator on the profile, a role scope or a portfolio).
2. Second sign-in check, stage 4 (preparation only until you approve item A below): move the remaining page gates to the server answer, add the shared backend refusal for accounts that have the check switched on but not passed, and write tests for session binding, expiry, replay, sign-out and direct calls. Verified as a no-op for all 71 current accounts.
3. N1: apply item B below once approved; until then the screen warns the officer when the matched account was created after the request.
4. S7 profile visibility: finish what is still missing (record-bound name lookups, picker lookups, screen changes, authorization tests, executable rollback) and add it to the package as item D. Not applied without approval.
5. Primary User integrity: write the reconciliation above into the evidence record, and offer the one-Primary-per-institution rule as item C.

### 2. Functional blockers
1. Workflow final approval: first step is reproducing the reported blocker from the server logs; fix whatever cause that shows, and verify the refusal message added for the separation rule.
2. Institution 360: first step is confirming which sections fail and for whom, then fix that cause.
3. Notifications: confirm queued, held and suppressed states read correctly on screen; no external email.
4. Web User deletion: check both screens use the recoverable deletion and wire whichever does not; live deletion is tested only on a QA account.
5. Correspondence: check the list refreshes after send, save and draft discard, and fix where it does not.
6. Remaining approved code fixes still marked Fixed - Verification Pending get their automated checks completed.

### 3. Certification
1. Run every case that needs no staff session: public pages, registration up to the email step, public complaint filing and tracking, public register, signed-out refusals, and applicant and Primary User journeys if a session for those accounts can be opened.
2. One QA analyst list (accounts, regulator, permissions, test data, exact manual sign-in steps) replacing the separate matrix and prerequisites notes.
3. Read back every persisted change; update the 369-case tracker with evidence only. Nothing is marked PASS without a browser check.

## Consolidated approval package (each item can be approved on its own)

| Item | What changes | Who is affected | Rollback |
|---|---|---|---|
| A. Second sign-in enforcement (conditionally approved) | Accounts with the check switched on, Super Administrators included, get no protected data, routines, files or backend operations until they pass it in the current session. The code request, verification and sign-out stay reachable | Nobody today (0 of 71 accounts have it on) | Never removes enforcement: a fault is corrected by a new change; the session records and the switch-off guard stay |
| B. N1 invited-account matching (corrected) | An account is attached only when it has a confirmed email, is the single account with that address, is active, and the request is still valid for that exact address and institution. Anything else is refused. When no account exists, approval creates nothing: the person is provisioned through Web Users | Officers approving access requests | Restore is not offered; the fallback is refusing all automatic attachment |
| C. One Primary User per institution (approved) | A second current approved Primary User is refused in the database on every creation, approval and update path, including two requests at the same moment | No existing record; Apex's two stay untouched and contained | Drop the new rule only; the screen and service refusals stay |
| D. S7 profile visibility (prepare, hold) | SQL, screen changes, tests and impact written; not deployed | Waits for staff regulator assignments | n/a until deployed |
| E. All-regulators rule in the shared scope rules (prepare, hold) | Same: prepared and tested in a cancelled run; not deployed. No regulator is assigned automatically | Waits for staff regulator assignments | n/a until deployed |
| F. Audit link on account deletion | On hold. Deactivation and audit history stay as they are | - | - |

Order: C is applied first. B is applied once its corrected text passes its cancelled-run tests. A is applied in two steps: all enforcement statements are built and tested against one QA account with the check switched on (I will ask you which QA account to use, since I may not change QA accounts on my own), and only then switched on for everyone.

## Not touched
Existing business records, regulator assignments, Apex memberships, Primary User containment, the AML/CFT functional freeze, bulk intake, and any real email.

## Genuine blockers
- Staff-side browser checks need a QA staff session; named sign-in has been refused to me twice.
- Cross-regulator cases need the second QA regulator.
- GitHub pipeline results cannot be read from here; I can only report the same checks run locally.

## Technical details

Item A. `second_factor_satisfied()` (read today) returns true for accounts with the check off, so every statement below is a no-op for them.
```sql
-- 1. has_permission and every sibling check (is_super_admin, has_role, is_internal_staff, sec_* scope helpers):
--      when the subject is auth.uid() and NOT second_factor_satisfied() -> false. Super Administrator is not exempt.
-- 2. RESTRICTIVE policy on every public table with row security, generated from the catalogue, plus storage.objects policies owned by the app:
--      USING ((select public.second_factor_satisfied())) WITH CHECK (same)
--    Excluded only: what the challenge itself needs (the caller's own two_factor flag read).
-- 3. A guard at the top of client-callable SECURITY DEFINER routines that do not pass through the checks in 1 (list generated from the catalogue and reviewed).
-- 4. Backend functions: _shared/secondFactor.ts gate on every function acting for a signed-in user, evaluated with the caller's own token before any full-rights client is used.
--    Exempt: send-registration-otp, verify-registration-otp, sign-out revoke.
```
Tests with the QA account: password-only session refused on tables, routines, files and functions; passes after the code; expired, revoked, replayed and other-session records refused; challenge and sign-out still work; accounts with the check off unchanged.

Item B, in `entity_access_request_decide` (line 45 today: `SELECT id INTO v_user FROM profiles WHERE lower(email)=r.subject_email LIMIT 1;`):
```sql
-- exactly one profile with that address, else refuse AMBIGUOUS_ACCOUNT
-- profile status active, else refuse ACCOUNT_NOT_ACTIVE
-- auth.users.email_confirmed_at not null and lower(auth email) = r.subject_email, else refuse EMAIL_NOT_VERIFIED
-- request still pending/reviewed, not expired, same institution and subject address as when reviewed, else refuse REQUEST_BINDING_INVALID
-- no account at all: approval records the decision but attaches nobody; provisioning is only through Web Users (existing Primary User and all-regulators checks apply)
```
The live routine is read in full and the exact replacement text, with the saved original, goes to `.lovable/reviews/e4-b2/sql/v11/n1-*.sql` before it is applied. Whether sign-up confirms email automatically is checked first; if it does, a confirmed address alone is not proof and matching additionally requires the account to have passed an emailed code.

Item C: `.lovable/reviews/e4-b2/sql/v8/def-e4-26-single-primary-membership.sql` and its rollback (10 checks passed in a cancelled run on 2 Dec), re-read before applying to confirm it serialises concurrent requests per institution and leaves Apex's two rows editable. The live table has no such rule yet (only `entity_user_memberships_active_uniq`).

Item D: SQL written during step 1.4 to `.lovable/reviews/e4-b2/sql/v11/s7-*.sql`. Item E: `consolidated-approval-v7.md` item 5. Item F: same file, item 4.
