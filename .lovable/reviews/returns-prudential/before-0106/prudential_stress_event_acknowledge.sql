CREATE OR REPLACE FUNCTION public.prudential_stress_event_acknowledge(_event_id uuid)
 RETURNS prudential_stress_events
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_before public.prudential_stress_events; v_after public.prudential_stress_events;
BEGIN
  SELECT * INTO v_before FROM public.prudential_stress_events WHERE id = _event_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'stress event % not found', _event_id USING ERRCODE='P0002'; END IF;
  PERFORM public.prudential_enforce('view', v_before.entity_id);
  UPDATE public.prudential_stress_events e SET notified = true WHERE e.id = _event_id RETURNING * INTO v_after;
  PERFORM public.prudential_audit_event('prudential_stress_event_acknowledged','prudential_stress_event',_event_id,
    to_jsonb(v_before), to_jsonb(v_after), jsonb_build_object('entity_id',v_before.entity_id), NULL, 'UPDATE');
  RETURN v_after;
END; $function$

