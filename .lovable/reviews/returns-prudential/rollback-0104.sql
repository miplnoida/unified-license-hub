-- Rollback for migration 0104_returns_form_checks (Fix 5 of 12, RET-07).
-- Removes only the five routines the migration added. No table, policy, table grant or row is
-- touched: form checks created or changed through the commands STAY as they are (they keep being
-- applied at submission); after the rollback they can again be changed only by migration.
-- The audit records written by the commands are kept.
-- Deploy the previous frontend first, or the "Form checks" tab will show errors on Add/Edit.
begin;
drop function if exists public.returns_set_form_check_active(uuid, boolean, text);
drop function if exists public.returns_save_form_check(jsonb);
drop function if exists public.returns_form_check_field_options(uuid);
drop function if exists public.returns_config_scope_require(uuid);
drop function if exists public.returns_form_check_fields(uuid);
commit;
