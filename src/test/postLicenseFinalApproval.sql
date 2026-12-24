-- Rule (owner, 24 Dec 2026): final approval of post-licence requests is on by default for
-- every service and form; the change is recorded on the same licence and no second licence
-- appears. A service named after a register or ending a licence, without its own set-up, is
-- refused (EFFECT_MAPPING_MISSING). Always rolls back: it ends by raising its result.
DO $t$
DECLARE
  a public.applications; v_inst uuid; v_last uuid; r jsonb; v_before int; v_out text := ''; v_num text; v_lic uuid; v_until timestamptz;
  v_sup uuid := (SELECT id FROM public.profiles WHERE email='licensing_supervisor@mishainfotech.com');
  v_off uuid := (SELECT id FROM public.profiles WHERE email='licensing_officer@mishainfotech.com');
BEGIN
  FOREACH v_num IN ARRAY ARRAY['APP-2026-002074','APP-2026-002073'] LOOP   -- variation, renewal
    BEGIN
      SELECT * INTO a FROM public.applications WHERE application_number=v_num;
      v_lic := (a.data->>'license_id')::uuid;
      SELECT count(*) INTO v_before FROM public.licenses;
      SELECT valid_until INTO v_until FROM public.licenses WHERE id=v_lic;
      IF a.submitted_at IS NULL THEN
        PERFORM set_config('request.jwt.claims', jsonb_build_object('role','authenticated','sub',a.applicant_id)::text, true);
        PERFORM set_config('request.jwt.claim.sub', a.applicant_id::text, true);
        PERFORM set_config('request.jwt.claim.role','authenticated',true);
        r := public.submit_application(a.id, 'I confirm the information is true and complete.');
        v_out := v_out || ' | submit ' || left(r::text,300);
      END IF;
      PERFORM set_config('request.jwt.claims','{"role":"service_role"}',true);
      PERFORM set_config('request.jwt.claim.sub','',true);
      PERFORM set_config('request.jwt.claim.role','service_role',true);
      PERFORM set_config('app.workflow_mutation_context','trusted',true);
      SELECT id INTO v_inst FROM public.workflow_instances WHERE entity_id=a.id AND status='active' ORDER BY created_at DESC LIMIT 1;
      SELECT s.id INTO v_last FROM public.approval_steps s JOIN public.workflow_instances i ON i.workflow_id=s.workflow_id
       WHERE i.id=v_inst ORDER BY s.step_order DESC LIMIT 1;
      -- not before the last level
      r := public.perform_final_workflow_approval(a.id, v_inst, NULL, 'Too early', v_off);
      v_out := v_out || format(' || %s early: %s', v_num, COALESCE(r->>'code','NOT REFUSED'));
      UPDATE public.workflow_instances SET current_step_id=v_last WHERE id=v_inst;
      -- wrong approver, then the supervisor
      r := public.perform_final_workflow_approval(a.id, v_inst, v_last, 'Not mine', v_off);
      v_out := v_out || format(', officer at last level: %s', COALESCE(r->>'code','NOT REFUSED'));
      r := public.perform_final_workflow_approval(a.id, v_inst, v_last, 'Checked and approved', v_sup);
      v_out := v_out || format(', supervisor: %s %s, status %s, licences added %s, expiry %s -> %s',
        r->>'success', left(COALESCE(r->>'code',r->>'error','')||COALESCE((r->'readiness'->'gates')::text,''),1500),
        (SELECT status FROM public.applications WHERE id=a.id), (SELECT count(*) FROM public.licenses)-v_before,
        v_until::date, (SELECT valid_until::date FROM public.licenses WHERE id=v_lic))
        || COALESCE((SELECT ', variation '||v.variation_reference||' '||v.status||' "'||v.variation_type||'" "'||v.rationale||'" '||
             (SELECT jsonb_agg(jsonb_build_array(i.label,i.current_value,i.approved_value))::text FROM public.license_variation_items i WHERE i.variation_id=v.id)
             FROM public.license_variations v WHERE v.application_id=a.id),'');
      RAISE EXCEPTION 'undo';
    EXCEPTION WHEN OTHERS THEN IF SQLERRM <> 'undo' THEN v_out := v_out || ' ERR ' || v_num || ' ' || SQLERRM; END IF; END;
  END LOOP;
  BEGIN
    SELECT * INTO a FROM public.applications WHERE application_number='APP-2026-002074';
    DELETE FROM public.post_license_effect_service_bindings WHERE service_id=(a.data->>'service_id')::uuid;
    FOREACH v_num IN ARRAY ARRAY['Extra trading hours request','Change of Directors','Licence Termination'] LOOP
      UPDATE public.services SET name=v_num WHERE id=(a.data->>'service_id')::uuid;
      v_out := v_out || format(' || %s: %s', v_num, public.post_license_effect_plan(a.id)->>'effect_kind');
    END LOOP;
    RAISE EXCEPTION 'undo';
  EXCEPTION WHEN OTHERS THEN IF SQLERRM <> 'undo' THEN v_out := v_out || ' ERR ' || SQLERRM; END IF; END;
  RAISE EXCEPTION 'RESULT %', v_out;
END $t$;
