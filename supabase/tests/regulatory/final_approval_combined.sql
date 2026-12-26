-- Rollback-only: final approval of a post-licence request, combined with the regulator and sector rules.
-- A renewal request may complete its renewal inside its own final approval; nobody can use that path to approve their own renewal.
BEGIN;
SELECT set_config('app.workflow_mutation_context','trusted',true);
CREATE FUNCTION pg_temp.as_server() RETURNS void LANGUAGE sql AS $$ SELECT set_config('request.jwt.claim.sub','',true),set_config('request.jwt.claim.role','service_role',true),set_config('request.jwt.claims','{"role":"service_role"}',true) $$;
CREATE FUNCTION pg_temp.as_user(u uuid) RETURNS void LANGUAGE sql AS $$ SELECT set_config('request.jwt.claim.sub',u::text,true),set_config('request.jwt.claim.role','authenticated',true),set_config('request.jwt.claims',jsonb_build_object('sub',u,'role','authenticated')::text,true) $$;
CREATE FUNCTION pg_temp.make(l public.licenses,svc uuid,who uuid,filer uuid,wf uuid) RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE a uuid:=gen_random_uuid(); st uuid; BEGIN
 SELECT id INTO st FROM public.approval_steps WHERE workflow_id=wf ORDER BY step_order DESC LIMIT 1;
 INSERT INTO public.applications(id,applicant_id,license_type,status,regulator_id,entity_id,request_kind,filed_by,workflow_id,current_step_id,submitted_at,data)
  VALUES(a,who,'Post-licence','in_progress',l.regulator_id,public.entity_for_license(l.id),'POST_LICENSE',filer,wf,st,now(),
   jsonb_build_object('license_id',l.id,'service_id',svc,'sector_id',l.sector_id,'sub_sector_id',l.sub_sector_id,'category_id',l.category_id));
 INSERT INTO public.workflow_instances(workflow_id,entity_type,entity_id,current_step_id,status,started_at) VALUES(wf,'application',a,st,'active',now());
 RETURN a; END $$;
