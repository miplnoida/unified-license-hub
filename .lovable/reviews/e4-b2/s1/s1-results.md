# S1 results - 2 Dec 2026 (DEF-E4-08)

Applied: backend function `complete-password-change` (S1a) and trigger `trg_profiles_protect_privileged_columns` (S1b, migration `0035_s1_profiles_protect_privileged_columns`). Nothing else deployed or changed.
Before-snapshot: `before-snapshot-profiles.txt`, `before-ChangePassword.tsx.txt`. Test script: `s1b-rolled-back-tests.sql`.

## S1b - database tests (one rolled-back transaction, synthetic QA rows; post-check confirmed rows unchanged)

| As | Action | Result |
|---|---|---|
| QA analyst | own role | REFUSED profile_privileged_field_protected |
| QA analyst | own account type | REFUSED |
| QA analyst | own institution | REFUSED |
| QA analyst | own regulator | REFUSED |
| QA analyst | own status | REFUSED |
| QA analyst | own email | REFUSED |
| QA analyst | own role link | REFUSED |
| QA analyst | own password-change requirement | REFUSED |
| QA analyst | own profile ID | REFUSED |
| QA analyst | insert a profile row | REFUSED (no insert right) |
| QA analyst | own name, phone, photo, department, bio | ALLOWED, 1 row |
| QA analyst | another account's name / role | 0 rows (not reachable) |
| Built-in admin (QA approver), not Super Admin | another account's role | REFUSED |
| Built-in admin | another account's regulator | REFUSED |
| Built-in admin | another account's password-change requirement | REFUSED |
| Built-in admin | another account's name | ALLOWED, 1 row (existing rule) |
| Super Administrator | another account's regulator | ALLOWED, 1 row |
| Signed-out | another account's role | REFUSED (no right) |
| Super Administrator | `sec_assign_user_roles` on QA officer | profile role link UPDATED |
| Built-in admin | `assign_primary_user` on QA-E3 entity | success; profile role, type, institution UPDATED |

## S1a - function tests

| Check | Result |
|---|---|
| Invalid session token | 401 unauthorized |
| No session | 401 unauthorized |
| Inactive account (disposable test user), valid password | 403 account_inactive, nothing changed |
| Too-short password | 400, flag still set |
| Extra target user id in the request | 400 (unknown fields refused); target cannot be chosen |
| Missing password | 400 |
| Browser, disposable test user with the requirement set | forced to Change Password, function 200, dashboard opens, no longer forced; no direct profile write from the browser |
| Database after | flag false; audit row `profile_password_change` (no password content) |

Not exercised: a blocked (banned) account - the check is in the code but no blocked synthetic session was available. Password is changed through the standard account route with the caller's session; reauthentication rules of that route are unchanged.

## Notifications

One queue row exists for the disposable test user: `user.role_changed` (granted applicant), created by account creation at 05:54:19, before any S1a call; stamped QA origin (`test_marker_found`). The password change itself queued nothing.
