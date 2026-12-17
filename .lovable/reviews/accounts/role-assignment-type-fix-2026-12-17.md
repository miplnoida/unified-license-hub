# Role assignment save failure — 2026-12-17

- Report: Employee Management → Edit roles → Save Roles showed "operator does not exist: app_role = text"; nothing saved.
- Cause: last step of `sec_assign_user_roles` compared `user_roles.role` (app_role) with `profiles.role` (text) without a cast, so the statement failed and the whole save rolled back.
- Fix: migration `0121_role_assignment_type_fix.sql` — two casts to text in that step only. Authority checks, protected roles and guards unchanged.
- Exact SQL: `role-assignment-type-fix-2026-12-17.sql`; rollback (previous definition, not run): `rollback-role-assignment-type-fix-2026-12-17.sql`.
- Evidence: the mixed-type comparison fails as a plain read and succeeds with the cast; the stored routine now contains the cast; execute rights unchanged.
- Sweep: no other database routine or access policy compares the two role columns; `UserManagement.tsx` is the only screen calling the routine.
- Not verified: a live Save Roles in the browser (would change a real account's roles).
