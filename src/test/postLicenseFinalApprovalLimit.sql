-- Rule (owner, 21 and 24 Dec 2026): only the QA-B1 test services may receive final
-- approval of a post-licence request. Always rolls back: it ends by raising its result.
DO $t$
DECLARE
  a public.applications; v_inst uuid; v_last uuid; r jsonb; ok text; blocked text; trig text; rej text; pre text;
  v_actor uuid := (SELECT id FROM public.profiles WHERE email='super_admin@mishainfotech.com');
  v_real uuid := (SELECT id FROM public.services WHERE name='Property Developer Licence Renewal');
BEGIN
  PERFORM set_config('request.jwt.claims','{"role":"service_role"}',true);
  PERFORM set_config('request.jwt.claim.role','service_role',true);
  PERFORM set_config('app.workflow_mutation_context','trusted',true);
  SELECT * INTO a FROM public.applications WHERE application_number='APP-2026-002072';
  SELECT i.id INTO v_inst FROM public.workflow_instances i WHERE i.entity_id=a.id AND i.status='active';
  SELECT s.id INTO v_last FROM public.approval_steps s JOIN public.workflow_instances i ON i.workflow_id=s.workflow_id
   WHERE i.id=v_inst ORDER BY s.step_order DESC LIMIT 1;
  UPDATE public.workflow_instances SET current_step_id=v_last WHERE id=v_inst;

  -- 1. the same request pointed at a service outside QA-B1 is refused by the approval command
  BEGIN
    UPDATE public.services SET sector_id=(SELECT sector_id FROM public.services WHERE id=v_real) WHERE id=(a.data->>'service_id')::uuid;
    r := public.perform_final_workflow_approval(a.id, v_inst, v_last, 'Checked', v_actor);
    blocked := COALESCE(r->>'code','no code')||'/'||(SELECT status FROM public.applications WHERE id=a.id);
    -- 2. and by a direct status change
    BEGIN
      UPDATE public.applications SET status='approved' WHERE id=a.id; trig := 'NOT REFUSED';
    EXCEPTION WHEN OTHERS THEN trig := SQLERRM; END;
    -- 3. rejecting it still works
    BEGIN
      UPDATE public.applications SET status='rejected' WHERE id=a.id; rej := 'allowed';
    EXCEPTION WHEN OTHERS THEN rej := SQLERRM; END;
    RAISE EXCEPTION 'undo';
  EXCEPTION WHEN OTHERS THEN IF SQLERRM <> 'undo' THEN blocked := 'ERR '||SQLERRM; END IF; END;

  -- 4. the QA-B1 service is still approved
  BEGIN
    r := public.perform_final_workflow_approval(a.id, v_inst, v_last, 'Checked', v_actor);
    ok := COALESCE(r->>'success','')||'/'||COALESCE(r->>'code',r->>'error','-')||'/'||(SELECT status FROM public.applications WHERE id=a.id);
  EXCEPTION WHEN OTHERS THEN ok := 'ERR '||SQLERRM; END;

  -- 5. new licence applications are not affected
  pre := public.post_license_final_approval_limited('INITIAL','{"type":"pre_license"}')::text;
  RAISE EXCEPTION 'RESULT outside: % | direct: % | reject: % | qa-b1: % | new licence limited: % | new renewal limited: %',
    blocked, trig, rej, ok, pre, public.post_license_final_approval_limited('POST_LICENSE', jsonb_build_object('service_id',v_real));
END $t$;
