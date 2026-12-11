# Decision — regulator scope (answered)

- Both commands require `returns_management.manage_config` AND the administrator's regulator scope covering the regulator that owns the form. Super Administrator is unaffected.
- Server rule: after `returns_require('manage_config')`, the command reads `form_templates.regulator_id` for the check's form and calls the shared `regulatory_scope_allows(auth.uid(), 'returns_management', 'manage_config', <form regulator>, …)`. Refusal message: "This form belongs to a regulator outside your scope" (42501). Nothing is written and no audit record is created on a refusal.
- A return form with no regulator recorded (1 of the 40 return forms today) can be given a check only by a Super Administrator; others get a clear refusal. The form itself is not changed.
- On edit and on activate/deactivate the scope is tested against the form the check already belongs to (form and code cannot be changed).
- The list and the form picker follow the Working Regulator bar / active regulator, as `src/AGENTS.md` requires. The bar sits inside the Form checks tab only.
- The other configuration commands on this screen are not changed in this fix.

## Follow-up RET-17 (review note only, not built)

Configuration commands on this screen that check only the permission and no regulator scope, to be listed with their exact names after a read of each body: `returns_save_metric`, `returns_save_definition`, `returns_set_definition_status`, `returns_save_definition_form`, `returns_delete_definition_form`, `returns_save_obligation_rule`, `returns_bind_field_metric` (plus any others the read finds).

## One thing to know

The Working Regulator bar offers regulators from the administrator's scope for `returns_management.edit` (shared list used by 13 screens), while the new commands test scope for `manage_config`. Where a role's two scopes differ, the bar may offer a regulator the server then refuses; the tab shows that refusal in plain words. I will not change the shared bar list in this fix; it is recorded in the review note.

## Added verification

- Administrator with `manage_config` scoped to regulator A: create, edit, activate and deactivate succeed on a regulator-A form and are refused on a regulator-B form, with no row change and no audit record.
- Super Administrator succeeds on both and on the form with no regulator; a scoped administrator is refused on the form with no regulator.
- Permission without scope, and scope without permission, are both refused.