DO $t$
DECLARE l public.licenses; app uuid; app2 uuid; svc uuid; svc2 uuid; j jsonb; before timestamptz; ok_u uuid; other uuid; ro uuid; who uuid; wf uuid; n int; r record;
BEGIN
 SELECT * INTO l FROM public.licenses WHERE license_number='LIC-2026-000001';
 IF l.id IS NULL THEN RAISE EXCEPTION 'example licences are not loaded'; END IF;
 SELECT id INTO ok_u FROM public.profiles WHERE email='approver-105@qa.olras.invalid';
 SELECT id INTO other FROM public.profiles WHERE email='officer-107@qa.olras.invalid';
 SELECT id INTO ro FROM public.profiles WHERE email='readonly-106@qa.olras.invalid';
 -- a real final approver of licence requests also holds the licence rights the change needs
 INSERT INTO public.sec_user_roles(user_id,role_id) SELECT ok_u,u.role_id FROM public.sec_user_roles u JOIN public.profiles p ON p.id=u.user_id WHERE p.email='supervisor-104@qa.olras.invalid' ON CONFLICT DO NOTHING;
 SELECT a.applicant_id,a.workflow_id INTO who,wf FROM public.applications a WHERE a.id=l.application_id;
 INSERT INTO public.services(sector_id,sub_sector_id,regulator_id,name,lifecycle_stage) VALUES(l.sector_id,l.sub_sector_id,l.regulator_id,'Combined check renewal','renewal') RETURNING id INTO svc;
 INSERT INTO public.services(sector_id,sub_sector_id,regulator_id,name,lifecycle_stage,code) VALUES(l.sector_id,l.sub_sector_id,l.regulator_id,'Combined check permission change','post_license','PLS_LICENCE_VARIATION') RETURNING id INTO svc2;
 IF public.post_license_service_applicability(svc,l.id)<>'OK' THEN RAISE EXCEPTION 'service not applicable'; END IF;
 -- what this kind of request must have ready is not under test here
 INSERT INTO public.licensing_gate_configs(gate_key,applicability,is_active,service_id,regulator_id) SELECT g,'NOT_APPLICABLE',true,x::text,l.regulator_id FROM unnest(ARRAY['forms_documents','fees','fit_and_proper']) g,unnest(ARRAY[svc,svc2]) x;
 app:=pg_temp.make(l,svc,who,NULL,wf);
 PERFORM pg_temp.as_server();
 SELECT valid_until INTO before FROM public.licenses WHERE id=l.id;
 FOR r IN SELECT * FROM (VALUES('another regulator',other),('read-only',ro),('the applicant',who)) v(lab,u) LOOP
  j:=public.perform_final_workflow_approval(app,NULL,NULL,'Combined check',r.u);
  IF COALESCE((j->>'success')::boolean,false) THEN RAISE EXCEPTION '% approved',r.lab; END IF; RAISE NOTICE 'PASS % refused: %',r.lab,j->>'code'; END LOOP;
 -- the approver who filed the request may not decide it
 PERFORM set_config('app.workflow_mutation_context','trusted',true); app2:=pg_temp.make(l,svc2,who,ok_u,wf);
 BEGIN j:=public.perform_final_workflow_approval(app2,NULL,NULL,'Combined check',ok_u);
  IF COALESCE((j->>'success')::boolean,false) THEN RAISE EXCEPTION 'filer approved own filing' USING ERRCODE='XX000'; END IF; IF j->>'code' LIKE '%READINESS%' THEN RAISE EXCEPTION 'filer check never reached: %',j->>'code' USING ERRCODE='XX000'; END IF; RAISE NOTICE 'PASS filer refused: %',j->>'code';
 EXCEPTION WHEN insufficient_privilege OR check_violation OR raise_exception THEN RAISE NOTICE 'PASS filer refused: %',SQLERRM; END;
 -- a signed-in person cannot call it at all for the approver
 PERFORM pg_temp.as_user(ro); j:=public.perform_final_workflow_approval(app,NULL,NULL,'Combined check',ok_u);
 IF COALESCE((j->>'success')::boolean,false) THEN RAISE EXCEPTION 'approval by borrowed identity'; END IF; RAISE NOTICE 'PASS borrowed identity refused: %',j->>'code';
 PERFORM pg_temp.as_server();
 j:=public.perform_final_workflow_approval(app,NULL,NULL,'Combined check',ok_u);
 IF NOT COALESCE((j->>'success')::boolean,false) THEN RAISE EXCEPTION 'legitimate approval refused: % %',j->>'code',COALESCE((SELECT string_agg(g::text,' ') FROM jsonb_array_elements(j->'readiness'->'gates') g WHERE g->>'state' NOT IN ('PASS','NOT_APPLICABLE')),j->>'blockers'); END IF;
 SELECT count(*) INTO n FROM public.license_renewals WHERE license_id=l.id AND status='approved' AND reviewed_by=ok_u AND created_at=now();
 IF n<>1 OR (SELECT valid_until FROM public.licenses WHERE id=l.id)<=before THEN RAISE EXCEPTION 'renewal not completed once: %',n; END IF;
 RAISE NOTICE 'PASS renewal completed once inside its own final approval';
 -- replay changes nothing
 j:=public.perform_final_workflow_approval(app,NULL,NULL,'Combined check',ok_u);
 IF (SELECT count(*) FROM public.license_renewals WHERE license_id=l.id AND created_at=now())<>1 THEN RAISE EXCEPTION 'replay renewed again'; END IF; RAISE NOTICE 'PASS replay adds nothing';
 -- after the request is used, neither the context nor a new renewal lets the same officer approve alone
 BEGIN INSERT INTO public.license_renewals(license_id,initiated_by,status,reviewed_by,reviewed_at) VALUES(l.id,ok_u,'approved',ok_u,now()); RAISE EXCEPTION 'used request reused' USING ERRCODE='XX000';
 EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'PASS used request cannot be reused: %',SQLERRM; END;
 -- a licence variation request goes through the same final approval
 SELECT * INTO l FROM public.licenses WHERE license_number='LIC-2026-000002';
 app:=pg_temp.make(l,svc2,who,NULL,wf);
 j:=public.perform_final_workflow_approval(app,NULL,NULL,'Combined check',other); IF COALESCE((j->>'success')::boolean,false) THEN RAISE EXCEPTION 'variation approved by another regulator'; END IF; RAISE NOTICE 'PASS variation, another regulator refused: %',j->>'code';
 j:=public.perform_final_workflow_approval(app,NULL,NULL,'Combined check',ok_u);
 IF NOT COALESCE((j->>'success')::boolean,false) THEN RAISE EXCEPTION 'variation refused: % %',j->>'code',COALESCE(j->>'blockers',j->>'error'); END IF; RAISE NOTICE 'PASS variation approved once: % record(s)',(SELECT count(*) FROM public.license_variations WHERE application_id=app);
END $t$;
ROLLBACK;
