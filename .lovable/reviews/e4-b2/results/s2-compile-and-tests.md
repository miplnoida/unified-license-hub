# S2 v3 - compile check and rolled-back authority tests (2 Dec 2026)

Method: all 62 statements of `sql/v3/s2-role-authority.sql` were created inside one test that is cancelled at the end; the live system was not changed (confirmed afterwards: none of the new routines or triggers exists). Synthetic QA accounts only.

| # | Check | Result |
|---|---|---|
| - | All 62 statements compile | yes |
| A1-A3 | Privileged account detection: Super Administrator / QA analyst / flagged test account (legacy level only) | true / false / true |
| B1 | QA analyst manages QA officer | false |
| B2 | Super Administrator manages QA officer | true |
| B3 | Missing actor | false (fails closed) |
| B4 | Unknown operation name | false (fails closed) |
| B5 | Missing actor, regulator cover | false |
| B6 | Missing role id | false |
| C1 | Duplicate role ids | REFUSED duplicate_role_id |
| C2 | Empty (NULL) role id | REFUSED role_id_required |
| C3 | Unknown role id | REFUSED unknown_or_inactive_role |
| C4 | Unknown account | REFUSED unknown_user |
| D1 | QA analyst assigns Super Admin to self | REFUSED not_authorized |
| D2 | QA analyst assigns Super Admin to QA officer | REFUSED not_authorized |
| E1 | Direct insert into legacy role list as signed-in user | REFUSED (no table right) |
| E2 | Direct insert into older role list as signed-in user | REFUSED role_direct_write_refused |
| E3 | Direct delete from legacy role list as signed-in user | REFUSED (no table right) |
| F1 | Actor creates a regulator portfolio for self | REFUSED own_portfolio_refused |
| F2 | Actor creates a portfolio outside own regulators | REFUSED portfolio_regulator_out_of_scope |
| G1 | Non-Super-Administrator edits a protected role | REFUSED protected_role_edit_refused |
| G2 | Adds an account-administration permission to an ordinary role | REFUSED administration_permission_refused |
| G3 | Raises an ordinary role to Super Administrator level | REFUSED privileged_role_level_refused |
| H0 | Operational Super Administrators counted | 2 (flagged test account not counted - blocked) |
| H1 | Remove the level from the first of two | allowed, 1 row |
| H2 | Deactivate the last remaining one | REFUSED last_super_admin_protected |
| H3 | Remove the level from the last remaining one | REFUSED last_super_admin_protected |
| H4 | Remove one break-glass assignment | allowed, 1 row |
| H5 | Remove the last break-glass assignment | REFUSED last_break_glass_admin_protected |

Not executed: a true two-session concurrency run. Every removal path takes the same lock before counting (shown by H2/H3/H5 going through the shared guard), but two simultaneous sessions cannot be held with the tools available here; this is a post-execution check in the package.
