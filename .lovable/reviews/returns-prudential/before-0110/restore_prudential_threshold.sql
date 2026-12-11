CREATE OR REPLACE FUNCTION public.restore_prudential_threshold(_threshold_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _row public.prudential_thresholds;
BEGIN
  IF NOT public.can_manage_prudential_config(auth.uid()) THEN RAISE EXCEPTION 'Not authorised to manage prudential configuration'; END IF;
  SELECT * INTO _row FROM public.prudential_thresholds WHERE id=_threshold_id;
  IF _row.id IS NULL THEN RAISE EXCEPTION 'Threshold not found'; END IF;
  PERFORM set_config('app.version_maintenance','on',true);
  UPDATE public.prudential_thresholds SET is_active=true, effective_to=NULL, updated_at=now() WHERE id=_threshold_id;
  UPDATE public.prudential_threshold_versions SET effective_to=NULL
    WHERE threshold_id=_threshold_id
      AND version = (SELECT MAX(version) FROM public.prudential_threshold_versions WHERE threshold_id=_threshold_id);
  PERFORM set_config('app.version_maintenance','off',true);
  PERFORM public.prudential_audit_event('THRESHOLD_RESTORED','prudential_thresholds',_threshold_id,
    to_jsonb(_row), NULL, jsonb_build_object('event','THRESHOLD_RESTORED'), 'Threshold restored',
    'UPDATE'::public.compliance_audit_action);
END $function$

