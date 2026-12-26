-- Rollback-only trial of proposed-workflows.sql with look-alike applications; nothing stays, nothing is activated.
BEGIN;
\ir ../../../supabase/tests/regulatory/_own_people.sql
SELECT set_config('app.workflow_mutation_context','trusted',true);
CREATE FUNCTION pg_temp.as_server() RETURNS void LANGUAGE sql AS $$ SELECT set_config('request.jwt.claim.sub','',true),set_config('request.jwt.claim.role','service_role',true),set_config('request.jwt.claims','{"role":"service_role"}',true) $$;
CREATE FUNCTION pg_temp.eq(label text,got text,want text) RETURNS void LANGUAGE plpgsql AS $$ BEGIN IF got IS DISTINCT FROM want THEN RAISE EXCEPTION '%: got %, expected %',label,got,want; END IF; RAISE NOTICE 'PASS %',label; END $$;
CREATE FUNCTION pg_temp.staff(label text,home uuid,reg uuid,sec uuid,VARIADIC roles uuid[]) RETURNS uuid LANGUAGE plpgsql AS $$ DECLARE u uuid; p uuid; BEGIN
 u:=pg_temp.clone_person((SELECT id FROM public.profiles WHERE email='officer-101@qa.olras.invalid'),home,label); PERFORM public.sec_assign_user_roles(u,roles);
 INSERT INTO public.staff_portfolios(user_id,regulator_id,regulatory_function_id,status,effective_from,coverage_mode) VALUES(u,reg,(SELECT id FROM public.regulatory_functions WHERE key='licensing'),'active',now()-interval '1 day','listed') RETURNING id INTO p;
 INSERT INTO public.staff_portfolio_scopes(portfolio_id,scope_kind,sector_id) VALUES(p,'sector',sec); RETURN u; END $$;
CREATE FUNCTION pg_temp.gates(a uuid) RETURNS text LANGUAGE sql AS $$ SELECT COALESCE(string_agg((g->>'gate')||'='||(g->>'state'),', ' ORDER BY g->>'gate'),'none') FROM jsonb_array_elements(public.application_licensing_readiness(a)->'gates') g WHERE g->>'state' NOT IN('PASS','NOT_APPLICABLE') $$;
CREATE FUNCTION pg_temp.mv(a uuid,act text,u uuid) RETURNS text LANGUAGE sql AS $$ SELECT CASE WHEN r->>'success'='true' THEN CASE WHEN r->>'remark_only'='true' THEN 'REMARK' ELSE 'MOVED' END ELSE COALESCE(r->>'code','FINAL') END FROM (SELECT public.perform_workflow_transition(a,NULL,NULL,act,'Trial',u) r) x $$;
CREATE FUNCTION pg_temp.fin(a uuid,u uuid) RETURNS text LANGUAGE plpgsql AS $$ DECLARE r jsonb; BEGIN r:=public.perform_final_workflow_approval(a,NULL,NULL,'Trial',u); RETURN CASE WHEN r->>'success'='true' THEN 'APPROVED' ELSE r->>'code' END; EXCEPTION WHEN insufficient_privilege THEN RETURN split_part(SQLERRM,':',1); END $$;
DO $s$
DECLARE apex constant uuid:='074dbd46-12dd-43da-9076-8a335d88b9cf'; ibr constant uuid:='00c4544b-1f9b-4495-b752-5d516623457f'; edu constant uuid:='580485b1-c837-453e-8c70-d0a8b578dd6e'; ai constant uuid:='6c4faa23-9cc6-41d3-9027-38b3345f76de'; re constant uuid:='7cdfbbba-ee15-4da1-a88a-41845255dcc2';
 q record; u uuid; a uuid; r uuid; sub uuid; cat uuid; t uuid; v uuid;
