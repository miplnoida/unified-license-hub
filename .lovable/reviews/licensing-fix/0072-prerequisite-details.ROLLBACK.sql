-- Rollback for 0072 (prerequisite details). Restores the staff view exactly as it was
-- and removes the new read-only routines. No data to revert; no permission is widened.
CREATE OR REPLACE FUNCTION public.application_licensing_readiness_view(_application_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_uid uuid := auth.uid();
BEGIN
  IF v_uid IS NULL OR NOT (
       public.is_super_admin(v_uid)
       OR (public.has_permission(v_uid, 'application_management', 'view')
           AND NOT public.has_external_role(v_uid)
           AND public.can_read_application(v_uid, _application_id))) THEN
    RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = '42501';
  END IF;
  RETURN public.application_licensing_readiness(_application_id);
END $function$;

DROP FUNCTION IF EXISTS public.application_requirements_status_view(uuid);
DROP FUNCTION IF EXISTS public.application_form_requirement_details(uuid);
DROP FUNCTION IF EXISTS public.form_requirement_diagnosis(boolean, text, boolean, boolean, boolean, boolean, boolean, boolean, boolean, integer);
DROP FUNCTION IF EXISTS public.form_version_sections(uuid);
DROP FUNCTION IF EXISTS public.form_missing_required_items(jsonb, jsonb);
DROP FUNCTION IF EXISTS public.form_rule_matches(jsonb, jsonb, jsonb);
DROP FUNCTION IF EXISTS public.form_rule_number(text);
DROP FUNCTION IF EXISTS public.form_rule_value_text(jsonb);
