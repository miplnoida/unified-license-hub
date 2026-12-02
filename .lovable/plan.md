# Remaining remediation, verification and certification

The project is in plan mode, so nothing below has been changed yet. Approving this starts execution in the order shown; no further plan follows.

## What the read-only checks in this turn established

- **DEF-E4-21 root cause.** In `assign_primary_user`, the branch that retires the previous Primary User writes the *role name* `applicant` into the *account type* field. Account type only allows `employee`, `primary`, `secondary`, so the whole replacement fails and is undone. First assignment (no previous Primary User) is unaffected.
- Duplicate active Primary Users are already impossible (`uniq_active_primary_per_entity`); 7 active Primary User links exist, none duplicated. 5 of the 7 also hold the older `licensee_primary` role row, which the retire branch never removes.
- The only caller of the command is the Primary User card on the institution page.
- **S7.** Three read rules exist on profiles: own row; "Admins can read all profiles" (Super Admin and admin); "Internal staff can read profiles for triage" (every internal role reads every row, every field). The prepared S7 rule only adds access; it does not remove the staff-wide rule.
- 49 screens/hooks read profiles directly; the commonest request is `id, full_name, email` (name display). 11 report and work-item views read profiles under the reader's own rights, so they are affected by any narrowing. No backend function reads profiles with the caller's rights.
- 50 active staff; only 1 profile has a regulator set (the rest rely on portfolios, 21 active). A purely regulator-scoped row rule would therefore blank applicant and colleague names for almost all staff. Row rules cannot hide individual fields, so S7 needs two parts (below).

## Step 1 - DEF-E4-21 fix (database command, one migration)

Change only the retire branch of `assign_primary_user`; everything else stays byte-identical to the S13 text now live.

```sql
-- before (live)
UPDATE public.profiles
   SET role = 'applicant', user_type = 'applicant', updated_at = v_now
 WHERE id = v_existing.user_id AND licensee_id = _entity_id AND role = 'licensee_primary';

-- after
UPDATE public.profiles
   SET role = 'applicant',
       user_type = 'primary',      -- the account type every public applicant already has
       licensee_id = NULL,         -- no longer attached to this institution
       updated_at = v_now
 WHERE id = v_existing.user_id AND licensee_id = _entity_id AND role = 'licensee_primary';

DELETE FROM public.user_roles
 WHERE user_id = v_existing.user_id AND role = 'licensee_primary'
   AND NOT EXISTS (SELECT 1 FROM public.entity_user_access a
                    WHERE a.user_id = v_existing.user_id
                      AND a.access_type = 'primary_user' AND a.is_active);
INSERT INTO public.user_roles (user_id, role)
SELECT v_existing.user_id, 'applicant'
 WHERE NOT EXISTS (SELECT 1 FROM public.user_roles WHERE user_id = v_existing.user_id);
```

- Default applied: the previous Primary User becomes an ordinary applicant with no access to that institution; a Primary User link they hold at another institution is kept. If you would rather they become a Secondary User of the same institution, say so and only this block changes.
- Before applying: confirm how the new Primary User receives the `licensee_primary` role row (trigger or not) and mirror it for the incoming user if it is missing; confirm no other rule relies on the removed row.
- Rollback: re-apply `.lovable/reviews/e4-b2/sql/v3/s13-assign-primary-user-scope.sql` (live text, hash `23faca49...`).
- Proof before applying: a cancelled test on synthetic rows covering replacement, retained access elsewhere, duplicate refusal, out-of-scope, cross-institution, non-eligible target, and the activity-log entry. A repository test will fail if an account-type value outside the allowed three appears in this command.

## Step 2 - S7 (exact text, then apply)

**Part A - row rule.**

```sql
DROP POLICY "Internal staff can read profiles for triage" ON public.profiles;
DROP POLICY "Admins can read all profiles" ON public.profiles;
CREATE POLICY "Super administrators can read all profiles" ON public.profiles
  FOR SELECT TO authenticated USING ((SELECT public.is_super_admin((SELECT auth.uid()))));
-- plus the prepared "User administrators can read profiles in scope" rule and
-- sec_can_view_user (user_management.view + strict all-regulators / institution scope), unchanged.
-- "Users can read own profile" stays.
```

**Part B - name lookup, so displays keep working.**

- `profile_display(_ids uuid[])` returns only id, full name, email and institution name for the ids supplied, to signed-in internal staff; it cannot list or search.
- `staff_directory()` returns active employees (id, name, email, department) to internal staff for assignment pickers.
- The 11 views switch their name columns to a definer name helper; no other column changes.
- Screens that only display names or fill pickers move to these two; account lists, search, detail and export (User Management, Employee Management, Web Users, the staff count widget) stay on the table and so become scoped.

**Impact.** Staff other than Super Administrators lose phone, status, role, regulator and security fields of other accounts; names and emails remain for records they already open. Account lists show only in-scope accounts, which today is nobody for staff without regulators (see Step 3).

**Before applying:** classify all 49 readers and 11 views into self / name display / picker / account administration and attach the list, the full SQL and the rollback (re-create the two dropped rules verbatim, drop the new objects, restore view text) to `.lovable/reviews/e4-b2/s7-final.md`. I will show you that file and wait for your yes on S7 only; everything else continues meanwhile.

## Step 3 - Scope-transition checklist

Write `.lovable/reviews/e4-b2/scope-transition-checklist.md` from live data: each QA account by name, the regulators it needs, permissions it already holds, the exact screen address and clicks, expected result after each step, password reset steps, QA-B2 creation, and the two-regulator QA institution setup. Nothing is assigned by me; genuine accounts are not touched.

## Step 4 - DEF-E4-20 record and verification

- Record in the defect register: the deviation from the approved S12 design, the exact lines changed in the two account-creation functions, and their rollback (previous deployed versions).
- Verify through the screens: public applicant registration, pre-licence registration, employee creation, institution user creation, Primary User provisioning at licence approval, administrative provisioning; refusals through API probes. Institution paths need the Step 3 assignments; until then S12 stays "not fully verified".
- Confirm the trusted marker cannot be set or read-back-altered by a signed-in user (DEF-E4-11 stays closed).

## Step 5 - Verification of applied packages

Positive and negative, through the browser where it is a positive journey:
S2/S3/S4 (create, assign role, reset, status, edit), S6 (submit, review, decide with different officers), S9 (source access and recipient binding actually reached), S11 (payer's automatic receipt on an already-settled QA payment; finance issue), S13 (first assignment, then replacement after Step 1), DEF-E4-15 (allowed QA profile edit, entry read back), DEF-E4-18 (Save Roles shown to holder, hidden from non-holder), S15 (holder vs non-holder). Items needing regulator assignments or reset QA accounts are marked Blocked with the owner dependency, not passed.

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

No real emails or payments, no publishing, scheduler activation or scanner bypass, no AML/CFT work, no changes to genuine accounts or unrelated records, no replacement QA accounts. Database changes limited to Step 1 and, after your yes, Step 2.

## Owner dependencies

- Regulator assignments for QA accounts and the two-regulator QA institution (per the Step 3 checklist).
- Reset of the four QA staff accounts; QA-B2.
- Yes/no on the S7 final text when shown.
