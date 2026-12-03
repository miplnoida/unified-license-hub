# supabase/functions

- The sign-up routine gives every new account the public default; account-creating functions stamp the trusted account type and role label themselves, after their authorization gate — the server marker in app metadata is written after the account row exists, so it cannot be relied on at creation.
- Account functions decide target and role authority only through `sec_can_manage_user`, `sec_can_grant_role`, `sec_actor_covers_entity` — so screens, functions and database commands can never disagree.
- One active Primary User per institution: `create-web-user` refuses a second one via `primaryUserRule.ts`, writes the link before the membership and removes the account if provisioning fails — so account creation can never leave a second Primary or an orphan account; changes go through the replacement routine.
- Account deletion goes only through `deleteWebUser` (`manage-web-user/deleteAccount.ts`): nothing changes before the sign-in is removed, cleanup steps are repeat-safe, Primary User holders and accounts owning business records are refused — so a failure never leaves a half-removed account.
- `list-web-users` returns institution accounts only for institutions the caller covers under the all-regulators rule (`sec_actor_covers_entity`); uncovered single-institution requests answer 403.
- `cert_*`/`rc1_*` routines: `service_role` only; rollbacks never re-grant client roles.