BEGIN
 DELETE FROM public.licensing_gate_configs WHERE regulator_id IN(apex,ibr);  -- the live app declares nothing for these two sectors
 INSERT INTO public.sectors(id,name,status,regulator_id) VALUES(edu,'Education & Training','active',apex),(ai,'AI Investment','active',ibr) ON CONFLICT(id) DO NOTHING;
 FOR q IN SELECT * FROM (VALUES('APP-2026-002027',apex,edu,'paid'),('APP-2026-002033',apex,edu,'waiting'),('APP-2026-002041',ibr,ai,'none'),('APP-2026-002045',ibr,ai,'none')) x(num,reg,sec,pay) LOOP
  SELECT id INTO sub FROM public.sub_sectors WHERE sector_id=q.sec LIMIT 1; IF sub IS NULL THEN INSERT INTO public.sub_sectors(sector_id,name,status) VALUES(q.sec,'Trial sub-sector','active') RETURNING id INTO sub; END IF;
  SELECT id INTO cat FROM public.categories WHERE sub_sector_id=sub LIMIT 1; IF cat IS NULL THEN INSERT INTO public.categories(sector_id,sub_sector_id,name,status) VALUES(q.sec,sub,'Trial category','active') RETURNING id INTO cat; END IF;
  u:=pg_temp.clone_person((SELECT id FROM public.profiles WHERE email='officer-101@qa.olras.invalid'),NULL,'applicant'); a:=gen_random_uuid(); r:=gen_random_uuid();
  INSERT INTO public.applications(id,application_number,applicant_id,license_type,status,regulator_id,submitted_at,data) VALUES(a,q.num,u,'Trial - Trial - Trial','submitted',q.reg,now()-interval '14 days',
   jsonb_build_object('sector_id',q.sec,'sub_sector_id',sub,'category_id',cat,'registration_id',r,'entity_name','Trial '||q.num,'forms_data',jsonb_build_object('f1',jsonb_build_object('name','kept'))));
  UPDATE public.applications SET application_number=q.num WHERE id=a AND application_number<>q.num;
  INSERT INTO public.registrations(id,user_id,sector_id,sub_sector_id,category_id,applicant_name,first_name,last_name,telephone,email,status) VALUES(r,u,q.sec,sub,cat,'Trial','A','B','7584520000',left(a::text,8)||'@qa.olras.invalid','approved');
  INSERT INTO public.registration_licensing_handoffs(registration_id,application_id) VALUES(r,a);
  SELECT fv.id,fv.template_id INTO v,t FROM public.form_versions fv ORDER BY fv.id LIMIT 1;
  INSERT INTO public.application_form_requirements(application_id,template_id,form_version_id,is_required,sequence,status) VALUES(a,t,v,true,0,'SUBMITTED');
  IF q.pay<>'none' THEN
   INSERT INTO public.fee_assessments SELECT (jsonb_populate_record(NULL::public.fee_assessments,to_jsonb(f)||jsonb_build_object('id',gen_random_uuid(),'assessment_number','FA-T-'||left(a::text,8),'idempotency_key','T:'||a,'application_id',a,'license_id',NULL,'entity_id',NULL,'assessed_total',50,'currency','XCD','superseded_at',NULL))).* FROM public.fee_assessments f WHERE f.application_id IS NOT NULL LIMIT 1;
   INSERT INTO public.payments(application_id,user_id,amount,currency,payment_method,status,verification_status) VALUES(a,u,50,'XCD','offline',CASE q.pay WHEN 'paid' THEN 'completed' ELSE 'pending_verification' END,CASE q.pay WHEN 'paid' THEN 'approved' ELSE 'pending' END);
  END IF;
 END LOOP;
