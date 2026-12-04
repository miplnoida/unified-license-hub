-- PREPARED, NOT APPLIED. Package v13, item P01. Apply only after the owner's approval.
-- Viewing complaints no longer lets a person force an escalation; triage or escalate permission is required.
-- Rollback: do not restore the view-only path; give the affected person the escalate permission instead.

CREATE OR REPLACE FUNCTION public.manual_escalate_complaint(_complaint_id uuid, _rule_key text, _target_tier text DEFAULT 'supervisor'::text, _severity text DEFAULT 'medium'::text, _notes text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_case_id uuid;
BEGIN
  IF NOT public.has_complaint_perm(auth.uid(), 'triage')
     AND NOT public.has_complaint_perm(auth.uid(), 'escalate') THEN
    RAISE EXCEPTION 'permission_denied' USING ERRCODE = '42501';
  END IF;

  IF NOT EXISTS (SELECT 1 FROM public.complaints WHERE id = _complaint_id) THEN
    RAISE EXCEPTION 'complaint_not_found' USING ERRCODE = 'P0002';
  END IF;

  INSERT INTO public.complaint_escalation_cases
    (complaint_id, rule_key, rule_label, target_tier, severity, trigger_reason, status)
  VALUES
    (_complaint_id, _rule_key, initcap(replace(_rule_key,'_',' ')), _target_tier, _severity,
     COALESCE(_notes, 'Manual escalation'), 'pending')
  ON CONFLICT (complaint_id, rule_key)
  WHERE status IN ('pending','acknowledged','escalated')
  DO UPDATE SET updated_at = now(), notes = COALESCE(EXCLUDED.trigger_reason, complaint_escalation_cases.notes)
  RETURNING id INTO v_case_id;

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value, metadata)
  VALUES (auth.uid(), 'manual_escalate', 'complaint_escalation_cases', v_case_id::text,
          jsonb_build_object('status', 'pending'),
          jsonb_build_object('complaint_id', _complaint_id, 'rule_key', _rule_key, 'target_tier', _target_tier));

  RETURN v_case_id;
END;
$function$;
