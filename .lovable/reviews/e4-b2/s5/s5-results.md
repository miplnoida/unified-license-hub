# S5 results - executed 2 Dec 2026 (DEF-E4-09)

Applied: migration `0036_s5_seed_portal_defaults_revoke` (exact reviewed statement). Nothing else changed.
Before-snapshot and rollback: `before-grants.txt`.

| Check | Result |
|---|---|
| Access list before | signed-in users, backend service, certification runner, sandbox reader, owner |
| Access list after | backend service, certification runner, sandbox reader, owner (signed-in users removed; nothing else changed) |
| 1. Signed-in ordinary user calls the routine (QA analyst, rolled back) | REFUSED, code 42501 |
| 2. Signed-out caller (rolled back) | REFUSED, code 42501 |
| 3. Granting a role row still seeds portal defaults through the trigger (QA officer, rolled back) | role row inserted 1; portal roles 1 -> 2 |
| 4. Backend-service call (QA analyst, rolled back) | ALLOWED; portal roles 1 -> 2 |
| Rows after tests | user_roles 75, sec_user_roles 63, profiles 64, pre_license_users 11 - identical to before |
| Browser code calling the routine | none |
| Emails | 0 actual, 0 simulated |

Registration / approval boundary: both backend functions call the routine with the backend-service client, which check 4 exercises. A full pre-licence registration through the browser was not run in this step because public account creation stays on hold until S12 is executed.
