-- Rollback-only: supervision records stay inside the regulators and responsibilities of a member of staff, for reading and
-- for every write, whoever holds an "all institutions" right. AML/CFT records and institution users keep their own rules.
BEGIN;
\ir _own_people.sql
CREATE FUNCTION pg_temp.act_as(u uuid) RETURNS void LANGUAGE sql AS $$ SELECT set_config('request.jwt.claim.sub',u::text,true),set_config('request.jwt.claims',jsonb_build_object('sub',u,'role','authenticated')::text,true) $$;
CREATE FUNCTION pg_temp.refused(label text,q text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
 BEGIN EXECUTE q; EXCEPTION WHEN insufficient_privilege THEN RETURN; END;
 RAISE EXCEPTION '% - was allowed',label;
END $$;
DO $$
DECLARE r1 uuid:=pg_temp.own_regulator('Regulator one'); r2 uuid:=pg_temp.own_regulator('Regulator two'); s1 uuid:=pg_temp.own_sector('Banking',r1); s2 uuid:=pg_temp.own_sector('Insurance',r1); s3 uuid:=pg_temp.own_sector('Leasing',r2);
 src uuid; ro uuid; own uuid; other uuid; two uuid; sect uuid; ended uuid; maker uuid; reader uuid; f uuid; pf uuid; w uuid;
 e1 uuid; e2 uuid; e3 uuid; p uuid; p3 uuid; pa uuid; pt uuid; it uuid; iv uuid; ex uuid; pas uuid; act uuid;
 sa uuid:='00000000-0000-4000-8000-000000000001'; why text:='Priorities follow the published ratings.';
BEGIN
 SELECT id INTO src FROM auth.users WHERE email='officer-107@qa.olras.invalid'; SELECT id INTO ro FROM auth.users WHERE email='readonly-106@qa.olras.invalid';
 own:=pg_temp.clone_person(src,r1,'own'); other:=pg_temp.clone_person(src,r2,'other'); two:=pg_temp.clone_person(src,r2,'two'); sect:=pg_temp.clone_person(src,r1,'one-sector'); ended:=pg_temp.clone_person(src,r1,'ended'); maker:=pg_temp.clone_person(src,r1,'maker'); reader:=pg_temp.clone_person(ro,r1,'reader');
 IF NOT has_permission(other,'prudential_supervision','view_all_entities') OR NOT has_any_permission(other,ARRAY['prudential_supervision.workflow_action']) THEN RAISE EXCEPTION 'test people do not hold the expected rights'; END IF;
 INSERT INTO licensees(name,sector_id,status) VALUES('T Bank',s1,'active') RETURNING id INTO e1; INSERT INTO licensees(name,sector_id,status) VALUES('T Insurer',s2,'active') RETURNING id INTO e2; INSERT INTO licensees(name,sector_id,status) VALUES('T Lessor',s3,'active') RETURNING id INTO e3;
 SELECT id INTO f FROM regulatory_functions WHERE module_key='prudential_supervision';
 INSERT INTO staff_portfolios(user_id,regulator_id,regulatory_function_id,coverage_mode,effective_from,status) VALUES(two,r1,f,'all',now()-interval '2 days','active'),(two,r2,f,'all',now()-interval '2 days','active');
 INSERT INTO staff_portfolios(user_id,regulator_id,regulatory_function_id,coverage_mode,effective_from,status) VALUES(sect,r1,f,'listed',now()-interval '2 days','active') RETURNING id INTO pf;
 INSERT INTO staff_portfolio_scopes(portfolio_id,scope_kind,sector_id,effective_from) VALUES(pf,'sector',s2,now()-interval '2 days');
 INSERT INTO staff_portfolios(user_id,regulator_id,regulatory_function_id,coverage_mode,effective_from,effective_to,status) VALUES(ended,r1,f,'all',now()-interval '9 days',now()-interval '1 day','active');
 INSERT INTO supervisory_plan(reference,title,objective,factual_basis,entity_ids,regulator_id,sector_id,domain_code,status,created_by) VALUES('T-SP-1','Bank plan','Objective for the bank','Published ratings support this work.',ARRAY[e1],r1,s1,'PRUDENTIAL','DRAFT',maker) RETURNING id INTO p;
 INSERT INTO supervisory_plan(reference,title,objective,factual_basis,entity_ids,regulator_id,sector_id,domain_code,status,created_by) VALUES('T-SP-3','Lessor plan','Objective','Published ratings support this work.',ARRAY[e3],r2,s3,'PRUDENTIAL','ACTIVE',maker) RETURNING id INTO p3;
 INSERT INTO supervisory_plan(reference,title,objective,factual_basis,entity_ids,regulator_id,sector_id,domain_code,status,created_by) VALUES('T-SP-A','AML plan','Objective','Published ratings support this work.',ARRAY[e1],r1,s1,'AML_CFT','DRAFT',maker) RETURNING id INTO pa;
 INSERT INTO supervisory_plan(reference,title,factual_basis,domain_code,status,created_by) VALUES('T-SP-T','No regulator','Published ratings support this work.','PRUDENTIAL','DRAFT',maker) RETURNING id INTO pt;
 INSERT INTO supervisory_plan_item(plan_id,title,entity_id,status,owner_id) VALUES(p,'Onsite examination',e1,'PENDING',maker) RETURNING id INTO it;
 INSERT INTO supervisory_intervention(reference,intervention_type,title,basis,licensee_id,regulator_id,sector_id,plan_id,domain_code,proposed_by) VALUES('T-SI-1','TARGETED_EXAMINATION','Check','Published ratings support this work.',e1,r1,s1,p,'PRUDENTIAL',maker) RETURNING id INTO iv;
 PERFORM set_config('request.jwt.claim.sub','',true),set_config('request.jwt.claims','',true);
 INSERT INTO examinations(entity_id,title,examination_type,engagement_type,stage,domain_code,origin_provenance) VALUES(e1,'Bank examination','FULL_SCOPE_ONSITE','FULL_SCOPE_ONSITE','planned','PRUDENTIAL','GOVERNED') RETURNING id INTO ex;

 FOREACH w IN ARRAY ARRAY[other,sect,ended] LOOP
  PERFORM pg_temp.act_as(w);
  IF supervision_record_in_scope(w,ARRAY[e1],r1,s1,'PRUDENTIAL') OR supervision_entity_in_scope(w,e1,'PRUDENTIAL') OR can_read_examination_in_domain(w,e1,'PRUDENTIAL') OR can_read_prudential_entity(w,e1) AND w=other OR e1=ANY(module_entity_ids(w,supervision_modules('PRUDENTIAL'))) THEN RAISE EXCEPTION '% reads the bank',(SELECT full_name FROM profiles WHERE id=w); END IF;
  PERFORM pg_temp.refused('submit',format('SELECT supervisory_plan_decision(%L,''submit'',%L)',p,why)); PERFORM pg_temp.refused('cancel',format('SELECT supervisory_plan_lifecycle(%L,''CANCELLED'',%L)',p,why));
  PERFORM pg_temp.refused('activity',format('SELECT supervisory_plan_item_save(%L,''Added'')',p)); PERFORM pg_temp.refused('activity change',format('SELECT supervisory_plan_action_transition(%L,''completed'')',it));
  PERFORM pg_temp.refused('reassign',format('SELECT supervisory_plan_change_request(%L,%L,''REASSIGN'',%L,NULL,NULL,%L)',p,it,own,why)); PERFORM pg_temp.refused('intervention decision',format('SELECT supervisory_intervention_decide(%L,''ENDORSED'',%L)',iv,why));
  PERFORM pg_temp.refused('plan for the bank',format('SELECT supervisory_plan_open(''New plan'',''PRUDENTIAL'',''Factual basis for a new plan here'',''Objective'',_entity_ids=>ARRAY[%L]::uuid[])',e1));
  PERFORM pg_temp.refused('examination change',format('UPDATE examinations SET title=''x'' WHERE id=%L',ex)); PERFORM pg_temp.refused('plan change',format('UPDATE supervisory_plan SET title=''x'' WHERE id=%L',p));
  IF (prudential_dashboard_metrics()->>'total_entities')::int<>(SELECT count(*) FROM licensees l WHERE l.id=ANY(module_entity_ids(w,ARRAY['prudential_supervision']))) THEN RAISE EXCEPTION 'counts differ from the list'; END IF;
 END LOOP;
 RAISE NOTICE 'PASS another regulator, another sector and ended responsibility: reading and every write refused';

 PERFORM pg_temp.act_as(own); PERFORM supervisory_plan_decision(p,'submit',why); PERFORM pg_temp.refused('own approval',format('SELECT supervisory_plan_decision(%L,''approve'',%L)',p,why));
 PERFORM pg_temp.act_as(maker); PERFORM pg_temp.refused('preparer approval',format('SELECT supervisory_plan_decision(%L,''approve'',%L)',p,why));
 PERFORM pg_temp.act_as(reader); PERFORM pg_temp.refused('read-only approval',format('SELECT supervisory_plan_decision(%L,''approve'',%L)',p,why));
 PERFORM pg_temp.act_as(other); PERFORM pg_temp.refused('other regulator approval',format('SELECT supervisory_plan_decision(%L,''approve'',%L)',p,why));
 PERFORM pg_temp.act_as(two); IF NOT supervision_record_in_scope(two,ARRAY[e1],r1,s1,'PRUDENTIAL') OR NOT supervision_record_in_scope(two,ARRAY[e3],r2,s3,'PRUDENTIAL') THEN RAISE EXCEPTION 'two-regulator authority lost'; END IF;
 PERFORM supervisory_plan_decision(p,'approve',why); IF (SELECT status FROM supervisory_plan WHERE id=p)<>'APPROVED' THEN RAISE EXCEPTION 'not approved'; END IF;
 PERFORM pg_temp.act_as(sect); IF NOT supervision_entity_in_scope(sect,e2,'PRUDENTIAL') THEN RAISE EXCEPTION 'own sector lost'; END IF;
 RAISE NOTICE 'PASS independent approval by an officer with two regulators; preparer, submitter, read-only and other regulator refused';

 IF NOT supervision_record_in_scope(other,ARRAY[e1],r1,s1,'AML_CFT') THEN RAISE EXCEPTION 'AML rule changed'; END IF;
 IF supervision_record_in_scope(own,'{}',NULL,NULL,'PRUDENTIAL') OR NOT supervision_record_in_scope(sa,'{}',NULL,NULL,'PRUDENTIAL') THEN RAISE EXCEPTION 'plan without a regulator is open'; END IF;
 PERFORM pg_temp.act_as(own); INSERT INTO supervisory_plan(reference,title,factual_basis,domain_code,status,created_by) VALUES('T-SP-N','Own regulator taken','Published ratings support this work.','PRUDENTIAL','DRAFT',own) RETURNING id INTO pt;
 IF (SELECT regulator_id FROM supervisory_plan WHERE id=pt)<>r1 THEN RAISE EXCEPTION 'regulator not taken from its only author regulator'; END IF;
 PERFORM set_config('request.jwt.claim.sub','',true),set_config('request.jwt.claims','',true); UPDATE supervisory_plan SET title='Background' WHERE id=p;
 RAISE NOTICE 'PASS AML/CFT unchanged, no-regulator plan closed, background work unaffected';
END $$;
ROLLBACK;
