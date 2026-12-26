CREATE OR REPLACE FUNCTION public.returns_assign_filing(_filing_id uuid, _owner_user_id uuid, _team text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_before jsonb; v_after jsonb;
BEGIN
  IF NOT (public.is_super_admin(auth.uid())
          OR public.has_permission(auth.uid(),'returns_management','review')) THEN
    RAISE EXCEPTION 'Not authorised to assign return filings' USING ERRCODE = '42501';
  END IF;
  SELECT jsonb_build_object('assigned_reviewer_id', assigned_reviewer_id, 'assigned_team', assigned_team)
    INTO v_before FROM public.return_filings WHERE id = _filing_id;
  IF v_before IS NULL THEN RAISE EXCEPTION 'Filing not found'; END IF;
  IF NOT public.module_right_covers(auth.uid(), (SELECT f.entity_id FROM public.return_filings f WHERE f.id = _filing_id), ARRAY['returns_management']) THEN
    RAISE EXCEPTION 'This return is outside your regulatory scope' USING ERRCODE='42501';
  END IF;
  IF _owner_user_id IS NOT NULL AND NOT (public.is_internal_staff(_owner_user_id)
       AND public.module_entity_in_scope(_owner_user_id, (SELECT f.entity_id FROM public.return_filings f WHERE f.id = _filing_id), ARRAY['returns_management'])) THEN
    RAISE EXCEPTION 'The chosen officer is not responsible for this institution' USING ERRCODE='42501';
  END IF;

  UPDATE public.return_filings
     SET assigned_reviewer_id = _owner_user_id,
         assigned_team = _team,
         assigned_at = now(),
         assigned_by = auth.uid(),
         updated_at = now()
   WHERE id = _filing_id;

  v_after := jsonb_build_object('assigned_reviewer_id', _owner_user_id, 'assigned_team', _team);
  PERFORM public.log_compliance_audit('UPDATE'::compliance_audit_action, 'return_filing',
    _filing_id::text, v_before, v_after, 'Return filing ownership assignment');
  RETURN v_after;
END $function$

