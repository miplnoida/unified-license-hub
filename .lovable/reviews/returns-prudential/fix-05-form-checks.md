# Fix 5 of 12 — Returns form checks (RET-07)

Date: 2026-12-11. Draft "Returns & prudential fixes". Migration `0104_returns_form_checks`.
No business rows change. The 19 existing checks, the table, its policies and grants, and
`returns_validate_filing` are untouched.

## Found before changing anything

- `return_form_validation_rules`: 19 rows, all active, all `BALANCE_SHEET_EQUATION`, all on Saint Lucia FSRA forms. Signed-in users had read access only; no command existed, so checks could only be added by migration.
- `returns_validate_filing` reads form, total field, added fields, tolerance, severity, blocking flag and message. `expression` is display only. Severity ERROR is what blocks submission.
- The legacy Validations page writes `return_validation_rules`, which the current filing path never reads.
- The file titled "Returns Configuration" (`RegulatoryMetricsAdmin.tsx`) is not routed; the live screen is Reporting & Metrics Configuration (`/admin/regulatory-data-model/reporting`).

## Built

Server (migration 0104):

| Routine | Who may run it | Purpose |
|---|---|---|
| `returns_save_form_check(jsonb)` | signed-in | create or edit |
| `returns_set_form_check_active(uuid, boolean, text)` | signed-in | activate / deactivate (reason of 10+ characters to deactivate) |
| `returns_form_check_field_options(uuid)` | signed-in | number fields of the published version, for the dialog |
| `returns_config_scope_require(uuid)` | service role only | permission + regulator scope of the form's regulator |
| `returns_form_check_fields(uuid)` | service role only | fields of the version serving now |

- Every command: `returns_management.manage_config` AND `regulatory_scope_allows(..., 'returns_management', 'manage_config', <form regulator>)`. Super Administrator unaffected. A form with no regulator: Super Administrator only.
- Fields: must be on the version serving now (published, start date reached, highest version in its window else highest started — same rule as `pickServedVersion`) and of type `number`, `decimal` or `calculated` (the form builder's numeric types in `src/types/formBuilder.ts`). The refusal names the field.
- Form and code cannot change after creation; `is_blocking` always equals `severity = 'ERROR'`; `expression` is written by the server.
- Audit (`create_audit_log`, entity type `return_form_check`): `RETURN_FORM_CHECK_CREATED`, `_UPDATED` (before/after rows), `_ACTIVATED`, `_DEACTIVATED` (with reason). A refusal writes nothing.
- No delete command.

Screen:

- "Form checks" tab on Reporting & Metrics Configuration (`FormChecksPanel`): list follows the Working Regulator bar (shown inside this tab only); Add, Edit, Activate/Deactivate and Save are each inside `PermissionGate returns_management.manage_config`.
- `src/lib/returnFormCheck.ts` mirrors the input, field and reason rules (10 unit tests).
- Legacy note on Manage Validations and Due Date Management, exact wording as requested, with a link to the configuration screen.

## Deviation from the approved plan

- One extra read-only routine, `returns_form_check_field_options`, so the dialog's field pickers use the server's own answer for "published version" and "number field" instead of a second browser implementation. It enforces the same permission and scope. Removed by the rollback.

## Verification

Run (server, one rolled-back transaction, synthetic records only): `verify-fix05.sql` → `verify-fix05-output-2026-12-11.txt`, 53 steps, no "NOT REFUSED":
- A: not signed in, no permission, scope without permission, permission with other regulator's scope (create, edit, deactivate, field options) all refused with no row change and no audit; scoped officer succeeds on regulator A; Super Administrator succeeds on regulator B and on the form with no regulator.
- B: 17 input refusals incl. unknown field, text field, draft-only field, scheduled-only field, form with no published version, non-return form.
- C: no-change edit, code/form change refused, edit with before/after audit.
- D: deactivate with no reason / spaces / 9 characters refused, 10 characters accepted and stored, repeat state refused, activate without reason, a check whose form lost its published version can still be deactivated.
- F: an added check is applied by `returns_validate_filing`, stops when deactivated, returns when re-activated; a submitted version keeps its recorded results.
- E: fingerprint of the existing rows unchanged (20 rows in this draft at the time of the saved run: the 19 original checks plus the one added through the browser on the synthetic form). Grants: anon none; the two helpers service role only.

Run (browser, test Super Administrator in this draft, normal screens): bar shown, 19 FSRA checks listed, empty save refused inline, pickers offer number fields only, add, edit (code and form locked), deactivate refused at 9 characters then accepted with reason, activate, clear notice when editing a check whose form has no published version, both legacy notes and the link. Four audit records found afterwards. The check added in the browser (`QA_F5_POSITION_BALANCE` on the synthetic form from `fix-05-fixtures.sql`) exists only in this draft's data.

Not run:
- Browser journey as a non-Super-Administrator scoped to one regulator (no such account holds `manage_config` in this draft; covered by the server checks only).
- Section 0 of `verify-fix05.sql` against the app. In this draft it lists all 19 checks as "form has no published version" because the draft's data has the checks but not their forms' versions; that says nothing about the app. Run it there before accepting.
- Nothing was checked against the app's own data.

## Rollback

`rollback-0104.sql` drops the five routines only. Checks created through the commands stay and keep being applied. `before-0104/README.txt` records that no earlier bodies existed.

## Follow-ups (not built)

- RET-17 — configuration commands that check only `returns_management.manage_config` and no regulator scope (read from their bodies on 2026-12-11): `returns_save_metric`, `returns_save_definition`, `returns_set_definition_status`, `returns_save_definition_form`, `returns_delete_definition_form`, `returns_save_obligation_rule`, `returns_bind_field_metric`, `returns_test_obligation_rule`, `returns_derive_entity_obligations`, `returns_generate_periods`, `returns_adopt_legacy_config`, `returns_classify_legacy`, `returns_migrate_legacy_filing`. The first seven are the commands of this screen.
- The Working Regulator bar offers regulators from the scope for `returns_management.edit` (shared list for 13 screens); the form-check commands test scope for `manage_config`. Where a role's two scopes differ the bar can offer a regulator the server refuses; the refusal is shown in plain words. Not changed here.
- The unused staff write policy `rfvr_manage_staff` on the table has no grant behind it; left as is.
- Buttons on the sibling tabs still carry `returns_management.create` / `.edit` labels while their commands check `manage_config`; not changed here.
