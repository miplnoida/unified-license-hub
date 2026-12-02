# Security remediation and continuation of the 369-case certification

Baseline kept: 369 total, 75 PASS, 26 Partial, 8 Blocked, 236 Not tested, 24 Frozen. All holds and restrictions in section G of your instruction stay as they are. Nothing below has been applied.

## What approving this plan authorises

1. Applying the revised S1 change shown in full below to the shared database, with its tests and undo.
2. Screen and code corrections that need no database or backend-function change (sections C and D).
3. Running the open cases that do not depend on unfixed authorization controls.
4. Preparing, but not applying, one consolidated execution request for S2 to S7 and S9 to S11.

It does not authorise S2 to S11 database changes or backend-function deployments. Those come back to you once, as one request with exact statements, dependencies, backups and undo.

## Step 1 - S1, revised (DEF-E4-08, Critical)

Confirmed today from the live database and the source:

- Signed-in users can update profiles but cannot insert or delete them, so the only open direct path is UPDATE (an upsert on an existing row is an update).
- Two update rules exist: a user on their own row, and the built-in admin levels on any row. No trigger limits which fields change.
- The forced-password flag is cleared by the Change Password screen with a direct write to the user's own row, so any signed-in user can clear it without changing the password.
- Three server commands write profiles: `assign_primary_user` (refuses anyone below the built-in admin level), `sec_assign_user_roles` (tightened under S2), and `cert_v2_repair_web_user_links` (stops at the certification guard). Account creation runs only from the sign-up trigger, which signed-in users cannot call.
- Backend functions that write profiles: `create-web-user`, `manage-web-user`, `toggle-user-status`, `approve-pre-licensee`, `bootstrap-break-glass-admin`, `cert-v2-user-fixtures`. Their caller checks are S3/S4 work; S1 does not loosen them.

Changes against the earlier draft:

