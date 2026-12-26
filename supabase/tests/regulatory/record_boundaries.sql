-- Rollback-only: letters, conduct cases, prudential work, register entries, notices, unknown records and renewals follow the
-- regulator, the right and the second-officer rule. Each rule has a person who is allowed and one who is refused.
BEGIN;
\ir _own_people.sql
CREATE FUNCTION pg_temp.act_as(u uuid) RETURNS void LANGUAGE sql AS $$ SELECT set_config('request.jwt.claim.sub',u::text,true),set_config('request.jwt.claims',jsonb_build_object('sub',u,'role','authenticated')::text,true) $$;
CREATE FUNCTION pg_temp.refused(q text) RETURNS boolean LANGUAGE plpgsql AS $$ BEGIN EXECUTE q; RETURN false; EXCEPTION WHEN insufficient_privilege THEN RETURN true; END $$;
CREATE FUNCTION pg_temp.person(mail text,reg uuid) RETURNS uuid LANGUAGE plpgsql AS $$ DECLARE s uuid; BEGIN SELECT id INTO s FROM public.profiles WHERE email=mail||'@qa.olras.invalid'; IF s IS NULL THEN RAISE EXCEPTION 'load the practice people first: %',mail; END IF; RETURN pg_temp.clone_person(s,reg,mail); END $$;
CREATE FUNCTION pg_temp.must(ok boolean,what text) RETURNS void LANGUAGE plpgsql AS $$ BEGIN IF ok IS DISTINCT FROM true THEN RAISE EXCEPTION 'FAILED %',what; END IF; END $$;
DO $$
DECLARE sa uuid:='00000000-0000-4000-8000-000000000001'; r1 uuid:=pg_temp.own_regulator('Regulator one'); r2 uuid:=pg_temp.own_regulator('Regulator two'); s1 uuid:=pg_temp.own_sector('Banking',r1); s2 uuid:=pg_temp.own_sector('Banking',r2);
 e1 uuid; e2 uuid; c1 uuid; c2 uuid; k1 uuid; k2 uuid; ro uuid; fin uuid; pr1 uuid; pr2 uuid; i1 uuid; t1 uuid; g1 uuid; d1 uuid; fp uuid; o1 uuid; o2 uuid; l1 uuid; rn uuid; far uuid; fn uuid; p uuid; q text; w uuid; tok jsonb; before text; n int;
