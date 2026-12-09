-- Rollback for drizzle migration 0094_returns_form_checks_governed.
-- Removes the two form-check commands. Checks already saved stay in return_form_validation_rules and keep
-- being enforced by returns_validate_filing.
DROP FUNCTION IF EXISTS public.returns_save_form_check(uuid, uuid, text, text, text, text, text[], numeric, text, boolean, boolean);
DROP FUNCTION IF EXISTS public.returns_set_form_check_active(uuid, boolean, text);