END $s$;
CREATE TEMP TABLE was AS SELECT a.id,a.application_number num,md5(a.data::text) d,a.submitted_at,a.status,a.regulator_id,(SELECT md5(COALESCE(string_agg(to_jsonb(p)::text,'' ORDER BY p.id),'')) FROM public.payments p WHERE p.application_id=a.id) pay,(SELECT md5(string_agg(to_jsonb(f)::text,'')) FROM public.application_form_requirements f WHERE f.application_id=a.id) forms,(SELECT count(*) FROM public.notifications n WHERE n.entity_id=a.id::text) notes FROM public.applications a WHERE a.application_number IN('APP-2026-002027','APP-2026-002033','APP-2026-002041','APP-2026-002045');
CREATE TEMP TABLE wf_was AS SELECT md5(string_agg(to_jsonb(s)::text,'' ORDER BY s.id)) m FROM public.approval_steps s;
SELECT pg_temp.as_server();
\i .lovable/reviews/workflow-proposals/proposed-workflows.sql
DO $c$
DECLARE apex constant uuid:='074dbd46-12dd-43da-9076-8a335d88b9cf'; ibr constant uuid:='00c4544b-1f9b-4495-b752-5d516623457f'; edu constant uuid:='580485b1-c837-453e-8c70-d0a8b578dd6e'; ai constant uuid:='6c4faa23-9cc6-41d3-9027-38b3345f76de'; re constant uuid:='7cdfbbba-ee15-4da1-a88a-41845255dcc2';
 we constant uuid:='b7d20e00-0000-4000-8000-000000000001'; wa constant uuid:='b7d20e00-0000-4000-8000-000000000002'; o constant uuid:=public.licensing_restricted_officer_role(); d constant uuid:=public.licensing_restricted_approver_role();
 w record; offa uuid; offi uuid; deca uuid; deci uuid; p uuid; other uuid; x text; n uuid;
