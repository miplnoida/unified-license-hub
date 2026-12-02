# Execution list: unfinished E4 security and functional work

All earlier holds stay in force: no real emails or payments, no publishing, no scheduler activation, no scanner bypass, no changes to genuine records, no AML/CFT work, CI checks and test assertions unchanged. Nothing in the database is changed and no backend function is deployed without your item-by-item approval.

## 1. Role assignment permission (your decision: the dedicated "assign role" permission)

Confirmed this turn:
- Three keys exist in the role module: `assign_role` ("Grant or revoke role assignments to users"), `assign` (registered as a legacy alias for role assignment) and `assign_permissions` (editing what a role contains).
- The live account-editing command and the prepared S2 package both check the legacy `assign`. No screen or backend function checks `assign_role`. The role editor uses `assign_permissions`.

Work:
- Make `assign_role` the single key for assigning and removing roles in S2/S3/S4, the two account functions and the user screens. Leave `assign_permissions` for editing role contents only.
- Keep `assign` in the catalogue as a retired alias that grants nothing. No account or role receives a new permission automatically.
- Ordinary roles: holders of `assign_role`, within strict regulator scope, target-account protection, institution restriction and no self-elevation. Protected roles: Super Administrator only.
- Add a test that fails if any role-assignment path checks a different key.

## 2. Security packages (prepared, compiled and tested in rolled-back transactions only)

1. S12 (public sign-up) final exact package, first in the approval order.
2. S2/S3/S4 and S6 recompiled after the "all regulators" change and the permission-key change.
3. Multi-regulator scenarios run on synthetic QA records inside a rolled-back transaction: only A refused; only B refused; both allowed with the permission; expired or future-dated assignment refused when remaining scope is insufficient; missing operation permission refused; Super Administrator allowed. Reported as executed or prepared, case by case.
4. S13 corrected to resolve an institution's regulators from the institution-regulator records (not the lead officer field) under the same strict rule; S7 rewritten to the same scope policy.
5. S7, S10, S11, S13, S15 compiled and tested.
6. DEF-E4-15: profile-change audit package (which fields, who, when; no credential values).
7. Flagged test Super Administrator removal package finalised (one legacy role row; account, block and history preserved).
8. One consolidated approval document: each item separately approvable, with exact change, dependencies, impact, tests and undo.

## 3. Role editor tick-box defect

Likely cause found in the editor: the module tick-box selects only ordinary actions, but shows "ticked" only when sensitive actions are selected too. For a module with sensitive actions the box therefore never appears ticked and clicking it never switches to "clear". To be confirmed in the browser before the fix.

Fix and verify in the browser with the QA administrator: module select, module deselect (only that module's intended permissions), individual tick, partial state shown, save and reopen, canonical-only and direct permissions not silently dropped, protected permissions refused for unauthorised users. Add tests for the selection rules.

## 4. Functional execution

Continue the independent cases with the QA administrator and signed-out browser (T02-05 role creation, T19-04-B/C, audit export, role catalogue), fix defects found and retest. Blocked cases are recorded with their dependency and skipped, not waited on.

## 5. Regression and records

Full regression suite, typecheck and build. Update the workbook, tracker and defect register together from the 77 / 30 / 8 / 230 / 24 baseline. Final report in the format you listed.

## Technical details

- Files: `.lovable/reviews/e4-b2/sql/v3/*` (S2, S6, S12, flagged account), new v3 files for S7, S10, S11, S13, S15 and DEF-E4-15, `proposed/` edge functions `manage-web-user` and `create-web-user`, `src/pages/admin/RoleManagement.tsx`, `src/hooks/useRoles.ts`, role-selection helpers and tests.
- Scope rule: actor's active, in-date regulator set must contain every regulator of the institution (`<@`), else Super Administrator only.
- Compile and test method: each package run inside a transaction that is rolled back, with record counts compared before and after.

## Still needed from you

- Approval to leave planning so the work above can run.
- Item-by-item approval of the packages once the consolidated document is ready (S12 first).
- Reset of the four existing QA staff accounts; creation of QA-B2.
