CREATE OR REPLACE FUNCTION public.post_license_appointment_approval_label(_requires_fp boolean, _scope_matches boolean, _is_current boolean, _outcome text, _pre_licensing_outstanding integer, _in_force boolean)
RETURNS text LANGUAGE sql IMMUTABLE SET search_path TO public AS $$
 SELECT CASE WHEN NOT COALESCE(_requires_fp,false) THEN 'NOT_REQUIRED'
 WHEN COALESCE(_scope_matches,false) AND COALESCE(_is_current,false) AND COALESCE(_in_force,false)
 AND COALESCE(_pre_licensing_outstanding,1)=0 AND lower(_outcome)=ANY(public.fp_positive_outcomes()) THEN 'APPROVED'
 ELSE 'PENDING' END
$$;
REVOKE ALL ON FUNCTION public.post_license_appointment_approval_label(boolean,boolean,boolean,text,integer,boolean) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.post_license_appointment_approval_label(boolean,boolean,boolean,text,integer,boolean) TO service_role;

CREATE OR REPLACE FUNCTION public.post_license_appointment_approval_internal(_application_id uuid,_entity_id uuid,_individual_id uuid,_requires_fp boolean)
RETURNS text LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO public AS $$
DECLARE v_det public.fp_determinations;
BEGIN
 IF NOT COALESCE(_requires_fp,false) THEN RETURN 'NOT_REQUIRED'; END IF;
 SELECT d.* INTO v_det
 FROM public.applications a
 JOIN public.application_fp_links l ON l.application_id=a.id AND COALESCE(l.is_required,true)
 JOIN public.fp_assessments fa ON fa.id=l.assessment_id AND fa.individual_id=_individual_id AND fa.licensee_id=_entity_id AND fa.status='determined'
 JOIN public.fp_determinations d ON d.assessment_id=fa.id AND d.individual_id=_individual_id AND d.is_current
 WHERE a.id=_application_id AND a.entity_id=_entity_id
 AND fa.regulator_id IS NOT DISTINCT FROM a.regulator_id AND d.regulator_id IS NOT DISTINCT FROM a.regulator_id
 ORDER BY d.determined_at DESC NULLS LAST,d.id DESC LIMIT 1;
 RETURN public.post_license_appointment_approval_label(true,v_det.id IS NOT NULL,v_det.is_current,
 public.fp_licensing_outcome(v_det.outcome,v_det.id),public.fp_pre_licensing_outstanding(v_det.id),
 (v_det.effective_from IS NULL OR v_det.effective_from<=CURRENT_DATE) AND (v_det.effective_to IS NULL OR v_det.effective_to>=CURRENT_DATE));
END $$;
REVOKE ALL ON FUNCTION public.post_license_appointment_approval_internal(uuid,uuid,uuid,boolean) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.post_license_appointment_approval_internal(uuid,uuid,uuid,boolean) TO service_role;

DO $$ DECLARE d text; old text:=E'CASE WHEN (SELECT requires_fit_and_proper FROM public.role_types WHERE id = v_rt)\n                 THEN ''PENDING'' ELSE ''NOT_REQUIRED'' END'; BEGIN
 SELECT pg_get_functiondef('public.apply_entity_change_set(uuid)'::regprocedure) INTO d;
 IF strpos(d,old)=0 THEN RAISE EXCEPTION 'Expected appointment approval projection missing'; END IF;
 d:=replace(d,old,'public.post_license_appointment_approval_internal(v_cs.application_id,v_cs.entity_id,NULLIF(v_pv->>''fp_individual_id'','''')::uuid,(SELECT requires_fit_and_proper FROM public.role_types WHERE id=v_rt))'); EXECUTE d;
END $$;

CREATE OR REPLACE FUNCTION public.entity_appointment_recheck_application(_appointment_id uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO public AS $$
DECLARE v_a public.entity_appointments; v_cs public.entity_change_sets; v_status text; v_requires boolean;
BEGIN
 IF auth.uid() IS NULL THEN RAISE EXCEPTION 'AUTH_REQUIRED' USING ERRCODE='42501'; END IF;
 PERFORM public.wb_require('entity_structure','apply');
 SELECT * INTO v_a FROM public.entity_appointments WHERE id=_appointment_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Appointment not found' USING ERRCODE='22023'; END IF;
 PERFORM public.wb_require('entity_structure','apply',v_a.entity_id);
 IF NOT public.can_read_licensee(auth.uid(),v_a.entity_id) THEN RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE='42501'; END IF;
 SELECT * INTO v_cs FROM public.entity_change_sets WHERE id=v_a.source_change_set_id;
 IF v_cs.id IS NULL OR v_cs.status<>'APPLIED' OR v_cs.application_id IS NULL OR v_cs.entity_id IS DISTINCT FROM v_a.entity_id
 OR NOT EXISTS(SELECT 1 FROM public.applications a WHERE a.id=v_cs.application_id AND a.entity_id=v_a.entity_id AND a.status='approved') THEN
 RAISE EXCEPTION 'A completed, approved post-licence application is required' USING ERRCODE='22023'; END IF;
 IF v_a.regulatory_approval_status IS DISTINCT FROM 'PENDING' THEN
 RETURN jsonb_build_object('id',v_a.id,'status',v_a.regulatory_approval_status,'changed',false); END IF;
 SELECT requires_fit_and_proper INTO v_requires FROM public.role_types WHERE id=v_a.role_type_id;
 v_status:=public.post_license_appointment_approval_internal(v_cs.application_id,v_a.entity_id,v_a.fp_individual_id,v_requires);
 IF v_status='APPROVED' THEN
 UPDATE public.entity_appointments SET regulatory_approval_status=v_status,updated_at=now() WHERE id=v_a.id;
 PERFORM public.create_audit_log(auth.uid(),'entity.appointment.approval_rechecked','entity_appointment',v_a.id::text,
 jsonb_build_object('regulatory_approval_status',v_a.regulatory_approval_status),jsonb_build_object('regulatory_approval_status',v_status),jsonb_build_object('application_id',v_cs.application_id)); END IF;
 RETURN jsonb_build_object('id',v_a.id,'status',v_status,'changed',v_status='APPROVED');
END $$;
REVOKE ALL ON FUNCTION public.entity_appointment_recheck_application(uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.entity_appointment_recheck_application(uuid) TO authenticated,service_role;

DO $$ DECLARE r record; BEGIN
 FOR r IN SELECT * FROM (VALUES
 (false,false,false,NULL::text,NULL::integer,false,'NOT_REQUIRED'),
 (true,true,true,'fit',0,true,'APPROVED'),
 (true,true,true,'conditional_cleared',0,true,'APPROVED'),
 (true,false,true,'fit',0,true,'PENDING'),
 (true,true,false,'fit',0,true,'PENDING'),
 (true,true,true,'rejected',0,true,'PENDING'),
 (true,true,true,'fit',1,true,'PENDING'),
 (true,true,true,'fit',0,false,'PENDING'),
 (true,true,true,NULL::text,0,true,'PENDING'),
 (true,true,true,'fit',NULL::integer,true,'PENDING')) AS t(requires_fp,scope_matches,is_current,outcome,outstanding,in_force,expected)
 LOOP IF public.post_license_appointment_approval_label(r.requires_fp,r.scope_matches,r.is_current,r.outcome,r.outstanding,r.in_force) IS DISTINCT FROM r.expected THEN RAISE EXCEPTION 'Appointment approval regression failed: %',row_to_json(r); END IF; END LOOP;
END $$;