-- Rollback-only: the two licensing-only roles act at their own Real Estate stage and nowhere else.
BEGIN;
\ir _own_people.sql
SELECT set_config('app.workflow_mutation_context','trusted',true);
CREATE FUNCTION pg_temp.as_server() RETURNS void LANGUAGE sql AS $$ SELECT set_config('request.jwt.claim.sub','',true),set_config('request.jwt.claim.role','service_role',true),set_config('request.jwt.claims','{"role":"service_role"}',true) $$;
CREATE FUNCTION pg_temp.as_admin() RETURNS void LANGUAGE sql AS $$ SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',true),set_config('request.jwt.claim.role','authenticated',true),set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000001","role":"authenticated"}',true) $$;
CREATE FUNCTION pg_temp.staff(label text,home uuid,cover uuid,sec uuid,VARIADIC roles uuid[]) RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE u uuid; p uuid; BEGIN
 u:=pg_temp.clone_person((SELECT id FROM public.profiles WHERE email='officer-101@qa.olras.invalid'),home,label);
 PERFORM public.sec_assign_user_roles(u,roles);
 IF cover IS NOT NULL THEN
  INSERT INTO public.staff_portfolios(user_id,regulator_id,regulatory_function_id,status,effective_from,coverage_mode) VALUES(u,cover,(SELECT id FROM public.regulatory_functions WHERE key='licensing'),'active',now()-interval '1 day','listed') RETURNING id INTO p;
  INSERT INTO public.staff_portfolio_scopes(portfolio_id,scope_kind,sector_id) VALUES(p,'sector',sec);
 END IF;
 RETURN u; END $$;
CREATE FUNCTION pg_temp.app(reg uuid,sec uuid,wf uuid,filer uuid) RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE a uuid:=gen_random_uuid(); u uuid; s uuid; r uuid:=gen_random_uuid(); BEGIN
 u:=pg_temp.clone_person((SELECT id FROM public.profiles WHERE email='officer-101@qa.olras.invalid'),NULL,'applicant');
 SELECT id INTO s FROM public.approval_steps WHERE workflow_id=wf AND step_order=1;
 INSERT INTO public.applications(id,applicant_id,license_type,status,regulator_id,filed_by,workflow_id,current_step_id,submitted_at,data) VALUES(a,u,'Test','in_progress',reg,filer,wf,s,now(),jsonb_build_object('sector_id',sec,'entity_name','Test '||a));
 INSERT INTO public.workflow_instances(workflow_id,entity_type,entity_id,current_step_id,status,started_at) VALUES(wf,'application',a,s,'active',now());
 INSERT INTO public.registrations(id,user_id,sector_id,sub_sector_id,category_id,applicant_name,first_name,last_name,telephone,email,status) VALUES(r,u,sec,(SELECT id FROM public.sub_sectors ORDER BY id LIMIT 1),(SELECT id FROM public.categories ORDER BY id LIMIT 1),'Test','A','B','7584520000',left(a::text,8)||'@qa.olras.invalid','approved');
 INSERT INTO public.registration_licensing_handoffs(registration_id,application_id) VALUES(r,a);
 RETURN a; END $$;
CREATE FUNCTION pg_temp.flow(reg uuid,sec uuid,restricted boolean) RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE w uuid; o uuid:=public.licensing_restricted_officer_role(); d uuid:=public.licensing_restricted_approver_role(); BEGIN
 INSERT INTO public.approval_workflows(name,license_type,entity_type,is_active,regulator_id,sector_id) VALUES('Stage check '||gen_random_uuid(),'general','pre_application',true,reg,sec) RETURNING id INTO w;
 INSERT INTO public.approval_steps(workflow_id,step_order,name,approver_role,approver_role_id,approver_type,approver_config,allowed_actions) VALUES
  (w,1,'Officer','licensing_officer','745d7e65-6d87-4014-9b7f-0cc9d07d0054','role_based_user',CASE WHEN restricted THEN jsonb_build_object('role_ids',jsonb_build_array(o)) ELSE '{}' END,'["approve","return_for_correction"]'),
  (w,2,'Final','admin','b5c0d563-3923-4164-88d3-4b93bdb45509','role_based_user',CASE WHEN restricted THEN jsonb_build_object('role_ids',jsonb_build_array(d)) ELSE '{}' END,'["approve","reject","send_back"]');
 RETURN w; END $$;