- The forced-password flag becomes the eighth protected field.
- The rule also fires on INSERT, as a second lock in case insert rights are ever granted.
- A signed-in write with no resolvable user is refused instead of allowed.
- The earlier exception (an account administrator may change another account's regulator) is removed. Until S2 delivers the scoped rule, only a Super Administrator can change a regulator by direct write. Effect: in Employee Management, a non-Super-Admin saving a profile with a changed regulator is refused; name and photo still save.

### S1a - backend function `complete-password-change` (new)

Takes the signed-in caller and a new password, checks the minimum length, sets the password with the administration API, then clears the flag for that same user only. It accepts no user identifier, so one user cannot act for another. The Change Password screen calls it instead of writing the flag. Profile and Reset Password screens are unchanged. No email is sent.

Deployed before S1b so the forced password change never breaks.

### S1b - exact statement

```sql
CREATE OR REPLACE FUNCTION public.trg_profiles_protect_privileged_columns()
RETURNS trigger LANGUAGE plpgsql SET search_path TO 'public' AS $fn$
DECLARE uid uuid := auth.uid();
BEGIN
  -- Server commands and backend functions run as their owner / service role and are not narrowed here.
  IF current_user NOT IN ('authenticated', 'anon') THEN RETURN NEW; END IF;

  IF TG_OP = 'UPDATE'
     AND NEW.id IS NOT DISTINCT FROM OLD.id
     AND NEW.role IS NOT DISTINCT FROM OLD.role
     AND NEW.user_type IS NOT DISTINCT FROM OLD.user_type
     AND NEW.licensee_id IS NOT DISTINCT FROM OLD.licensee_id
     AND NEW.role_id IS NOT DISTINCT FROM OLD.role_id
     AND NEW.status IS NOT DISTINCT FROM OLD.status
     AND NEW.email IS NOT DISTINCT FROM OLD.email
     AND NEW.regulator_id IS NOT DISTINCT FROM OLD.regulator_id
     AND NEW.force_password_change IS NOT DISTINCT FROM OLD.force_password_change THEN
    RETURN NEW;
  END IF;

  IF uid IS NOT NULL AND public.is_super_admin(uid) THEN RETURN NEW; END IF;

  RAISE EXCEPTION 'profile_privileged_field_protected' USING ERRCODE = '42501',
    DETAIL = 'Role, account type, institution, regulator, status, email and the password-change requirement are changed only through the account administration functions.';
END $fn$;

DROP TRIGGER IF EXISTS trg_profiles_protect_privileged_columns ON public.profiles;
CREATE TRIGGER trg_profiles_protect_privileged_columns
  BEFORE INSERT OR UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.trg_profiles_protect_privileged_columns();
```

Undo:

```sql
DROP TRIGGER IF EXISTS trg_profiles_protect_privileged_columns ON public.profiles;
DROP FUNCTION IF EXISTS public.trg_profiles_protect_privileged_columns();
```

Undo of S1a: restore the previous Change Password screen and delete the new function. Undo S1b first.

### Checks before applying

- `is_super_admin` can be run by signed-in users (the rule calls it as the caller). If not, I stop and report instead of widening rights.
- Snapshot of the current profile rules, triggers and grants saved with the evidence.

### Tests (synthetic QA accounts, one rolled-back transaction, no rows kept)

| As | Action | Expected |
|---|---|---|
| QA non-admin | change own role, account type, institution, regulator, status, email, role link | refused, each one |
| QA non-admin | clear own password-change requirement directly | refused |
| QA non-admin | change own name, phone, photo, department, bio | allowed |
| QA non-admin | insert a profile row | refused |
| Built-in admin, not Super Admin | change another account's role or regulator directly | refused |
| Super Administrator | change another account's regulator | allowed |
| Server command | `sec_assign_user_roles`, `assign_primary_user` on QA rows | still update the profile |
| Browser | forced password change for a QA account end to end | flag cleared, lands on dashboard, zero emails queued |

### Read-only review, no corrections

Report of existing profile and role inconsistencies (profile role versus assigned roles, account type versus institution link, staff markers on external accounts, accounts with the flag still set). Historical records are not changed; anything needing correction is listed for your decision.

## Step 2 - consolidated execution request (prepared, not applied)

One request, in your order, each with exact statements, undo, dependencies and tests:

- S2 role authority, rewritten for your decisions: strict regulator scope (no regulator assignment means no reach, never unrestricted); protected roles incl. Approver/Decision-Maker assignable by Super Administrator only; role-level mappings untouched; institution scope; assign, edit and remove each need their own permission; no self-elevation; no unauthorised removal; canonical, dynamic and legacy assignment paths all go through it. Restores the scoped regulator edit removed in S1.
- S3 account creation: roles, built-in level, regulator and institution checked before anything is created, so a refusal leaves no account and no partial profile.
- S4 reset, activate, deactivate, edit, delete: target-account checks; QA reset proven to queue no email.
- S5 portal-defaults routine: backend only, after confirming every legitimate caller.
- S6 portal access requests: permissions plus strict regulator and institution scope; requester, reviewer and decider separation kept.
- S7 revised: account list, search, details and exports limited to the administrator's management scope; Super Administrator global.
- S9 correspondence: sender needs the sending permission and access to the source record; recipients limited to participants, the applicant or eligible institution members; audited exception category; QA suppression kept.
- S10 internal overdue-action notices in-app only; monitoring unchanged; historical emails untouched; impact statement.
- S11 manual receipt issue limited to finance staff with fee edit rights and scope; own-receipt view and download kept; automated receipts for settled payments kept.
- S8: no change; recovery email stays unverified and its case stays Partial or Blocked.

## Step 3 - screen permission corrections (section C)

- Replace label-only marking with real hiding at the action sites where the server enforces a permission, using that same permission.
- The seven sites whose server check is missing are completed with S6 and S11, then verified three ways: authorised user can act, unauthorised user cannot see it, direct request is refused.
- Test assertions are not edited.

## Step 4 - lint (section D)

Fix the hook-order error and the unnecessary-escape error; review the 130 hook-dependency warnings and fix only real functional defects; record the explicit-any debt; add no new violations; CI unchanged. Typecheck, build and full regression after each batch, with the remaining lint failure reported as is.

## Step 5 - functional execution

Starting in the same turn as S1:

- Independent cases from the existing inventory and execution groups that touch no applicant, portal or security-sensitive staff action.
- Read-only diagnosis of the section F blockers (Primary User provisioning, Fit & Proper committee and determination, supervisory plan creation, returns configuration and submission, payment visibility and reconciliation, examination creation and closure, conduct signal creation, document permissions, maker-checker, grant preservation, workflow and notification defects). Fixes that need no backend change are made; the rest go into the consolidated request.

Waiting on you:

- Reset of the four existing QA accounts.
- Creation of QA-B2. Then the approved one-row Fit & Proper setting, Institution C, and cross-regulator tests.
- Approval of the consolidated request, which opens applicant, portal and security-sensitive staff cases.

A blocked case is recorded with its exact dependency and work moves to the next independent case.

## Step 6 - reporting after each execution group

Workbook, tracker and defect register updated with: newly passed case IDs, remaining IDs and blockers, features out of 123, journeys out of 26, defects fixed and retested, security changes applied, regression results, actual emails delivered, QA cleanup obligations, GO/NO-GO.

## Cleanup additions

The S1 trigger and the new function are permanent security controls, not QA artefacts. The QA-B2 setting row and all QA accounts remain on the cleanup checklist.
