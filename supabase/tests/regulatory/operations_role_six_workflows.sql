-- Rollback-only: the licensing-operations role acts at the officer stage of the two Apex and four Saint Lucia workflows only.
-- Each workflow is walked stage by stage with invented staff; needs db/snapshots/15-restricted-licensing-roles.sql in a new draft.
BEGIN;
\ir _own_people.sql
SELECT set_config('app.workflow_mutation_context','trusted',true);
CREATE FUNCTION pg_temp.as_server() RETURNS void LANGUAGE sql AS $$ SELECT set_config('request.jwt.claim.sub','',true),set_config('request.jwt.claim.role','service_role',true),set_config('request.jwt.claims','{"role":"service_role"}',true) $$;
CREATE FUNCTION pg_temp.as_admin() RETURNS void LANGUAGE sql AS $$ SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',true),set_config('request.jwt.claim.role','authenticated',true),set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000001","role":"authenticated"}',true) $$;
CREATE FUNCTION pg_temp.eq(label text,got text,want text) RETURNS void LANGUAGE plpgsql AS $$ BEGIN IF got IS DISTINCT FROM want THEN RAISE EXCEPTION '%: got %, expected %',label,got,want; END IF; RAISE NOTICE 'PASS %',label; END $$;
CREATE FUNCTION pg_temp.staff(label text,home uuid,VARIADIC roles uuid[]) RETURNS uuid LANGUAGE plpgsql AS $$ DECLARE u uuid; BEGIN
 u:=pg_temp.clone_person((SELECT id FROM public.profiles WHERE email='officer-101@qa.olras.invalid'),home,label); PERFORM public.sec_assign_user_roles(u,roles); RETURN u; END $$;
CREATE FUNCTION pg_temp.cover(u uuid,reg uuid,VARIADIC secs uuid[] DEFAULT '{}') RETURNS void LANGUAGE plpgsql AS $$ DECLARE p uuid; BEGIN
 INSERT INTO public.staff_portfolios(user_id,regulator_id,regulatory_function_id,status,effective_from,coverage_mode) VALUES(u,reg,(SELECT id FROM public.regulatory_functions WHERE key='licensing'),'active',now()-interval '1 day',CASE WHEN secs='{}' THEN 'all' ELSE 'listed' END) RETURNING id INTO p;
 INSERT INTO public.staff_portfolio_scopes(portfolio_id,scope_kind,sector_id) SELECT p,'sector',x FROM unnest(secs) x; END $$;
CREATE FUNCTION pg_temp.move(a uuid,act text,u uuid) RETURNS text LANGUAGE sql AS $$ SELECT CASE WHEN r->>'success'='true' THEN CASE WHEN r->>'remark_only'='true' THEN 'REMARK' ELSE 'MOVED' END WHEN r->>'final_approval'='true' THEN 'FINAL' ELSE r->>'code' END FROM (SELECT public.perform_workflow_transition(a,NULL,NULL,act,'Stage check',u) r) x $$;
CREATE FUNCTION pg_temp.fin(a uuid,u uuid) RETURNS text LANGUAGE plpgsql AS $$ DECLARE r jsonb; BEGIN r:=public.perform_final_workflow_approval(a,NULL,NULL,'Stage check',u);
 RETURN CASE WHEN r->>'success'='true' THEN 'APPROVED' ELSE r->>'code'||CASE WHEN r->>'code' ~ 'READINESS|EFFECT|LICENCE' THEN ' '||COALESCE(r->>'blockers',(SELECT string_agg(g::text,' ') FROM jsonb_array_elements(r->'readiness'->'gates') g WHERE g->>'state' NOT IN('PASS','NOT_APPLICABLE')),'') ELSE '' END END;
 EXCEPTION WHEN insufficient_privilege THEN RETURN split_part(SQLERRM,':',1); END $$;
