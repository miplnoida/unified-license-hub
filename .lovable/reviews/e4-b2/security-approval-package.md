# Consolidated security approval package - 2 Dec 2026

Nothing in this package is applied or deployed. Each item can be approved or rejected on its own. Database statements and their undo are in `sql/`; proposed function changes are in `proposed/` as a full file plus a diff against the deployed source. All findings are from source and live definitions; none was exercised by a mutating call.

Recommended order: S1 first (critical), then S2 with S3 and S4 (they depend on S2), then S5, S6, S7. S8 to S11 need a decision before exact changes are written.

| Item | Defect | Severity | Type | Depends on |
|---|---|---|---|---|
| S1 Protected profile fields | DEF-E4-08 | Critical | Database trigger | none |
| S2 One role-authority rule | DEF-E4-01, 02 | High | Database functions | none |
| S3 Account creation uses S2 | DEF-E4-01 | High | Function redeploy `create-web-user` | S2 |
| S4 Reset / status / edit / delete use S2 | DEF-E4-02 | High | Function redeploy `toggle-user-status`, `manage-web-user` | S2 |
| S5 Portal-defaults routine closed to signed-in users | DEF-E4-09 | Medium | Grant change | none |
| S6 Portal access requests: permission and scope | DEF-E4-06 | High | Database functions | none |
| S7 Account administrators can see the account list | DEF-E4-03 | Medium | Access rule | S1 recommended first |
| S8 Forgot-password email | DEF-E4-05 | Medium | Decision | - |
| S9 Correspondence sending | DEF-E3-84 | Medium | Function redeploy `send-correspondence` | S9b needs a decision |
| S10 Internal overdue-action emails | DEF-E4-04 | High | Decision | - |
| S11 Receipt issue | DEF-E4-07 | Medium | Decision | - |

## S1 - Protected profile fields (DEF-E4-08, Critical, new)
**Root cause.** The profile table lets every signed-in user update their own row ("Users can update own profile"), all columns are writable for signed-in users, and no trigger restricts which fields change. The fields `role`, `user_type`, `licensee_id`, `regulator_id`, `status`, `role_id` and `email` are trusted elsewhere: `is_internal_staff` (used by 139 access rules) accepts `user_type = 'employee'` or a staff `role` on the profile; `manage-web-user` decides "is administrator" from the profile `role`; 18 database routines and 4 table rules resolve the user's institution from the profile `licensee_id`.
**Effect if used.** Any signed-in account, including an applicant, could mark itself as staff or attach itself to another institution. Not exercised.
**Change.** `sql/s1-profile-privileged-columns.sql`: one BEFORE UPDATE trigger. A direct write by a signed-in user may no longer change those seven fields; a Super Administrator may; an account administrator (`user_management.edit`) may change another account's regulator only (the existing Employee Management edit). Writes made by backend functions and by existing server commands are not affected. Name, photo, phone, department, bio and the forced-password flag stay editable.
**Impact.** No screen writes these fields on the user's own row (checked: only Employee Management and Change Password write profiles directly). Residual, not changed here: a user can still clear their own forced-password flag by a direct write.
**Tests (all inside one rolled-back transaction, TEST accounts only).** As a non-admin QA account: change own `role`, `user_type`, `licensee_id`, `status` -> refused; change own name -> allowed. As Super Administrator: change another account's regulator -> allowed. Run `sec_assign_user_roles` for a QA account -> profile `role_id` still updates. Prerequisite check: `is_super_admin` and `has_permission` are executable by signed-in users (they already back table access rules).
**Undo.** `sql/s1-profile-privileged-columns.rollback.sql`.

## S2 - One role-authority rule (DEF-E4-01, DEF-E4-02)
**Root cause.** Each path decides authority differently and none checks hierarchy or target. `sec_assign_user_roles` protects only the Super Admin role; `create-web-user` checks nothing about the roles; reset, status, edit and delete check nothing about the target.
**Change.** `sql/s2-role-authority.sql` adds:
- `sec_role_is_protected(role)`: Super Admin; any role mapped to the built-in admin, super_admin or developer level in either role list; any role able to create or edit accounts or roles. Today that is Super Admin, System Administrator, Legacy Admin, Approver/Decision-Maker and Security Administrator.
- `sec_can_grant_role(actor, role)`: Super Administrator, or the role is active and not protected and the actor holds `role_management.assign` or `user_management.edit`.
- `sec_can_manage_user(actor, target)`: Super Administrator, or all of: not self; actor holds one of those permissions; target holds no protected role and no built-in admin level; target's regulators are inside the actor's.
- `sec_assign_user_roles`: the live text plus one block calling the two checks for every role added or removed.
**Regulator scope as proposed.** An actor tagged to regulators (profile regulator or active staff portfolio) can act only on targets inside those regulators. An actor with no tag is not narrowed. Current data: 1 of 64 accounts has a profile regulator; 21 active portfolios. A stricter rule (untagged administrators can manage nobody but untagged accounts) is a one-line change if you prefer it.
**Decisions for you.** (a) Approver/Decision-Maker is mapped to the built-in admin level, so under this rule only a Super Administrator can assign it. Keep that, or approve a separate change to its level mapping. (b) Lenient or strict regulator scope.
**Impact.** The temporary QA Security Administrator could no longer give itself-level or administrator roles to others, and could not reset an administrator's password. It can still create and manage ordinary staff. Roles already held are not changed.
**Tests (rolled back).** As Security Administrator: assign Licensing Officer to a QA account -> allowed; assign System Administrator, Security Administrator or Approver/Decision-Maker -> `role_not_grantable`; change roles of a Super Administrator or of itself -> refused. As Super Administrator: all allowed. Signed-in direct call of the three helpers -> refused (service only).
**Undo.** `sql/s2-role-authority.rollback.sql` (restores the live command text verbatim, drops the helpers).

