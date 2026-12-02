# EV-E4-23: temporary access for qa-e4-admin (owner-approved plan, 2 Dec 2026)

Purpose: let the QA administrator create the first Primary User of QA-E3 Registration Applicant Ltd
(`c25f633d-2b01-4e80-9b7d-0aa5a48c6402`) through the normal Web Users screen. Exception to the
"no QA role changes" rule, approved with the plan. Removed straight after creation.

Findings before the change (read-only):
- qa-e4-admin (`5f810338-8f97-4a04-9b8e-784e4ae867af`): one role (Security Administrator), no regulator;
  already holds user_management view/create/edit; lacks license_management.view (page gate).
- The institution's only regulator is QA-B1 Regulator (`7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece`), from its sector.
- Narrowest existing role with license_management.view: "Read Only" (`19f6be02-bebd-4873-b7ee-75702fbf8da6`,
  6 permissions, view only).
- No profile exists for qa-e3-primary@qa.olras.invalid; no profile is linked to the institution.

## Grant (applied)

```sql
INSERT INTO public.sec_user_roles (user_id, role_id, status, effective_from, effective_until, assigned_by)
VALUES ('5f810338-8f97-4a04-9b8e-784e4ae867af', '19f6be02-bebd-4873-b7ee-75702fbf8da6', 'active', now(), now() + interval '3 hours', NULL);

UPDATE public.profiles SET regulator_id = '7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece', updated_at = now()
WHERE id = '5f810338-8f97-4a04-9b8e-784e4ae867af' AND regulator_id IS NULL;
```

The role row expires by itself after three hours even if the removal below were missed.

## Removal (reversal)

```sql
DELETE FROM public.sec_user_roles
WHERE user_id = '5f810338-8f97-4a04-9b8e-784e4ae867af' AND role_id = '19f6be02-bebd-4873-b7ee-75702fbf8da6';

UPDATE public.profiles SET regulator_id = NULL, updated_at = now()
WHERE id = '5f810338-8f97-4a04-9b8e-784e4ae867af' AND regulator_id = '7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece';
```

## Outcome (2 Dec 2026)

- Grant applied, then removed in the same session; qa-e4-admin verified back to Security Administrator only, no regulator.
- Not used: the preview is now signed in as the owner's genuine account, which must not be used, and the
  sandbox refuses to sign in as a named account ("Only workspace admins and owners can mint a session as a
  specific auth user"). The offered throwaway test user would be a replacement QA account and was not created.
- No Primary User was created; no account, membership, notice or email resulted.
- Correction to the plan: "Reset Password" on the Web Users tab does not display the temporary password; it is
  only emailed, and QA addresses are withheld. Creation likewise generates the first password in the browser
  without showing it. A QA portal account therefore has no visible first password on either screen.
- Institution page with the Web Users tab: `/admin/licensees/c25f633d-2b01-4e80-9b7d-0aa5a48c6402`.

## Second attempt, same day (owner signed the preview in as qa-e4-admin)

- Grant re-applied 14:20 UTC, removed 14:22 UTC; verified: Security Administrator only, no regulator.
- Primary User created through the Web Users screen: Ms. Marcia Joseph, qa-e3-primary@qa.olras.invalid
  (`b8f800c9-1c86-4801-a080-47f200a8aaed`), APPROVED membership, primary_user access, licensee_primary role.
- No credentials email queued; only three QA-origin role-change notices.
- First sign-in through the login page with the password generated in the test browser (never displayed or
  stored in the project), forced password change completed, portal dashboard opened.
- Observation (candidate DEF-E4-30, Medium, not fixed): after creation the creator's Web Users tab still showed
  "No web users linked to this entity" and "Create Primary User", because the list reads profiles directly and
  the creator could not read the new profile. The single-Primary rule would refuse a second attempt server-side.
- Observation: `/post-license/new` shows "No post-licence services are configured for this licence scope yet"
  next to a "Loading..." placeholder; QA-B1 has no post-licence service configured.