CREATE FUNCTION pg_temp.at(a uuid) RETURNS int LANGUAGE sql AS $$ SELECT s.step_order FROM public.workflow_instances i JOIN public.approval_steps s ON s.id=i.current_step_id WHERE i.entity_id=a $$;
-- An application waiting at the first stage; a licence request is about a licence of the same regulator and sector.
CREATE FUNCTION pg_temp.app(w public.approval_workflows,sec uuid,svc uuid,filer uuid) RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE a uuid:=gen_random_uuid(); u uuid; s uuid; r uuid:=gen_random_uuid(); src public.licenses; e uuid; l uuid; sub uuid:=COALESCE(w.sub_sector_id,(SELECT sub_sector_id FROM public.services WHERE id=svc)); cat uuid:=w.category_id; BEGIN
 u:=pg_temp.clone_person((SELECT id FROM public.profiles WHERE email='officer-101@qa.olras.invalid'),NULL,'applicant');
 SELECT id INTO s FROM public.approval_steps WHERE workflow_id=w.id AND step_order=1;
 IF svc IS NOT NULL THEN
  SELECT * INTO src FROM public.licenses WHERE license_number='LIC-2026-000001';
  SELECT holder_id INTO e FROM public.licenses WHERE id=src.id;
  INSERT INTO public.licenses(license_number,license_type,status,holder_id,sector_id,sub_sector_id,category_id,regulator_id,valid_from,valid_until,issued_at)
   VALUES('T-'||left(a::text,8),'general','active',e,sec,sub,cat,w.regulator_id,now()-interval '11 months',now()+interval '1 month',now()-interval '11 months') RETURNING id INTO l;
 END IF;
 INSERT INTO public.applications(id,applicant_id,license_type,status,regulator_id,entity_id,request_kind,filed_by,workflow_id,current_step_id,submitted_at,data)
  VALUES(a,u,'Test','in_progress',w.regulator_id,CASE WHEN l IS NOT NULL THEN public.entity_for_license(l) END,CASE WHEN l IS NULL THEN 'LICENCE_APPLICATION' ELSE 'POST_LICENSE' END,filer,w.id,s,now(),
   jsonb_strip_nulls(jsonb_build_object('sector_id',sec,'sub_sector_id',sub,'category_id',cat,'license_id',l,'service_id',svc,'entity_name','Test '||a)));
 INSERT INTO public.workflow_instances(workflow_id,entity_type,entity_id,current_step_id,status,started_at) VALUES(w.id,'application',a,s,'active',now());
 IF l IS NULL THEN
  INSERT INTO public.registrations(id,user_id,sector_id,sub_sector_id,category_id,applicant_name,first_name,last_name,telephone,email,status) VALUES(r,u,sec,(SELECT id FROM public.sub_sectors ORDER BY id LIMIT 1),(SELECT id FROM public.categories ORDER BY id LIMIT 1),'Test','A','B','7584520000',left(a::text,8)||'@qa.olras.invalid','approved');
  INSERT INTO public.registration_licensing_handoffs(registration_id,application_id) VALUES(r,a);
 END IF;
 RETURN a; END $$;
DO $t$
DECLARE o constant uuid:=public.licensing_restricted_officer_role(); d constant uuid:=public.licensing_restricted_approver_role();
 lo constant uuid:='745d7e65-6d87-4014-9b7f-0cc9d07d0054'; ls constant uuid:='324cd2a4-97f9-414f-8e13-afa890e48d87'; an constant uuid:='53d2b0ac-d874-4a71-90a3-833b40c3e7f0'; ap constant uuid:='b5c0d563-3923-4164-88d3-4b93bdb45509';
 lg constant uuid:='ebbd4d90-0110-422e-abc7-fe3403c0f35d'; fp constant uuid:='7a75da5e-9c5c-4b86-96e0-e6f78b14ffd4'; sa constant uuid:='00000000-0000-4000-8000-000000000001';
 apex constant uuid:='074dbd46-12dd-43da-9076-8a335d88b9cf'; sl constant uuid:='8dd8ac87-4e11-4a6b-8991-bf88cb03d7c3'; ibr constant uuid:='00c4544b-1f9b-4495-b752-5d516623457f'; re constant uuid:='7cdfbbba-ee15-4da1-a88a-41845255dcc2';
 ops uuid; opsls uuid; apexonly uuid; slother uuid; ibronly uuid; othersec uuid; apexother uuid; std_o uuid; std_ls uuid; std_an uuid; std_lg uuid; std_fp uuid; both_r uuid; anisha uuid;
 w public.approval_workflows; q record; st record; sec uuid; svc uuid; a uuid; b uuid; c uuid; n int; last_actor uuid; who uuid; r text; k text; own_sub uuid;
