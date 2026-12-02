# Consolidated execution request v2 - 2 Dec 2026

Nothing here is applied or deployed. S1 is already applied (see `s1/s1-results.md`). Statements and undo are in `sql/v2/`; function changes are in `proposed/`. Order: S12, S2, S3+S4, S5, S6, S7, then S9-S11.

| Item | Defect | State of the exact change | Needs |
|---|---|---|---|
| S12 Sign-up cannot produce a staff profile | DEF-E4-11 Critical (new) | Design below; exact statement NOT yet written | reading of every account-creating function |
| S2 Role authority, strict | DEF-E4-01/02/12 | Exact: `sql/v2/s2-role-authority.sql` + undo | - |
| S3 Account creation | DEF-E4-01 | `proposed/create-web-user.diff` - must be updated to pass regulator/institution and operation `create` | S2 |
| S4 Reset / status / edit / delete | DEF-E4-02 | `proposed/toggle-user-status.diff`, `manage-web-user.diff` - delete must pass operation `delete` | S2 |
| S5 Portal defaults | DEF-E4-09 | Exact: `sql/v2/s5-...` + undo | - |
| S6 Portal access requests | DEF-E4-06 | Exact: `sql/v2/s6-...` + undo (strict scope) | - |
| S7 Account visibility, scoped | DEF-E4-03 | Exact: `sql/v2/s7-...` + undo | S2 |
| S9 Correspondence | DEF-E3-84 | S9a diff exists; recipient binding and audited exception NOT yet written | - |
| S10 Internal overdue notices in-app only | DEF-E4-04 | NOT yet written (event channel setting to be identified) | - |
| S11 Receipt issue | DEF-E4-07 | Design below; exact statement NOT yet written | - |
| S8 Forgot-password email | DEF-E4-05 | No change; case stays Partial/Blocked | - |

## S2 v2 - what changed for your decisions
- **Strict scope:** an administrator with no regulator assignment reaches nobody; an account with no resolvable regulator is reachable only by a Super Administrator. Current data: 1 of 65 accounts carries a regulator, so until staff are assigned regulators, account and role administration is effectively Super-Administrator-only. This is the intended safe default but you should expect it.
- **Protected roles** (Super Admin, System Administrator, Legacy Admin, Approver/Decision-Maker, Security Administrator, and any role able to create or edit accounts or roles): Super Administrator only. Role-level mappings untouched.
- **Operation-specific permissions:** assign roles -> `role_management.assign`; create -> `user_management.create`; delete -> `user_management.delete`; edit, reset password, status -> `user_management.edit`. `user_management.edit` no longer allows role assignment.
- **No self-elevation; removal checked like granting** (every role added or removed must be grantable by the actor).
- **Legacy path closed:** direct writes to the older role list become Super-Administrator-only (DEF-E4-12).
- **Institution scope:** an institution account resolves to its institution's lead regulator.
- **Scoped regulator edit restored** for account administrators (removed by S1), limited to targets and regulators inside their own scope.
- Tests (rolled back): Security Administrator with and without a regulator; assign ordinary role in scope -> allowed; out of scope, protected role, self, administrator target -> refused; removal of a protected role -> refused; direct write to the older list as built-in admin -> refused; Super Administrator -> all allowed.
- Backup: live text of `sec_assign_user_roles`, the two policies and the S1 trigger function are in the undo file / `s1/before-snapshot-profiles.txt`.

## S7 v2
One read rule: holder of `user_management.view` sees an account only when its regulators are inside the holder's own. No global visibility for Security Administrators. Search, details and exports on the Employee Management page read the same table, so the rule covers them; any backend export function that reads with service rights must be checked before S7 is called complete.

## S12 - sign-up (new, Critical, design)
`handle_new_user` copies `role` and `user_type` from the sign-up details into the profile for staff roles. Proposed rule: the trigger always creates an applicant-level profile (or the pre-licensee record); staff and institution roles are written afterwards by the account administration functions, which already run with service rights. Before the exact statement can be written I must confirm that `create-web-user`, `approve-pre-licensee`, `register-pre-licensee`, `bootstrap-break-glass-admin` and the certification fixture function each set the profile role themselves. Until then: not exercised, and no applicant or portal case is run.

## S11 - receipts (design)
The applicant journey itself calls `payment_receipt_issue` after a settled payment (NewApplication), so simply adding `fee_management.edit` would break automated receipts. Proposed: an internal routine (not callable by signed-in users) issues the receipt at settlement; the callable routine requires `fee_management.edit` plus payment scope; payers keep view and download of their own issued receipts. Exact text follows after reading the settlement path.

## Screen permission corrections tied to this request
The seven label-only buttons (access-request review x2, decision x2, receipt issue, and the two portal request actions) get real hiding in the same change as S6 and S11, and are then verified three ways.
