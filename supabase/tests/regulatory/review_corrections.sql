-- Rollback-only: corrections from the independent release review.
BEGIN;
\ir _own_people.sql
CREATE FUNCTION pg_temp.act_as(u uuid) RETURNS void LANGUAGE sql AS $$ SELECT set_config('request.jwt.claim.sub',u::text,true),set_config('request.jwt.claims',jsonb_build_object('sub',u,'role','authenticated')::text,true) $$;
DO $t$
DECLARE r1 uuid; r2 uuid; s1 uuid; s2 uuid; e1 uuid; e2 uuid; sup uuid; src uuid; pl uuid; aml uuid; n int; fn text; ro uuid;
BEGIN
 r1:=pg_temp.own_regulator('Review One'); r2:=pg_temp.own_regulator('Review Two'); s1:=pg_temp.own_sector('Review S1',r1); s2:=pg_temp.own_sector('Review S2',r2);
 INSERT INTO licensees(name,sector_id) VALUES('Review One Ltd',s1) RETURNING id INTO e1; INSERT INTO licensees(name,sector_id) VALUES('Review Two Ltd',s2) RETURNING id INTO e2;
 SELECT ur.user_id INTO src FROM sec_user_roles ur JOIN sec_roles r ON r.id=ur.role_id WHERE r.name='Prudential Supervisor' AND ur.status='active' AND NOT is_super_admin(ur.user_id) LIMIT 1;
 IF src IS NULL THEN RAISE EXCEPTION 'no prudential supervisor in the example data'; END IF;
 sup:=pg_temp.clone_person(src,r1,'review-sup');
 INSERT INTO supervisory_plan(factual_basis,reference,title,objective,regulator_id,entity_ids,domain_code,status,created_by) VALUES('Release review of the plan boundary, at least as long as the rule asks for.','REVIEW-'||left(gen_random_uuid()::text,8),'Review plan','x',r1,ARRAY[e1],'PRUDENTIAL','DRAFT',sup) RETURNING id INTO pl;
 PERFORM pg_temp.act_as(sup);
 UPDATE supervisory_plan SET objective='own change' WHERE id=pl; RAISE NOTICE 'PASS own plan still changes';
 BEGIN UPDATE supervisory_plan SET regulator_id=r2,entity_ids=ARRAY[e2] WHERE id=pl; RAISE EXCEPTION 'plan moved to another regulator' USING ERRCODE='XX000';
 EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'PASS plan cannot be moved out of scope'; END;
 -- the officer list: closed for another regulator's institution, open as before once an AML/CFT plan covers it
 PERFORM set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',true),set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
 INSERT INTO entity_supervision_assignments(entity_id,regulator_id,lead_supervisor_user_id,supervisor_id,status) VALUES(e2,r2,src,src,'active');
 -- a wide supervision right alone does not open another regulator's officers
 INSERT INTO sec_roles(key,name,status) VALUES('review_wide_supervision','Review wide supervision','active') RETURNING id INTO ro; INSERT INTO sec_role_permissions(role_id,permission_id) SELECT ro,p.id FROM sec_permissions p JOIN sec_modules m ON m.id=p.module_id WHERE m.key IN('prudential_supervision','supervisory_spine') AND p.key IN('view','view_all_entities'); INSERT INTO sec_user_roles(user_id,role_id,status) VALUES(sup,ro,'active');
 PERFORM pg_temp.act_as(sup); SELECT count(*) INTO n FROM supervisory_plan_eligible_officers(e2); IF n<>0 THEN RAISE EXCEPTION 'officers of another regulator listed: %',n; END IF; RAISE NOTICE 'PASS prudential list stays inside the regulator';
 PERFORM set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',true),set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
 INSERT INTO supervisory_plan(factual_basis,reference,title,objective,regulator_id,entity_ids,domain_code,status,created_by) VALUES('Release review of the plan boundary, at least as long as the rule asks for.','REVIEW-'||left(gen_random_uuid()::text,8),'Review AML plan','x',r2,ARRAY[e2],'AML_CFT','DRAFT',src);
 PERFORM pg_temp.act_as(sup); SELECT count(*) INTO n FROM supervisory_plan_eligible_officers(e2); IF n<1 THEN RAISE EXCEPTION 'AML/CFT plan officer list is empty'; END IF; RAISE NOTICE 'PASS AML/CFT plan keeps its officer list';
 FOR fn IN SELECT unnest(ARRAY['case_scope_open(uuid)','module_entity_ids(uuid,text[],uuid)','module_entity_in_scope(uuid,uuid,text[])','module_staff_regulators(uuid,text[])','supervision_entity_in_scope(uuid,uuid,text)','supervision_record_in_scope(uuid,uuid[],uuid,uuid,text)']) LOOP
  IF has_function_privilege('anon','public.'||fn,'execute') OR NOT has_function_privilege('authenticated','public.'||fn,'execute') THEN RAISE EXCEPTION 'wrong access to %',fn; END IF; END LOOP; RAISE NOTICE 'PASS signed-out callers cannot use the scope checks';
 IF (SELECT prosecdef FROM pg_proc WHERE proname='get_application_list_stats') THEN RAISE EXCEPTION 'list totals ignore the caller''s own rights'; END IF; RAISE NOTICE 'PASS list totals use the caller''s own rights';
END $t$;
ROLLBACK;