## S3 - Account creation (DEF-E4-01) - needs S2
**Change.** `proposed/create-web-user.diff`: before any account is created, every requested role must pass `sec_can_grant_role`; an institution account must be for an institution inside the caller's regulator scope; the built-in sign-in level may not be admin, super_admin or developer unless the caller is a Super Administrator (covers a caller-supplied level and the older list's System Administrator -> super_admin mapping).
**Impact.** Employee Management and institution Web Users keep working for ordinary roles; refused requests return 403 with a plain message and create nothing.
**Tests.** Mocked unit tests for the three refusals and the allowed case; live negative call from the QA analyst (no permission -> 403) and from the QA administrator with a protected role (403, no account created, account count unchanged).
**Undo.** Redeploy the current source (`e4-b1/before-functions`).

## S4 - Reset password, status, edit, delete (DEF-E4-02) - needs S2
**Change.** `proposed/toggle-user-status.diff`, `proposed/manage-web-user.diff`: both call `sec_can_manage_user` before acting. `manage-web-user` also stops deciding authority from the profile `role` field and relies on the permission gate plus the target check.
**Impact.** A Super Administrator's or administrator's password can be reset only by a Super Administrator; nobody can deactivate or delete an account above them. No email behaviour changes.
**Tests.** Live negative calls as the QA administrator against a protected account (403, target unchanged); allowed reset of a QA officer account with zero notices queued.
**Undo.** Redeploy the current source.

## S5 - Portal-defaults routine (DEF-E4-09, new)
**Root cause.** `seed_external_portal_defaults(user, entity, role, actor)` has no caller check and any signed-in user may run it; it adds the Applicant or Regulated Entity User role to any account in the older role list, which a trigger mirrors to the built-in level. Whether the table's guard triggers stop this was not exercised.
**Change.** `sql/s5-seed-portal-defaults-revoke.sql`: only backend functions may run it (its only callers are `register-pre-licensee` and `approve-pre-licensee`).
**Tests.** Signed-in direct call -> refused; QA registration still receives the Applicant role.
**Undo.** `sql/s5-seed-portal-defaults-revoke.rollback.sql`.

## S6 - Portal access requests (DEF-E4-06, new)
**Root cause.** `entity_access_request_review` and `_decide` accept any staff member; no permission, no regulator scope. Separation of reviewer, decider and requester is already enforced.
**Change.** `sql/s6-entity-access-request-authority.sql`: review needs `license_management.workflow_action`, decision needs `license_management.approve`, and a regulator-tagged officer can act only on institutions of that regulator. Everything else is the live text.
**Impact.** Staff without those permissions lose the action; the buttons already carry the same permission labels.
**Tests (rolled back).** QA analyst -> refused; QA officer reviews, QA approver decides -> allowed; same officer deciding -> still refused.
**Undo.** `sql/s6-entity-access-request-authority.rollback.sql`.

## S7 - Account list for account administrators (DEF-E4-03)
**Root cause.** Profiles are readable only by the built-in admin and staff levels; Security Administrator has none, so Employee Management shows only its own row.
**Change.** `sql/s7-profiles-read-for-user-admins.sql`: one read rule for holders of `user_management.view`.
**Impact.** Read-only; Security Administrator sees all accounts. Apply S1 first so that wider visibility never pairs with editable privileged fields.
**Undo.** `sql/s7-profiles-read-for-user-admins.rollback.sql`.

## S8 - Forgot-password email (DEF-E4-05) - decision
The screen calls the sign-in service's own mailer, outside the central test-origin check. Options: (1) leave as is and never run forgot-password with QA accounts (`@qa.olras.invalid` cannot be delivered anyway); (2) screen-side skip for QA addresses (not a security boundary); (3) route reset emails through the central sender. Option 1 needs no change and is my recommendation for the certification period; T02-06 would be verified to the queue boundary only.

## S9 - Correspondence sending (DEF-E3-84 remainder)
**S9a, exact:** `proposed/send-correspondence.diff` - the sender must be able to read the source record under their own access rules before anything is recorded; unknown source types are refused.
**S9b, decision:** recipient binding. Proposed rule: the recipient must be a participant of the thread, the applicant or a current member of the institution on the source record; any other address is refused. Exact code follows once you confirm the rule.

## S10 - Internal overdue-action emails (DEF-E4-04) - decision
800 internal notices have no confirmed delivery and about 26 are added daily. No change is proposed until you decide whether these should be delivered by email at all or remain in-app only. Historical rows are not retried either way.

## S11 - Receipt issue (DEF-E4-07, new) - decision
`payment_receipt_issue` needs only view access, so the payer could issue their own receipt for a settled payment by a direct call. If receipts are meant to be issued by finance staff only, the change is one added check (`fee_management.edit`); if self-service is intended, the defect is closed as by design.

## Other observations (no change proposed)
- `cert_v2_zero_runtime` is runnable by signed-in users but stops at the certification guard, which is off.
- CI lint: the lint step fails on existing code (6,645 uses of `any`, 130 hook-dependency warnings, 2 others across about 900 files). It was hidden while the typecheck step failed first. Not weakened; needs your decision (DEF-E4-10).
