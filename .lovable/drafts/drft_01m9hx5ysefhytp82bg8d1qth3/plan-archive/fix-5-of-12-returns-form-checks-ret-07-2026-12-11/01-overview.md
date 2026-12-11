# Fix 5 of 12 — Returns form checks (RET-07)

No business rows change. The 19 existing checks are left exactly as they are.

## What I found

- Form checks live in `return_form_validation_rules` (19 rows, all active, all the same "Balance sheet must balance" check, all on forms of Saint Lucia FSRA; 10 of the 19 forms are attached to a return definition).
- Signed-in users can only read that table. There is a staff write policy, but no write grant behind it and no command, so a check really can only be added by migration. Confirmed.
- `returns_validate_filing` uses only these parts of a check: the form, the total field, the list of fields added together, the tolerance, severity, blocking flag and message (with `{lhs}`, `{rhs}`, `{diff}`). The stored `expression` text is display only and is never evaluated.
- Submission is blocked by severity ERROR (`can_submit = errors = 0`); the separate blocking flag does not decide it.
- The legacy "Manage Validations" page (`/admin/returns/validations`) edits `return_validation_rules` per legacy return configuration. Nothing in the current filing path reads it. Confirmed.
- The file titled "Returns Configuration" (`RegulatoryMetricsAdmin.tsx`) is no longer opened by any route. `/returns/configuration` redirects to the live screen "Reporting & Metrics Configuration" (`/admin/regulatory-data-model/reporting`: Return Definitions, Obligation Rules, Regulatory Metrics, Data Integrity), which is already limited to `returns_management.manage_config`. The new tab goes on that live screen.
- Checks are regulator-scoped through their form (`form_templates.regulator_id`). The sibling tabs on that screen show no Working Regulator bar, and the sibling commands (`returns_save_definition_form` and others) check only `manage_config`.

## What will change

1. Two server commands
   - Save a form check (create or edit): requires `returns_management.manage_config`, validates the input, writes an audit record with the values before and after.
   - Activate / deactivate a form check: same permission, a reason of at least 10 characters when deactivating, audit record for every change; asking for the state it already has is refused with a clear message and writes nothing.
   - No delete command. A check that is no longer wanted is deactivated, so past results stay explainable.
2. "Form checks" tab on the live Returns configuration screen
   - Lists code, name, form, rule in words ("Total = A + B"), tolerance, severity, status.
   - Add, Edit and Activate/Deactivate, each wrapped in `PermissionGate` for `returns_management.manage_config`.
   - Working Regulator bar shown inside this tab only; the list and the form picker for a new check follow it, per the `src/AGENTS.md` rule. The other four tabs are not touched.
3. Legacy note on the Validations and Due Dates pages, exact wording:
   "These apply only to legacy returns. For current returns, use Returns Configuration (Return definitions and Form checks)." with a link to the live screen. Nothing else on those pages changes.

## What stays the same

- `returns_validate_filing` is not changed: a check is still "one field equals the sum of other fields, within a tolerance". Free-form formulas are not introduced.
- Sealed versions keep the results already stored; an edited or deactivated check affects only later validations of unsealed versions.
- The legacy validation table, its screen behaviour and the Due Dates logic.
- The unused staff write policy on the table is left as is (it has no grant behind it) and listed in the review note.