BEGIN
 c1:=pg_temp.person('m1415-conduct',r1); c2:=pg_temp.person('m1415-conduct-other',r2); k1:=pg_temp.person('m16-correspondence',r1); k2:=pg_temp.person('m16-correspondence-other',r2);
 ro:=pg_temp.person('readonly-106',r1); fin:=pg_temp.person('finance-109',r1); pr1:=pg_temp.person('m1415-supervisor',r1); pr2:=pg_temp.person('m1415-supervisor',r2); fp:=pg_temp.person('fitproper-110',r1);
 o1:=pg_temp.person('supervisor-104',r1); o2:=pg_temp.person('supervisor-104',r1); d1:=pg_temp.person('supervisor-104',r1); far:=pg_temp.person('supervisor-104',r2);
 PERFORM pg_temp.act_as(sa);
 INSERT INTO licensees(name,sector_id,status) VALUES('T One Ltd',s1,'active') RETURNING id INTO e1; INSERT INTO licensees(name,sector_id,status) VALUES('T Two Ltd',s2,'active') RETURNING id INTO e2;
 PERFORM pg_temp.must(institution_regulator_ids(e1)=ARRAY[r1] AND institution_regulator_ids(e2)=ARRAY[r2],'the two institutions must belong to different regulators');

 -- conduct (0381, 0382)
 INSERT INTO conduct_investigations(licensee_id,allegation,status,due_date,source_type) SELECT e1,'Test allegation','opened',current_date-5,x.source_type FROM conduct_investigations x LIMIT 1 RETURNING id INTO i1;
 PERFORM pg_temp.act_as(c1); PERFORM pg_temp.must(can_view_conduct_investigation(i1) AND conduct_investigation_case(i1)->>'id'=i1::text AND conduct_supervision_unresolved_risks(e1)::text LIKE '%T One Ltd%','own conduct officer reads the case');
 PERFORM pg_temp.act_as(c2); PERFORM pg_temp.must(has_permission(c2,'market_conduct','view') AND NOT can_view_conduct_investigation(i1) AND pg_temp.refused(format('SELECT conduct_investigation_case(%L)',i1)) AND conduct_supervision_unresolved_risks(e1)='[]' AND conduct_overview()::text NOT LIKE '%T One Ltd%' AND conduct_supervision_loop_cases(_from=>current_date-30,_to=>current_date+1,_stage=>'investigated')::text NOT LIKE '%T One Ltd%','other regulator''s conduct officer is refused');
 PERFORM pg_temp.must(record_notice_recipients('conduct_supervision_loop',r1::text,ARRAY[c1,c2,fin,k1])=ARRAY[c1],'digest reaches entitled staff of that regulator only');
 RAISE NOTICE 'PASS conduct cases, dashboards and the digest follow the regulator and the right';

 -- message history and outside users (0384, 0385)
 PERFORM pg_temp.act_as(c1); PERFORM pg_temp.must(can_view_communications('conduct_investigation',i1),'own conduct officer reads the messages'); PERFORM pg_temp.act_as(c2); PERFORM pg_temp.must(NOT can_view_communications('conduct_investigation',i1),'other regulator does not');
 PERFORM pg_temp.act_as(sa); w:=pg_temp.person('m1415-institution-a',NULL); UPDATE profiles SET licensee_id=NULL WHERE id=w; DELETE FROM entity_user_access WHERE user_id=w; DELETE FROM ppoc_entity_mappings WHERE ppoc_user_id=w;
 INSERT INTO complaints(subject,description,licensee_id,regulator_id,internal_created_by) VALUES('Test complaint','Test',e1,r1,sa) RETURNING id INTO g1;
 PERFORM pg_temp.act_as(w); PERFORM pg_temp.must(NOT is_internal_staff(w) AND pg_temp.refused(format('SELECT complaint_case(%L)',g1)) AND NOT can_view_communications('complaint',g1) AND NOT EXISTS(SELECT 1 FROM supervisory_ai_reports_index()),'an outside user reaches no one else''s complaint, messages or internal assessments');
 UPDATE complaints SET complainant_id=w WHERE id=g1; PERFORM pg_temp.must(NOT pg_temp.refused(format('SELECT complaint_scope_require(%L)',g1)),'the complainant reaches their own');
 RAISE NOTICE 'PASS message history follows the record and outside users keep to their own records';

 -- letters (0369, 0370)
 PERFORM pg_temp.act_as(sa); INSERT INTO correspondence_threads(subject,sender_name,source_type,licensee_id,regulator_id) VALUES('Test letter','T One Ltd','general',e1,r1) RETURNING id INTO t1;
 PERFORM pg_temp.must(correspondence_thread_visible(t1,k1) AND correspondence_staff_can_work(k1,t1),'own correspondence officer works on the letter');
 PERFORM pg_temp.must(NOT correspondence_thread_visible(t1,k2) AND NOT t1=ANY(correspondence_staff_thread_ids(k2)),'other regulator''s officer cannot see it');
 PERFORM pg_temp.must(correspondence_thread_visible(t1,ro) AND NOT correspondence_staff_can_work(ro,t1),'read-only staff read it only');
 PERFORM pg_temp.act_as(ro); PERFORM pg_temp.must(pg_temp.refused(format('UPDATE correspondence_threads SET priority=''high'' WHERE id=%L',t1)),'read-only staff cannot change it');
 PERFORM pg_temp.act_as(k1); PERFORM pg_temp.must(NOT pg_temp.refused(format('UPDATE correspondence_threads SET priority=''high'' WHERE id=%L',t1)),'own officer can change it');
 RAISE NOTICE 'PASS letters follow the institution''s regulator and need a working right to change';

 -- prudential (0367, 0368, 0381)
 PERFORM pg_temp.act_as(pr1); PERFORM pg_temp.must(NOT pg_temp.refused(format('SELECT prudential_enforce(''view'',%L)',e1)),'own prudential supervisor'); PERFORM pg_temp.act_as(pr2); PERFORM pg_temp.must(has_permission(pr2,'prudential_supervision','view') AND pg_temp.refused(format('SELECT prudential_enforce(''view'',%L)',e1)),'other regulator''s prudential supervisor is refused');
 INSERT INTO compliance_audit_logs(object_type,object_id,action_type,user_id) SELECT 'licensee',e1::text,x.action_type,sa FROM compliance_audit_logs x LIMIT 1;
 PERFORM pg_temp.act_as(pr1); PERFORM pg_temp.must(EXISTS(SELECT 1 FROM prudential_entity_audit_history(e1)),'own supervisor reads the history'); PERFORM pg_temp.act_as(pr2); PERFORM pg_temp.must(NOT EXISTS(SELECT 1 FROM prudential_entity_audit_history(e1)),'other regulator reads no history'); PERFORM pg_temp.act_as(k1); PERFORM pg_temp.must(NOT EXISTS(SELECT 1 FROM prudential_entity_audit_history(e1)),'no prudential right, no history');
 RAISE NOTICE 'PASS prudential work and history follow the regulator and the right';

 -- unknown and missing records (0371)
 FOREACH w IN ARRAY ARRAY[o1,k1,fp,d1] LOOP
  PERFORM pg_temp.must(NOT staff_record_in_scope(w,'mystery_record',e1::text) AND NOT staff_record_in_scope(w,'fp_assessment',gen_random_uuid()::text) AND NOT staff_record_in_scope(w,'application',NULL) AND record_notice_recipients('mystery_record',e1::text,ARRAY[w])='{}','unknown or missing records are refused');
 END LOOP;
 PERFORM pg_temp.must(staff_record_in_scope(k1,'licensee',e1::text) AND NOT staff_record_in_scope(k2,'licensee',e1::text) AND staff_record_in_scope(sa,'licensee',e1::text),'a known institution follows its regulator');
 RAISE NOTICE 'PASS unknown and missing records open nothing';

 -- document register (0375, 0376)
 PERFORM pg_temp.act_as(sa); INSERT INTO document_groups(document_type,entity_type,entity_id,primary_entity_id,owner_id,confidentiality_classification) VALUES('Test entry','licensee',e1,e1,sa,'entity') RETURNING id INTO g1;
 PERFORM pg_temp.act_as(d1); PERFORM pg_temp.must(dms_can_view_document(g1),'own document officer sees the entry'); PERFORM pg_temp.act_as(far); PERFORM pg_temp.must(NOT dms_can_view_document(g1),'other regulator''s document officer does not');
 SELECT qual INTO q FROM pg_policies WHERE tablename='document_groups' AND policyname='doc_groups_update_own_or_staff';
 PERFORM pg_temp.act_as(d1); EXECUTE format('SELECT count(*) FROM document_groups WHERE id=%L AND (%s)',g1,q) INTO n; PERFORM pg_temp.must(n=0,'staff who can read an entry cannot rewrite it'); PERFORM pg_temp.act_as(sa); EXECUTE format('SELECT count(*) FROM document_groups WHERE id=%L AND (%s)',g1,q) INTO n; PERFORM pg_temp.must(n=1,'its owner can');
 PERFORM pg_temp.must((SELECT count(*) FROM pg_policies WHERE tablename='document_groups' AND cmd IN('UPDATE','ALL') AND permissive='PERMISSIVE')=1,'no second way to change an entry');
 RAISE NOTICE 'PASS register entries follow their record and are changed only by their owner';

 -- activity log (0377, 0378): evaluated as the table's own rule, for entries that name no known record
 SELECT qual INTO q FROM pg_policies WHERE tablename='audit_logs' AND policyname='case_regulator_boundary' AND permissive='RESTRICTIVE';
 INSERT INTO audit_logs(action,entity_type,entity_id,user_id) VALUES('test','mystery_record',gen_random_uuid()::text,sa);
 PERFORM pg_temp.act_as(k1); PERFORM pg_temp.must(NOT has_permission(k1,'settings','view') AND NOT has_permission(k1,'audit_management','view'),'the officer holds no audit or settings right'); EXECUTE format('SELECT count(*) FROM audit_logs WHERE entity_type=''mystery_record'' AND (%s)',q) INTO n; PERFORM pg_temp.must(n=0,'an unknown kind of entry stays closed');
 PERFORM pg_temp.act_as(sa); EXECUTE format('SELECT count(*) FROM audit_logs WHERE entity_type=''mystery_record'' AND (%s)',q) INTO n; PERFORM pg_temp.must(n>=1,'a Super Administrator reads it');
 -- AML/CFT entries keep the app's visibility (freeze, 0383); the same record under another domain does not
 SELECT id INTO w FROM supervisory_plan WHERE domain_code NOT LIKE 'AML%' LIMIT 1; PERFORM pg_temp.must(w IS NOT NULL AND NOT activity_entry_is_aml('supervisory_plan',w::text),'a prudential plan is not an AML/CFT entry');
 INSERT INTO supervisory_detector(code,name,domain_code,source_object,source_kind,config_owner,execution_mode,default_severity) SELECT 'T_AML','Test detector','AML_CFT',source_object,source_kind,config_owner,execution_mode,default_severity FROM supervisory_detector LIMIT 1;
 IF FOUND THEN PERFORM pg_temp.must((SELECT activity_entry_is_aml('supervisory_detector',id::text) FROM supervisory_detector WHERE code='T_AML'),'an AML/CFT record is recognised'); ELSE RAISE NOTICE 'SKIPPED AML/CFT recognition: no detector to copy'; END IF;
 RAISE NOTICE 'PASS unknown activity entries stay closed';

 -- renewals (0372)
 PERFORM pg_temp.act_as(sa); INSERT INTO licenses(license_number,license_type,status,holder_id,sector_id,regulator_id,valid_from,valid_until) VALUES('T-R1','Bank','active',gen_random_uuid(),s1,r1,now()-interval '1 year',now()+interval '20 days') RETURNING id INTO l1;
 INSERT INTO license_renewals(license_id,initiated_by,status) VALUES(l1,o1,'submitted') RETURNING id INTO rn;
 FOREACH w IN ARRAY ARRAY[o1] LOOP PERFORM pg_temp.act_as(w); PERFORM pg_temp.must(pg_temp.refused(format('UPDATE license_renewals SET status=''approved'',reviewed_by=%L WHERE id=%L',w,rn)),'whoever started a renewal cannot approve it'); END LOOP;
 PERFORM pg_temp.must(pg_temp.refused(format('UPDATE license_renewals SET initiated_by=%L WHERE id=%L',o2,rn)),'the starter cannot be rewritten');
 PERFORM set_config('app.workflow_mutation_context','trusted',true),set_config('app.workflow_actor_id',o1::text,true); PERFORM pg_temp.must(pg_temp.refused(format('UPDATE license_renewals SET status=''approved'',reviewed_by=%L WHERE id=%L',o1,rn)),'a forged signal does not help a signed-in person');
 PERFORM set_config('request.jwt.claims',jsonb_build_object('role','service_role')::text,true); PERFORM pg_temp.must(pg_temp.refused(format('UPDATE license_renewals SET status=''approved'',reviewed_by=%L WHERE id=%L',o1,rn)),'nor the server without an approved renewal application');
 PERFORM pg_temp.act_as(sa); INSERT INTO license_renewals(license_id,initiated_by,status) VALUES(l1,sa,'submitted'); PERFORM pg_temp.must(pg_temp.refused(format('UPDATE license_renewals SET status=''approved'',reviewed_by=%L WHERE license_id=%L AND initiated_by=%L',sa,l1,sa)),'a Super Administrator is not exempt');
 PERFORM pg_temp.act_as(o2); PERFORM pg_temp.must(NOT pg_temp.refused(format('UPDATE license_renewals SET status=''approved'',reviewed_by=%L WHERE id=%L',o2,rn)),'a second officer can approve');
 RAISE NOTICE 'PASS a renewal needs a second officer';

 -- responsibilities (0379, 0380)
 SELECT id INTO fn FROM regulatory_functions WHERE module_key='license_management'; PERFORM pg_temp.act_as(sa);
 INSERT INTO staff_portfolios(user_id,regulator_id,regulatory_function_id,status,effective_from,coverage_mode) VALUES(k2,r1,fn,'active',now()-interval '3 days','listed') RETURNING id INTO p;
 INSERT INTO staff_portfolio_scopes(portfolio_id,scope_kind,sector_id,effective_from,effective_to) VALUES(p,'sector',s1,now()-interval '3 days',now()+interval '1 day');
 PERFORM pg_temp.must(r1=ANY(sec_user_regulators(k2)),'a current responsibility attaches the officer');
 UPDATE staff_portfolio_scopes SET effective_to=now()-interval '1 minute' WHERE portfolio_id=p; PERFORM pg_temp.must(NOT r1=ANY(sec_user_regulators(k2)) AND NOT r1=ANY(module_staff_regulators(k2,ARRAY['license_management'])) AND NOT r1=ANY(staff_application_regulators(k2,'licensing')) AND r2=ANY(sec_user_regulators(k2)),'an emptied responsibility no longer does; the home regulator stays');
 UPDATE staff_portfolios SET coverage_mode='all' WHERE id=p; PERFORM pg_temp.must(r1=ANY(sec_user_regulators(k2)),'an all-sectors responsibility keeps attaching'); UPDATE staff_portfolios SET coverage_mode='listed' WHERE id=p;
 SELECT jsonb_agg(jsonb_build_object('id',id,'updated_at',updated_at) ORDER BY id) INTO tok FROM staff_portfolios WHERE user_id=k2 AND regulator_id=r1;
 PERFORM staff_sector_responsibilities_change(_user_id=>k2,_sector_id=>s1,_function_ids=>ARRAY[fn],_effective_from=>now()+interval '1 day',_expected=>tok);
 PERFORM pg_temp.must((SELECT count(*) FROM staff_portfolio_scopes WHERE portfolio_id=p AND ended_at IS NULL AND effective_from>now())=1 AND (SELECT count(*) FROM staff_portfolio_scopes WHERE portfolio_id=p AND ended_at IS NOT NULL)=1,'an expired responsibility can be given again and its history stays');
 PERFORM pg_temp.must(NOT r1=ANY(sec_user_regulators(k2)),'a planned responsibility opens nothing yet');
 RAISE NOTICE 'PASS expired, emptied and planned responsibilities';
END $$;
ROLLBACK;
