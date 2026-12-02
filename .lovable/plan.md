# Remaining remediation, verification and certification

Your corrections of 14:57 are incorporated. The project is still in plan mode, so I cannot change anything until you approve this card; approving it starts execution immediately, with no further plan.

## What the read-only checks in this turn established

- **DEF-E4-21 root cause.** In `assign_primary_user`, the branch that retires the previous Primary User writes the *role name* `applicant` into the *account type* field. Account type only allows `employee`, `primary`, `secondary`, so the whole replacement fails and is undone. First assignment (no previous Primary User) is unaffected.
- Duplicate active Primary Users are already impossible (`uniq_active_primary_per_entity`); 7 active Primary User links exist, none duplicated. 5 of the 7 also hold the older `licensee_primary` role row, which the retire branch never removes.
- The only caller of the command is the Primary User card on the institution page.
- **S7.** Three read rules exist on profiles: own row; "Admins can read all profiles" (Super Admin and admin); "Internal staff can read profiles for triage" (every internal role reads every row, every field). The prepared S7 rule only adds access; it does not remove the staff-wide rule.
- 49 screens/hooks read profiles directly; the commonest request is `id, full_name, email` (name display). 11 report and work-item views read profiles under the reader's own rights, so they are affected by any narrowing. No backend function reads profiles with the caller's rights.
- 50 active staff; only 1 profile has a regulator set (the rest rely on portfolios, 21 active). A purely regulator-scoped row rule would therefore blank applicant and colleague names for almost all staff. Row rules cannot hide individual fields, so S7 needs two parts (below).

## Step 1 - DEF-E4-21 fix (conditionally approved; your corrections applied)

Decision recorded: a replaced Primary User becomes an ordinary applicant only when no other legitimate institution access remains; never auto-converted to Secondary User.

The retire branch of `assign_primary_user` is rewritten as below; scope, eligibility and first-assignment logic stay as the S13 text now live.

1. Lock the institution's active Primary User link, then lock the outgoing and incoming profiles in id order (no deadlock between two replacements).
2. End the outgoing user's Primary link for this institution only.
3. Read the outgoing user's **remaining** active memberships (Primary elsewhere, independently approved Secondary anywhere) before touching their profile.
4. Outgoing profile:
   - Primary elsewhere remains: keep role and account type `primary`; move the institution association to that institution.
   - Only Secondary access remains: role `licensee_secondary`, account type `secondary`, association to that institution.
   - Nothing remains: role `applicant`, account type `primary` (the value public applicants already carry), association cleared.
5. Reconcile every role store for the outgoing user from the same remaining-membership result: older role rows, canonical role assignments (ended, not deleted) and dynamic role links tied to the replaced institution; add `applicant` only if no role remains.
6. Incoming user: new active Primary link, profile role/type/association, and every role assignment that a Primary User created through licence approval receives (mirrored from `approve-pre-licensee`, confirmed by reading it first).
7. One activity-log entry with previous and new holder plus what was kept or removed.

All of it runs in the single command transaction; the existing one-active-Primary index is untouched.

Checks before applying (stop if any fails):
- Read every rule that tests account type `primary` and confirm it also requires a role or an active membership, so an applicant with that type gains no institution authority. If any rule relies on type alone, I stop and report it.
- Cancelled synthetic tests: plain replacement; outgoing keeps Primary elsewhere; outgoing keeps approved Secondary access; outgoing loses everything and can no longer read the institution's records; incoming receives all assignments; two simultaneous replacements (one waits, one refused, never two active); already-Primary refusal; out-of-scope officer; cross-institution target; staff or protected target; activity log present.
- Rollback: re-apply the live S13 text (`s13-assign-primary-user-scope.sql`, hash `23faca49...`); verified by hash after a cancelled apply-and-rollback.
- A repository test fails if this command writes an account type outside the allowed three.

## Step 2 - S7 (prepare everything; apply only after your final yes)

Approved in principle: remove the staff-wide read rule and the legacy administrator-wide rule; keep Super Administrator global, own profile, and scoped User Management visibility.

Row rules:

```sql
DROP POLICY "Internal staff can read profiles for triage" ON public.profiles;
DROP POLICY "Admins can read all profiles" ON public.profiles;
CREATE POLICY "Super administrators can read all profiles" ON public.profiles
  FOR SELECT TO authenticated USING ((SELECT public.is_super_admin((SELECT auth.uid()))));
-- plus the prepared scoped User Management rule; "Users can read own profile" stays.
```

Display and picker access, revised to your conditions:

- No "any id" lookup. Each display gets its name through the record it belongs to: a lookup takes the **record type and record id**, checks the caller can read that record under its own rules, and returns only the people attached to that record.
- Fields are per display: name only by default; email or institution name only where the screen genuinely needs it, listed case by case in the classification.
- Assignment pickers take the assignment context (record, step, regulator) and return only employees eligible for it; the caller must hold the permission to assign in that context.
- Every definer function: explicit authorization first, fixed search path, execution revoked from public and signed-out callers, granted only to signed-in users.
- The 11 views keep their existing record restrictions; only the name column source changes, and it resolves names solely for rows the view already lets the reader see.
- All backend functions that read profiles with full rights are reviewed and listed with what they return to the caller.

Deliverable `.lovable/reviews/e4-b2/s7-final.md`: classification of all 49 readers and 11 views, final SQL, screen changes, operational impact, authorization tests (run in a cancelled transaction), executable rollback. Unrelated work continues while you review.

## Step 3 - Scope-transition checklist (done first, in parallel)

Write `.lovable/reviews/e4-b2/scope-transition-checklist.md` from live data: each QA account by name, the regulators it needs, permissions it already holds, the exact screen address and clicks, expected result after each step, password reset steps, QA-B2 creation, and the two-regulator QA institution setup. Nothing is assigned by me; genuine accounts are not touched.

## Step 4 - DEF-E4-20 record and verification

- Record in the defect register: the deviation from the approved S12 design, the exact lines changed in the two account-creation functions, and their rollback (previous deployed versions).
- Verify through the screens: public applicant registration, pre-licence registration, employee creation, institution user creation, Primary User provisioning at licence approval, administrative provisioning; refusals through API probes. Institution paths need the Step 3 assignments; until then S12 stays "not fully verified".
- Confirm the trusted marker cannot be set or read-back-altered by a signed-in user (DEF-E4-11 stays closed).

## Step 5 - Verification of applied packages

Positive and negative, through the browser where it is a positive journey:
S2/S3/S4 (create, assign role, reset, status, edit), S6 (submit, review, decide with different officers), S9 (source access and recipient binding actually reached), S11 (payer's automatic receipt on an already-settled QA payment; finance issue), S13 (first assignment, then replacement after Step 1), DEF-E4-15 (allowed QA profile edit, entry read back), DEF-E4-18 (Save Roles shown to holder, hidden from non-holder), S15 (holder vs non-holder, cross-regulator restriction, events with no regulator). Items needing regulator assignments or reset QA accounts are marked Blocked with the owner dependency, not passed.

## Step 6 - Full regression

Entire test suite (two workers), typecheck, build, existing CI checks; new tests for DEF-E4-20 and DEF-E4-21. No assertion or check is weakened.

## Step 7 - Certification

- Update workbook, tracker and defect register (DEF-E4-20, DEF-E4-21, pre-licence QA accounts missing from the QA register).
- Add the seven `qa-s12-...` accounts to the cleanup inventory; keep the mislabelled employee as evidence; confirm none holds more than its recorded access.
- Continue independent journeys with the accounts available, prioritising persisted writes, approvals and read-back. A case passes only on a completed journey.
- Baseline 77 / 33 / 8 / 227 / 24 = 369.

## Step 8 - Report

S7 readiness, DEF-E4-20 verification, DEF-E4-21 cause and fix, security results, regression figures, checklist, cases executed and passed, defects fixed and retested, new totals, owner dependencies.

## Safeguards (unchanged)

No real emails or payments, no publishing, scheduler activation or scanner bypass, no AML/CFT work, no changes to genuine accounts or unrelated records, no replacement QA accounts. Database changes limited to Step 1 (once its checks pass) and, after your final yes, Step 2. Original test IDs and acceptance criteria are not changed.

## Owner dependencies

- Regulator assignments for QA accounts and the two-regulator QA institution (per the Step 3 checklist).
- Reset of the four QA staff accounts; QA-B2.
- Yes/no on the S7 final text when shown.