CREATE FUNCTION pg_temp.move(a uuid,act text,u uuid) RETURNS text LANGUAGE sql AS $$ SELECT CASE WHEN r->>'success'='true' THEN CASE WHEN r->>'remark_only'='true' THEN 'REMARK' ELSE 'MOVED' END WHEN r->>'final_approval'='true' THEN 'FINAL' ELSE r->>'code' END FROM (SELECT public.perform_workflow_transition(a,NULL,NULL,act,'Stage check',u) r) x $$;
CREATE FUNCTION pg_temp.fin(a uuid,u uuid) RETURNS text LANGUAGE plpgsql AS $$ DECLARE r jsonb; BEGIN r:=public.perform_final_workflow_approval(a,NULL,NULL,'Stage check',u); RETURN CASE WHEN r->>'success'='true' THEN 'APPROVED' ELSE r->>'code' END; EXCEPTION WHEN insufficient_privilege THEN RETURN split_part(SQLERRM,':',1); END $$;
CREATE FUNCTION pg_temp.at(a uuid) RETURNS int LANGUAGE sql AS $$ SELECT s.step_order FROM public.workflow_instances i JOIN public.approval_steps s ON s.id=i.current_step_id WHERE i.entity_id=a $$;
CREATE FUNCTION pg_temp.eq(label text,got text,want text) RETURNS void LANGUAGE plpgsql AS $$ BEGIN IF got IS DISTINCT FROM want THEN RAISE EXCEPTION '%: got %, expected %',label,got,want; END IF; RAISE NOTICE 'PASS %',label; END $$;
DO $t$
DECLARE ra uuid; rb uuid; sa uuid; sb uuid; w uuid; plain uuid; o uuid:=public.licensing_restricted_officer_role(); d uuid:=public.licensing_restricted_approver_role();
 lo constant uuid:='745d7e65-6d87-4014-9b7f-0cc9d07d0054'; ap constant uuid:='b5c0d563-3923-4164-88d3-4b93bdb45509'; an constant uuid:='53d2b0ac-d874-4a71-90a3-833b40c3e7f0'; ls constant uuid:='324cd2a4-97f9-414f-8e13-afa890e48d87';
 officer uuid; decider uuid; both_u uuid; dual uuid; elsewhere uuid; othersector uuid; std_o uuid; std_a uuid; a uuid; b uuid; c uuid; e uuid; m text;
