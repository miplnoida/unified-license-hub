CREATE OR REPLACE FUNCTION public.prudential_threshold_delete(_threshold_id uuid, _reason text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_before public.prudential_thresholds;
BEGIN
  PERFORM public.enforce_permission('prudential_supervision','manage_config');
  PERFORM public.prudential_require_rationale(_reason, 5, 'reason');
  SELECT * INTO v_before FROM public.prudential_thresholds WHERE id = _threshold_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'threshold % not found', _threshold_id USING ERRCODE='P0002'; END IF;
  DELETE FROM public.prudential_thresholds WHERE id = _threshold_id;
  PERFORM public.prudential_audit_event('prudential_threshold_deleted','prudential_threshold',_threshold_id,
    to_jsonb(v_before), NULL, '{}'::jsonb, _reason, 'DELETE');
END; $function$

