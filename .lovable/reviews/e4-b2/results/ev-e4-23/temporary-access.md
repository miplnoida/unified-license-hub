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
