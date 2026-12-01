# DEF-E4-01 — role-assignment authority (source review + live definitions, 2026-12-01). Nothing was written.

## Paths that assign roles
| Path | Who may call | What it checks | Gap |
|---|---|---|---|
| `create-web-user` (account creation) | `user_management.create` | Caller permission only | Applies any role ids sent, with full backend access. No check that the caller may grant them. The break-glass protection of the role-assignment routine is not applied here |
| `sec_assign_user_roles` (Edit roles) | Super Admin, or `user_management.edit`, or `role_management.assign` | Role exists and is active; Super Admin role (break-glass) only by a Super Admin; no self-grant (trigger) | Any other role can be given to any other account, including System Administrator (153 permissions) and Legacy Admin (144) |
| direct table writes | signed-in users | `sec_user_roles`: read rule only, so writes are refused. `user_roles`: Super Admin only. `user_dynamic_roles`: insert/delete allowed to the built-in "admin" or "super_admin" level, plus two guard triggers (not exercised) | The built-in "admin" level is handed out automatically by role mapping (see below) |

## Live facts
- Super Admin is the only break-glass role. System Administrator, Legacy Admin and Approver/Decision-Maker map to the built-in "admin" level in the current role catalogue.
- In the older role list still read by `create-web-user`, **System Administrator maps to the built-in "super_admin" level**. An account created with that role by a user-management holder would receive the Super Admin sign-in level. Not exercised.
- Observed in existing data: `qa-e4-approver`, created by the Security Administrator, holds the built-in "admin" level through its role mapping.
- Security Administrator holds `user_management.create/edit/view` and `role_management.*` (17 permissions): it can create accounts, assign roles and edit role permissions.
- Self-grant is refused by `trg_sec_user_roles_no_self_grant`, so the route is two-step: create or pick a second account, give it a high role, sign in as it.

## Status
Confirmed at backend level by source and live definitions. Runtime not exercised: no account was created with an elevated role, no role row was written, no Super Administrator grant attempted. Signed-out calls to `create-web-user` return 401 (earlier check). A refusal test from a QA account without user-management permission is pending (needs that account's sign-in).

## Related findings from the same review
- DEF-E4-02: `toggle-user-status` (reset password / activate / deactivate) checks only `user_management.edit`; the target is not restricted, so that holder can reset any account's password, including a Super Administrator's. Not exercised.
- DEF-E4-03: the Security Administrator sees only its own row in Employee Management (Total Users 1), so it cannot reset passwords or edit accounts it created from the screen.

## Proposed first activity of Batch 2 (for approval there)
One shared authority rule used by both paths: a caller may grant a role only if a Super Admin, or if the role is not privileged (not break-glass, not mapped to the built-in admin/super-admin level) and the caller holds role-assignment permission; the same target restriction for password reset and status change; tests for each refusal; exact SQL and undo supplied before anything is applied.