BEGIN
 ra:=pg_temp.own_regulator('Stage check A'); rb:=pg_temp.own_regulator('Stage check B'); sa:=pg_temp.own_sector('Stage A',ra); sb:=pg_temp.own_sector('Stage B',ra);
 INSERT INTO public.licensing_gate_configs(gate_key,applicability,is_active,regulator_id) SELECT g,'NOT_APPLICABLE',true,ra FROM unnest(ARRAY['forms_documents','fees','fit_and_proper']) g;
 w:=pg_temp.flow(ra,sa,true); plain:=pg_temp.flow(ra,NULL,false);
 PERFORM pg_temp.as_admin();
 officer:=pg_temp.staff('officer',NULL,ra,sa,an,o); decider:=pg_temp.staff('decider',rb,ra,sa,ls,d);
 both_u:=pg_temp.staff('officer also approver',NULL,ra,sa,o,ap); dual:=pg_temp.staff('decider also officer',NULL,ra,sa,lo,d);
 elsewhere:=pg_temp.staff('elsewhere',rb,NULL,NULL,o,d); othersector:=pg_temp.staff('other sector',NULL,ra,sb,o,d);
 std_o:=pg_temp.staff('standard officer',ra,NULL,NULL,lo); std_a:=pg_temp.staff('standard approver',ra,NULL,NULL,ap);
 -- exact packages: nothing outside licensing work
 SELECT string_agg(DISTINCT mo.key,',' ORDER BY mo.key) INTO m FROM public.sec_role_permissions rp JOIN public.sec_permissions p ON p.id=rp.permission_id JOIN public.sec_modules mo ON mo.id=p.module_id WHERE rp.role_id IN(o,d);
 PERFORM pg_temp.eq('packages stay inside licensing',m,'application_management,license_management,licensing,workflow_management');
 PERFORM pg_temp.eq('package sizes',(SELECT string_agg(n::text,',' ORDER BY n) FROM (SELECT count(*) n FROM public.sec_role_permissions WHERE role_id IN(o,d) GROUP BY role_id) x),'8,12');
 PERFORM set_config('request.jwt.claims','',true),set_config('request.jwt.claim.role','',true),set_config('request.jwt.claim.sub','',true);
 a:=pg_temp.app(ra,sa,w,NULL); b:=pg_temp.app(ra,sa,w,decider); c:=pg_temp.app(ra,sa,w,NULL); e:=pg_temp.app(ra,sa,plain,NULL);
 PERFORM pg_temp.as_server();
 -- officer stage
 PERFORM pg_temp.eq('approver refused at officer stage',pg_temp.move(a,'approve',decider),'WRONG_APPROVER');
 PERFORM pg_temp.eq('approver comment is only a remark',pg_temp.move(a,'save_comment',decider)||pg_temp.at(a),'REMARK1');
 PERFORM pg_temp.eq('other regulator refused',pg_temp.move(a,'approve',elsewhere),'FORBIDDEN');
 PERFORM pg_temp.eq('other sector refused',pg_temp.move(a,'approve',othersector),'FORBIDDEN');
 PERFORM pg_temp.eq('officer cannot skip to the decision',pg_temp.fin(a,officer),'NOT_LAST_STEP');
 PERFORM pg_temp.eq('officer moves it on',pg_temp.move(a,'approve',officer)||pg_temp.at(a),'MOVED2');
 -- final stage
 PERFORM pg_temp.eq('officer refused at final stage',pg_temp.move(a,'approve',officer),'WRONG_APPROVER');
 PERFORM pg_temp.eq('officer comment is only a remark at final stage',pg_temp.move(a,'save_comment',officer)||pg_temp.at(a),'REMARK2');
 PERFORM pg_temp.eq('officer refused final approval',pg_temp.fin(a,officer),'WRONG_APPROVER');
 PERFORM pg_temp.eq('officer refused even with an approver role',pg_temp.fin(a,both_u),'WRONG_APPROVER');
 PERFORM pg_temp.eq('final approval refused from another sector',pg_temp.fin(a,othersector),'FORBIDDEN');
 UPDATE public.sec_user_roles SET effective_until=now()-interval '1 minute' WHERE user_id=decider AND role_id=d;
 PERFORM pg_temp.eq('an expired approver role no longer counts',pg_temp.fin(a,decider),'WRONG_APPROVER');
 UPDATE public.sec_user_roles SET effective_until=NULL WHERE user_id=decider AND role_id=d;
 PERFORM pg_temp.eq('approver earlier remark does not block the decision',pg_temp.fin(a,decider),'APPROVED');
 -- own work
 PERFORM pg_temp.move(b,'approve',officer);
 PERFORM pg_temp.eq('approver refused for own filing',pg_temp.fin(b,decider),'MAKER_CANNOT_DECIDE');
 PERFORM pg_temp.move(c,'approve',dual);
 PERFORM pg_temp.eq('approver refused for own review',pg_temp.fin(c,dual),'OWN_REVIEW');
 PERFORM pg_temp.eq('another authorised approver can decide it',pg_temp.fin(c,std_a),'APPROVED');
 -- standard roles, and workflows that do not list the new roles, behave as before
 PERFORM pg_temp.eq('new officer role gives nothing elsewhere',pg_temp.move(e,'approve',officer),'WRONG_APPROVER');
 PERFORM pg_temp.eq('standard officer unchanged',pg_temp.move(e,'approve',std_o)||pg_temp.at(e),'MOVED2');
 PERFORM pg_temp.eq('new approver role gives nothing elsewhere',pg_temp.fin(e,decider),'WRONG_APPROVER');
 PERFORM pg_temp.eq('standard approver unchanged',pg_temp.fin(e,std_a),'APPROVED');
 -- the licensing responsibility opens no other function at that regulator
 FOREACH m IN ARRAY ARRAY['complaint_management','fit_and_proper','returns_management','fee_management','prudential_supervision','enforcement_management','inspection_management'] LOOP
  IF ra=ANY(public.sec_user_regulators(officer,ARRAY[m])) OR ra=ANY(public.sec_user_regulators(decider,ARRAY[m])) THEN RAISE EXCEPTION 'licensing responsibility reached %',m; END IF; END LOOP;
 RAISE NOTICE 'PASS no other function reached';
 IF has_function_privilege('authenticated','public.holds_restricted_licensing_role(uuid,uuid[])','execute') OR has_function_privilege('anon','public.workflow_lists_restricted_licensing_role(uuid)','execute') THEN RAISE EXCEPTION 'internal helper exposed'; END IF;
END $t$;
ROLLBACK;
