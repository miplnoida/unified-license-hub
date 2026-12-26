-- A return is given only to somebody who can act on it: the same test the review, correction and approval commands use.
CREATE OR REPLACE FUNCTION public.returns_officer_eligible(_user uuid, _entity uuid) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT _user IS NOT NULL AND _entity IS NOT NULL AND public.is_internal_staff(_user)
     AND EXISTS (SELECT 1 FROM public.profiles p WHERE p.id=_user AND COALESCE(p.status,'active')='active')
     AND public.module_entity_in_scope(_user,_entity,ARRAY['returns_management'])
     AND (public.regulatory_scope_allows(_user,'returns_management','review',NULL::uuid,NULL::uuid,NULL::uuid,_entity,_user)
       OR public.regulatory_scope_allows(_user,'returns_management','approve',NULL::uuid,NULL::uuid,NULL::uuid,_entity,_user)) $$;
REVOKE ALL ON FUNCTION public.returns_officer_eligible(uuid,uuid) FROM PUBLIC, anon, authenticated;

-- The people a caller may give this return to.
CREATE OR REPLACE FUNCTION public.returns_assignable_officers(_filing_id uuid) RETURNS TABLE(id uuid, full_name text)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE v_entity uuid;
BEGIN
  SELECT f.entity_id INTO v_entity FROM public.return_filings f WHERE f.id=_filing_id;
  IF v_entity IS NULL OR NOT (public.is_super_admin(auth.uid()) OR (public.has_permission(auth.uid(),'returns_management','review')
       AND public.module_right_covers(auth.uid(),v_entity,ARRAY['returns_management']))) THEN RETURN; END IF;
  RETURN QUERY SELECT p.id, COALESCE(NULLIF(btrim(p.full_name),''),'Staff member') FROM public.profiles p
    WHERE COALESCE(p.status,'active')='active' AND public.is_internal_staff(p.id)
      AND public.has_permission(p.id,'returns_management','view') AND public.returns_officer_eligible(p.id,v_entity) ORDER BY 2,1;
END $$;
REVOKE ALL ON FUNCTION public.returns_assignable_officers(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.returns_assignable_officers(uuid) TO authenticated;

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
  IF _owner_user_id IS NOT NULL AND NOT public.returns_officer_eligible(_owner_user_id, (SELECT f.entity_id FROM public.return_filings f WHERE f.id = _filing_id)) THEN
    RAISE EXCEPTION 'The chosen officer cannot review returns of this institution. Assign the institution to them first, or choose another officer.' USING ERRCODE='42501';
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
END $function$;
