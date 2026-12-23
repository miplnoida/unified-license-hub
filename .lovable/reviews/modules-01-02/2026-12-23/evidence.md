# Modules 01–02 run, 23 Dec 2026 (isolated draft) — EV-E3-M0102-R1

Parked at the user's request before the consolidated report was written.

Done and saved
- T01-04-A/B/C run on a prudential (non-AML) deadline policy for QA-B1; results are in workbook v25, sheet "Modules 01-02 run".
- Account lockout built (0320, 0321, secure-sign-in) and checked; details in the same sheet.
- Fixes: 0318 regulator choices, 0319 date order, policy page access for prudential rights, plain refusals.
- Tests: secureSignIn (6), policyRefusalWording (5), plus existing sign-in/reset tests: 42 passed.
- Scripts used are in this folder. Test accounts: db/snapshots/08-m01-m02-policy-and-lockout-personas.sql.

Not done
- 15-minute lock expiry not observed. State when parked (database time, account, lock end):
  12:40:02|25|12:44:50
  12:40:02||12:44:53
- Emailed reset-link unlock not followed end to end (simulated session only).
- Two-step sign-in and forced password change not rerun in the browser after the sign-in change.
- Consolidated PDF report, functional tracker, rollback notes, AGENTS rule for the sign-in step, independent code review.
- Workbook v25 "Lockout - 15-minute expiry" line points here; update it once expiry is observed.

Rollback
- Screens: revert AuthContext.login and Profile to call the sign-in service directly; remove secure-sign-in.
- Database: restore second_factor_request_gate / second_factor_satisfied without the lock test; the lockout table and routines can stay unused. 0318/0319 are reversed by restoring the earlier register-options routine and dropping trg_supervisory_policy_component_period_guard.
