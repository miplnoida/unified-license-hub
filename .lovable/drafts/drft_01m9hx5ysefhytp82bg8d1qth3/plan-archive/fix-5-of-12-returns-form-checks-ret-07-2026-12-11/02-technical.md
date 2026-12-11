# Technical details

## Migration `0104_returns_form_checks` (journal idx 104 + snapshot)

- `returns_save_form_check(_payload jsonb) RETURNS uuid` — SECURITY DEFINER, `search_path = public`
  - `PERFORM returns_require('manage_config')`, then the regulator scope test in `03-decisions.md` (helper `returns_config_scope_require(_form_template_id)`, service role only).
  - Create: `form_template_id` must exist and be a return form (`form_type IN ('return','returns')`); `rule_code` trimmed, upper-cased, `^[A-Z][A-Z0-9_]{2,63}$`, unique per form (clear error instead of the raw constraint).
  - Edit (`id` given): form and code cannot change; unknown id is an error.
  - `label` and `message_template` required (trimmed, length limits); `lhs_field` required; `rhs_fields` 1..20 distinct, none equal to `lhs_field`; every field must exist on the currently published version and be numeric (see `04-approved-additions.md`); `tolerance` numeric >= 0; `severity` ERROR or WARNING; `is_blocking` stored as `severity = 'ERROR'` so the flag can never disagree with what blocks submission.
  - `expression` is written by the server as `lhs = rhs1 + rhs2 …` (display only, as today).
  - New checks start active unless `is_active` false is given; edit does not change the active state.
  - Audit: `create_audit_log('return_form_check', id, 'RETURN_FORM_CHECK_CREATED' | 'RETURN_FORM_CHECK_UPDATED', {before, after})`. An edit that changes nothing writes nothing and says so.
- `returns_set_form_check_active(_check_id uuid, _active boolean, _reason text DEFAULT NULL) RETURNS void` (see `04-approved-additions.md`)
  - Same permission and regulator scope test; unknown id or unchanged state raises a clear error; audit `RETURN_FORM_CHECK_ACTIVATED` / `_DEACTIVATED`.
- Grants: `REVOKE ALL … FROM PUBLIC, anon`; `GRANT EXECUTE … TO authenticated, service_role`.
- No table, policy, grant or row changes on `return_form_validation_rules`.

## Frontend

- `src/hooks/useReturnFormChecks.ts`: list (read through existing staff read rule, joined to form name and regulator), form/field options, two mutations calling the commands, invalidation.
- `src/lib/returnFormCheck.ts` (+ test): input validation mirroring the server and the "Total = A + B" wording.
- `src/components/admin/returns-config/FormChecksPanel.tsx`: table, dialog, `PermissionGate module="returns_management" action="manage_config"` around Add, Edit, Activate/Deactivate, Save; `WorkingRegulatorBar module="returns_management"`; confirmation before deactivating (SweetAlert2); read failure shown as an error, not an empty list.
- `ReportingMetricsConfig.tsx`: one new tab "Form checks".
- `LegacyReturnsConfigNote` component used on `ManageValidations.tsx` and `DueDatesPage.tsx`.

## Verification and records (`.lovable/reviews/returns-prudential/fix-05/`)

- `verify-fix05.sql` in one rolled-back transaction, synthetic form only: create, duplicate code, unknown field, total field repeated, negative tolerance, non-return form, edit with before/after audit, no-change edit, deactivate/activate with audit, repeat state refused, signed-in user without permission refused, anon cannot execute, a deactivated check no longer appears in `returns_validate_filing` results and a re-activated one does, sealed version results unchanged, the 19 existing rows unchanged (md5 before/after).
- Browser check of the tab and the two legacy notes with a QA administrator account; anything not exercised is reported as not run.
- `rollback-0104.sql` (drops the two commands only), `before-0104/`, review note, typecheck and full unit run compared with the 9-failure baseline, action-coverage scan for the new buttons.