BEGIN
 FOR w IN SELECT was.*,a.workflow_id,s.step_order,a.data,a.submitted_at sub2,a.status st2,a.regulator_id reg2 FROM was JOIN public.applications a USING(id) JOIN public.approval_steps s ON s.id=a.current_step_id ORDER BY num LOOP
  PERFORM pg_temp.eq(w.num||' enters stage 1 of its own workflow',w.workflow_id||' '||w.step_order,CASE WHEN w.regulator_id=apex THEN we ELSE wa END||' 1');
  PERFORM pg_temp.eq(w.num||' answers, submission date, status, regulator, payments and forms unchanged',(w.d=md5(w.data::text) AND w.submitted_at=w.sub2 AND w.status=w.st2 AND w.regulator_id=w.reg2
    AND w.pay=(SELECT md5(COALESCE(string_agg(to_jsonb(q)::text,'' ORDER BY q.id),'')) FROM public.payments q WHERE q.application_id=w.id) AND w.forms=(SELECT md5(string_agg(to_jsonb(f)::text,'')) FROM public.application_form_requirements f WHERE f.application_id=w.id))::text,'true');
  PERFORM pg_temp.eq(w.num||' running it again adds nothing',(public.repair_application_workflow(w.id)->>'created')||(SELECT count(*) FROM public.workflow_instances WHERE entity_id=w.id),'false1');
  RAISE NOTICE 'INFO % still needed before final approval: %',w.num,pg_temp.gates(w.id);
 END LOOP;
 PERFORM pg_temp.eq('existing workflows unchanged',(SELECT md5(string_agg(to_jsonb(s)::text,'' ORDER BY s.id)) FROM public.approval_steps s WHERE s.workflow_id NOT IN(we,wa)),(SELECT m FROM wf_was));
 -- future applications
 SELECT r.workflow_id::text INTO x FROM public._resolve_application_workflow('Anything new',apex,edu,NULL,false,NULL,NULL) r; PERFORM pg_temp.eq('a new Education & Training application picks its workflow',x,we::text);
 SELECT r.workflow_id::text INTO x FROM public._resolve_application_workflow('Anything new',ibr,ai,NULL,false,NULL,NULL) r; PERFORM pg_temp.eq('a new AI Investment application picks its workflow',x,wa::text);
 SELECT r.workflow_id::text INTO x FROM public._resolve_application_workflow('Anything new',apex,re,NULL,false,NULL,NULL) r; PERFORM pg_temp.eq('Real Estate keeps its own workflow',x,'ca9bbe0a-6d29-40b4-891b-861a214070c2');
 other:=pg_temp.own_sector('International Banks',ibr);
 PERFORM pg_temp.eq('other International Bank Regulators sectors are not captured',(SELECT count(*) FROM public._resolve_application_workflow('Anything new',ibr,other,NULL,false,NULL,NULL) r WHERE r.workflow_id IN(we,wa))::text,'0');
 PERFORM pg_temp.eq('licence requests after issue are not captured',(SELECT count(*) FROM public._resolve_application_workflow('Anything new',apex,edu,NULL,true,NULL,NULL) r WHERE r.workflow_id IN(we,wa))::text,'0');
 -- officers
 PERFORM set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',true),set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
 offa:=pg_temp.staff('Apex officer',NULL,apex,edu,o); offi:=pg_temp.staff('Banks officer',NULL,ibr,ai,o); deca:=pg_temp.staff('Apex approver',NULL,apex,edu,d); deci:=pg_temp.staff('Banks approver',ibr,ibr,ai,d); PERFORM pg_temp.as_server();
 FOR w IN SELECT * FROM was ORDER BY num LOOP
  PERFORM pg_temp.eq(w.num||' other regulator''s officer refused',pg_temp.mv(w.id,'approve',CASE WHEN w.regulator_id=apex THEN offi ELSE offa END),'FORBIDDEN');
  PERFORM pg_temp.eq(w.num||' approver refused at officer review',pg_temp.mv(w.id,'approve',CASE WHEN w.regulator_id=apex THEN deca ELSE deci END),'WRONG_APPROVER');
  PERFORM pg_temp.eq(w.num||' officer review passes it on',pg_temp.mv(w.id,'approve',CASE WHEN w.regulator_id=apex THEN offa ELSE offi END),'MOVED');
  PERFORM pg_temp.eq(w.num||' officer refused final approval',pg_temp.fin(w.id,CASE WHEN w.regulator_id=apex THEN offa ELSE offi END),'WRONG_APPROVER');
  x:=pg_temp.fin(w.id,CASE WHEN w.regulator_id=apex THEN deca ELSE deci END); PERFORM pg_temp.eq(w.num||' final approval waits for the open decisions',(x IN('BUSINESS_CONFIGURATION_REQUIRED','LICENSING_READINESS_BLOCKED'))::text,'true');
 END LOOP;
 -- with the regulator's declarations made (trial values only), the same applications finish without a new payment
 INSERT INTO public.licensing_gate_configs(gate_key,applicability,is_active,regulator_id,sector_id) VALUES('fit_and_proper','NOT_APPLICABLE',true,apex,edu),('fit_and_proper','NOT_APPLICABLE',true,ibr,ai),('fees','NOT_APPLICABLE',true,ibr,ai);
 FOR w IN SELECT * FROM was ORDER BY num LOOP
  IF w.num='APP-2026-002033' THEN PERFORM pg_temp.eq(w.num||' waits only for Finance to verify the payment already made',pg_temp.gates(w.id),'fees=REQUIRED_AND_INCOMPLETE');
   UPDATE public.payments SET status='completed',verification_status='approved' WHERE application_id=w.id; END IF;
  PERFORM pg_temp.eq(w.num||' final approval completes',pg_temp.fin(w.id,CASE WHEN w.regulator_id=apex THEN deca ELSE deci END),'APPROVED');
  PERFORM pg_temp.eq(w.num||' no second payment',(SELECT count(*) FROM public.payments WHERE application_id=w.id)::text,CASE WHEN w.regulator_id=apex THEN '1' ELSE '0' END);
 END LOOP;
END $c$;
ROLLBACK;
