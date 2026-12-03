# Execution on approval: security closure, functional blockers, certification

The project is in plan mode, so nothing below has run. Approving this card switches to build mode and I execute it top to bottom without another planning round. Bulk intake is closed for now: migration 0063 accepted, DEF-E4-59 Fixed - Verification Pending, DEF-E4-58 contained, feature off.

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
1. Re-run both scans and reconcile every Critical against the fix that addresses it; record each as cleared, still open, or contained.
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
| A. Second sign-in enforcement (DS-2 stage 4) | Accounts with the check switched on get no permissions and no backend access until they pass it in the current session | Nobody today (0 accounts have it on); future accounts that enable it | Restore the previous permission routine text; the session records and the switch-off guard stay |
| B. N1 invited-account matching | An account is attached automatically only if it existed before the request; otherwise approval stops and the officer provisions the person through Web Users | Officers approving access requests | Restore the previous routine text, saved before applying |
| C. One Primary User per institution | A second approved Primary User record is refused | No existing record; Apex's two stay as they are | Drop the new rule only |
| D. S7 profile visibility | Staff see account details only inside their scope; names on records come from record-bound lookups | Most staff lists are empty until regulators are assigned to staff, so this waits for those assignments | Recreate the current read rule |
| E. All-regulators rule in the shared scope rules | Officers act only on institutions whose every regulator they cover | 50 of 54 staff have no regulator assigned, so applying now would lock out almost everyone; held until assignments exist | Restore both routines verbatim |
| F. Audit link on account deletion | Lets accounts with activity be deleted while keeping history | Not recommended; deactivation stays the rule | Re-add the link |

Items D and E are listed so the package is complete, but I recommend approving A, B and C now and holding D, E and F.

## Not touched
Existing business records, regulator assignments, Apex memberships, Primary User containment, the AML/CFT functional freeze, bulk intake, and any real email.

## Genuine blockers
- Staff-side browser checks need a QA staff session; named sign-in has been refused to me twice.
- Cross-regulator cases need the second QA regulator.
- GitHub pipeline results cannot be read from here; I can only report the same checks run locally.

## Technical details

Item A (final text reviewed against the live routine before applying; tests in a cancelled transaction):
```sql
-- has_permission(_user_id, _module, _action): first statement
--   IF _user_id = auth.uid() AND NOT public.second_factor_satisfied() THEN RETURN false; END IF;
-- restrictive policies on owner-row tables (profiles, notifications, applications):
--   CREATE POLICY second_factor_required ON public.<t> AS RESTRICTIVE FOR ALL TO authenticated
--     USING ((select public.second_factor_satisfied())) WITH CHECK ((select public.second_factor_satisfied()));
-- shared backend gate: supabase/functions/_shared/secondFactor.ts returns 403 SECOND_FACTOR_REQUIRED
```
`second_factor_satisfied()` already returns true for accounts with the check off, so the statements change nothing for them.

Item B, in `entity_access_request_decide` (line 45 today reads `SELECT id INTO v_user FROM profiles WHERE lower(email)=r.subject_email LIMIT 1;`):
```sql
SELECT p.id INTO v_user FROM profiles p
 WHERE lower(p.email) = r.subject_email AND p.created_at < r.created_at LIMIT 1;
IF v_user IS NULL AND EXISTS (SELECT 1 FROM profiles p WHERE lower(p.email) = r.subject_email) THEN
  RAISE EXCEPTION 'ACCOUNT_CREATED_AFTER_REQUEST: confirm the person''s identity and provision access through Web Users'
    USING ERRCODE = '42501';
END IF;
```
Tests: account older than request attaches; newer account refused; no account behaves as today; containment unchanged.

Item C: `.lovable/reviews/e4-b2/sql/v8/def-e4-26-single-primary-membership.sql` and its rollback, unchanged (10 checks passed in a cancelled run on 2 Dec). The live table has no such rule yet (only `entity_user_memberships_active_uniq`).

Item D: SQL written during step 1.4 to `.lovable/reviews/e4-b2/sql/v11/s7-*.sql`. Item E: `consolidated-approval-v7.md` item 5. Item F: same file, item 4.