BEGIN
 INSERT INTO public.licensing_gate_configs(gate_key,applicability,is_active,regulator_id) SELECT g,'NOT_APPLICABLE',true,x FROM unnest(ARRAY['forms_documents','fees','fit_and_proper']) g,unnest(ARRAY[apex,sl]) x ON CONFLICT DO NOTHING;
 othersec:=(SELECT id FROM public.sectors WHERE regulator_id=sl AND status='active' ORDER BY id LIMIT 1); apexother:=pg_temp.own_sector('Apex other',apex);
 INSERT INTO public.sub_sectors(sector_id,name,status) VALUES(othersec,'Stage check sub-sector','active') RETURNING id INTO own_sub;
 PERFORM pg_temp.as_admin();
 -- the officer as planned: analyst plus the operations role; Apex for one sector, Saint Lucia for every sector
 ops:=pg_temp.staff('operations officer',NULL,an,o); PERFORM pg_temp.cover(ops,apex,re); PERFORM pg_temp.cover(ops,sl);
 opsls:=pg_temp.staff('operations officer also supervisor',NULL,o,ls,ap); PERFORM pg_temp.cover(opsls,apex,re); PERFORM pg_temp.cover(opsls,sl);
 apexonly:=pg_temp.staff('operations, other Apex sector',NULL,o); PERFORM pg_temp.cover(apexonly,apex,apexother);
 slother:=pg_temp.staff('operations, one Saint Lucia sector',NULL,o); PERFORM pg_temp.cover(slother,sl,pg_temp.own_sector('Saint Lucia other',sl));
 ibronly:=pg_temp.staff('operations, International Bank Regulators',ibr,o);
 anisha:=pg_temp.staff('supervisor with the decisions role',ibr,ls,d); PERFORM pg_temp.cover(anisha,apex,re); PERFORM pg_temp.cover(anisha,sl);
 FOR w IN SELECT * FROM public.approval_workflows WHERE id IN ('d7ab123e-ceff-4b44-93a5-9278437b2183','01bb85a1-fbfc-49e7-8f1c-260f7e99b897','10238551-a025-41e2-9ac2-8a39199eddbc','c8980ebd-5829-4cbe-92e1-8efd8939eea8','7e9e0fc2-2961-42c2-a2fd-a0d6601707dc','24d71346-6214-49ed-8250-1cf09b9a7492') LOOP
  n:=COALESCE(n,0)+1; k:=w.name||': '; sec:=COALESCE(w.sector_id,othersec);
  PERFORM pg_temp.as_admin();
  std_o:=pg_temp.staff('standard officer',w.regulator_id,lo); std_ls:=pg_temp.staff('standard supervisor',w.regulator_id,ls); std_an:=pg_temp.staff('standard analyst',w.regulator_id,an); std_lg:=pg_temp.staff('legal reviewer',w.regulator_id,lg); std_fp:=pg_temp.staff('fit and proper assessor',w.regulator_id,fp);
  -- the operations role is listed once, at the one Licensing Officer stage, after every existing role, never at the last stage
  PERFORM pg_temp.eq(k||'listed at the officer stage only',(SELECT string_agg((s.approver_role_id=lo AND s.approver_config->'role_ids'->>0=lo::text AND s.step_order<(SELECT max(step_order) FROM public.approval_steps WHERE workflow_id=w.id))::text,',') FROM public.approval_steps s WHERE s.workflow_id=w.id AND s.approver_config->'role_ids' ? o::text),'true');
  svc:=NULL;
  IF w.entity_type='post_application' THEN INSERT INTO public.services(sector_id,sub_sector_id,regulator_id,name,lifecycle_stage) VALUES(sec,COALESCE(w.sub_sector_id,own_sub),w.regulator_id,'Stage check '||w.name,'renewal') RETURNING id INTO svc; END IF;
  PERFORM set_config('request.jwt.claims','',true),set_config('request.jwt.claim.role','',true),set_config('request.jwt.claim.sub','',true);
  a:=pg_temp.app(w,sec,svc,NULL); b:=pg_temp.app(w,sec,svc,NULL); c:=pg_temp.app(w,sec,svc,ops);
  PERFORM pg_temp.as_server();
  FOR st IN SELECT s.*,s.step_order=(SELECT max(step_order) FROM public.approval_steps WHERE workflow_id=w.id) AS is_last FROM public.approval_steps s WHERE s.workflow_id=w.id ORDER BY s.step_order LOOP
   FOR q IN SELECT * FROM (VALUES('another regulator''s officer',ibronly),(CASE WHEN w.regulator_id=apex THEN 'another sector''s officer' ELSE 'an Apex officer' END,apexonly),(CASE WHEN w.regulator_id=sl THEN 'another sector''s officer' ELSE 'a Saint Lucia officer' END,slother)) v(lab,u) LOOP
    PERFORM pg_temp.eq(k||'stage '||st.step_order||' closed to '||q.lab,pg_temp.move(a,'approve',q.u)||' '||pg_temp.move(a,'save_comment',q.u),'FORBIDDEN FORBIDDEN'); END LOOP;
   who:=CASE st.approver_role_id WHEN lo THEN ops WHEN ls THEN std_ls WHEN an THEN std_an WHEN lg THEN std_lg WHEN fp THEN std_fp ELSE CASE WHEN st.approver_config->'role_ids' ? ls::text THEN std_ls ELSE sa END END;
   IF st.is_last THEN
    PERFORM pg_temp.eq(k||'officer refused the final decision',pg_temp.move(a,'approve',ops)||' '||pg_temp.move(a,'reject',ops)||' '||pg_temp.move(a,'save_comment',ops)||pg_temp.at(a)||' '||pg_temp.fin(a,ops),'WRONG_APPROVER WRONG_APPROVER REMARK'||st.step_order||' WRONG_APPROVER');
    PERFORM pg_temp.eq(k||'officer refused even when also holding deciding roles',pg_temp.fin(a,opsls),'WRONG_APPROVER');
    r:=pg_temp.fin(a,who);
    -- the last stage still belongs to the role it always listed
    IF r LIKE 'WRONG_APPROVER%' OR r='FORBIDDEN' THEN RAISE EXCEPTION '%existing final approver refused: %',k,r; END IF;
    PERFORM pg_temp.eq(k||'existing final approver approves',r,'APPROVED');
   ELSIF st.approver_role_id=lo THEN
    PERFORM pg_temp.eq(k||'officer cannot reject here',pg_temp.move(a,'reject',ops)||pg_temp.at(a),'OFFICER_CANNOT_REJECT'||st.step_order);
    PERFORM set_config('request.jwt.claim.sub',ops::text,true),set_config('request.jwt.claims',jsonb_build_object('sub',ops,'role','authenticated')::text,true);
    PERFORM pg_temp.eq(k||'officer cannot reject by the direct route',public.reject_application_action(a,'Direct')->>'code','FORBIDDEN'); PERFORM pg_temp.as_server();
    PERFORM pg_temp.eq(k||'officer cannot skip to the decision',pg_temp.fin(a,ops),'NOT_LAST_STEP');
    PERFORM pg_temp.eq(k||'supervisor cannot take the officer stage',pg_temp.move(a,'approve',anisha),'WRONG_APPROVER');
    PERFORM pg_temp.eq(k||'officer moves it on',pg_temp.move(a,'approve',ops)||pg_temp.at(a),'MOVED'||(st.step_order+1));
    -- the standard officer keeps every action, reject included
    PERFORM pg_temp.eq(k||'standard officer still rejects',(SELECT (public.user_can_act_on_workflow_step(std_o,st.id)->>'can_reject')||(public.user_can_act_on_workflow_step(std_o,st.id)->>'can_forward')),'truetrue');
   ELSE
    -- Licensing Analyst is the officer's existing role and already takes the analyst stage; nowhere else does she act early
    IF st.approver_role_id<>an THEN PERFORM pg_temp.eq(k||'officer comment does not pass stage '||st.step_order,pg_temp.move(a,'save_comment',ops)||pg_temp.at(a),'REMARK'||st.step_order);
     PERFORM pg_temp.eq(k||'officer refused at stage '||st.step_order,pg_temp.move(a,'approve',ops),'WRONG_APPROVER'); END IF;
    PERFORM pg_temp.eq(k||'existing role still takes stage '||st.step_order,pg_temp.move(a,CASE WHEN st.allowed_actions ? 'approve' THEN 'approve' ELSE 'save_comment' END,who)||pg_temp.at(a),'MOVED'||(st.step_order+1));
   END IF;
  END LOOP;
  -- independent approval: a supervisor who moved an application on cannot also decide it
  UPDATE public.workflow_instances SET current_step_id=(SELECT id FROM public.approval_steps WHERE workflow_id=w.id ORDER BY step_order DESC LIMIT 1) WHERE entity_id IN(b,c);
  IF (SELECT approver_role_id FROM public.approval_steps WHERE workflow_id=w.id ORDER BY step_order DESC LIMIT 1)=ls THEN
   INSERT INTO public.approval_actions(application_id,workflow_instance_id,step_id,actor_id,action,action_type,comments) SELECT b,(SELECT id FROM public.workflow_instances WHERE entity_id=b),id,anisha,'approve','approve','Moved on earlier' FROM public.approval_steps WHERE workflow_id=w.id AND step_order=1;
   PERFORM pg_temp.eq(k||'own review cannot be approved',pg_temp.fin(b,anisha),'OWN_REVIEW');
  END IF;
  PERFORM pg_temp.eq(k||'filer never decides',pg_temp.fin(c,ops),'WRONG_APPROVER');
 END LOOP;
 PERFORM pg_temp.eq('workflows checked',n::text,'6');
END $t$;
ROLLBACK;
