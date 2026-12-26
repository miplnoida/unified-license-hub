-- Rollback-only: a return is read, filed, assigned, compared and decided only by staff whose regulators cover the
-- institution, by the institution's own users and by a Super Administrator; nobody approves in another person's name.
BEGIN;
\ir _own_people.sql
CREATE FUNCTION pg_temp.act_as(u uuid) RETURNS void LANGUAGE sql AS $$ SELECT set_config('request.jwt.claim.sub',u::text,true),set_config('request.jwt.claims',jsonb_build_object('sub',u,'role','authenticated')::text,true) $$;
CREATE FUNCTION pg_temp.refused(q text) RETURNS boolean LANGUAGE plpgsql AS $$ BEGIN EXECUTE q; RETURN false; EXCEPTION WHEN insufficient_privilege THEN RETURN true; END $$;
CREATE FUNCTION pg_temp.copy_row(tbl regclass, src uuid, patch jsonb) RETURNS uuid LANGUAGE plpgsql AS $$ DECLARE n uuid:=gen_random_uuid(); BEGIN
 EXECUTE format('INSERT INTO %1$s SELECT (jsonb_populate_record(NULL::%1$s, to_jsonb(t)||$1||jsonb_build_object(''id'',$2))).* FROM %1$s t WHERE t.id=$3',tbl) USING patch,n,src; RETURN n; END $$;
DO $$
DECLARE r1 uuid:=pg_temp.own_regulator('Regulator one'); r2 uuid:=pg_temp.own_regulator('Regulator two'); s1 uuid:=pg_temp.own_sector('Banking',r1);
 sa uuid:='00000000-0000-4000-8000-000000000001'; ofc uuid; sup uuid; far uuid; two uuid; inst uuid; e1 uuid; d uuid; o uuid; p uuid; f uuid; v uuid; lr uuid; w uuid; q text; n int;
BEGIN
 SELECT id INTO ofc FROM profiles WHERE email='m09-returns-officer@qa.olras.invalid'; SELECT id INTO sup FROM profiles WHERE email='m09-returns-supervisor@qa.olras.invalid';
 IF ofc IS NULL OR sup IS NULL THEN RAISE EXCEPTION 'load db/snapshots/11 first'; END IF;
 far:=pg_temp.clone_person(sup,r2,'returns-other-regulator'); two:=pg_temp.clone_person(sup,r2,'returns-two-regulators'); ofc:=pg_temp.clone_person(ofc,r1,'returns-officer'); sup:=pg_temp.clone_person(sup,r1,'returns-supervisor');
 inst:=pg_temp.clone_person('00000000-0000-4000-8000-000000001421',NULL,'returns-institution-user');
 INSERT INTO licensees(name,sector_id,status) VALUES('R One Ltd',s1,'active') RETURNING id INTO e1;
 UPDATE profiles SET licensee_id=NULL WHERE id=inst;
 PERFORM pg_temp.act_as(sa);
 PERFORM pg_temp.copy_row('entity_user_memberships',m.id,jsonb_build_object('entity_id',e1,'user_id',inst)) FROM entity_user_memberships m WHERE entity_membership_current(m.status,m.effective_from,m.effective_to) LIMIT 1;
 SELECT f0.return_definition_id INTO d FROM return_filings f0 LIMIT 1; UPDATE return_definitions SET regulator_id=r1 WHERE id=d;
 SELECT pg_temp.copy_row('entity_reporting_obligations',x.entity_reporting_obligation_id,jsonb_build_object('entity_id',e1,'license_id',NULL)) INTO o FROM return_filings x LIMIT 1;
 SELECT pg_temp.copy_row('reporting_periods',x.reporting_period_id,jsonb_build_object('entity_reporting_obligation_id',o)) INTO p FROM return_filings x LIMIT 1;
 SELECT pg_temp.copy_row('return_filings',x.id,jsonb_build_object('entity_id',e1,'entity_reporting_obligation_id',o,'reporting_period_id',p,'filing_reference','R-TEST-1','status','DRAFT','assigned_reviewer_id',NULL,'accepted_version_id',NULL)) INTO f FROM return_filings x LIMIT 1;
 INSERT INTO return_filing_versions(return_filing_id,version_number,status) VALUES(f,1,'DRAFT') RETURNING id INTO v;
 -- somebody with a named second regulator keeps both
 INSERT INTO staff_portfolios(user_id,regulator_id,regulatory_function_id,status,effective_from,coverage_mode) SELECT two,r1,x.id,'active',now()-interval '1 day','all' FROM regulatory_functions x WHERE x.module_key='returns_management' LIMIT 1;
 GET DIAGNOSTICS n=ROW_COUNT;

 FOREACH w IN ARRAY ARRAY[ofc,sup,sa] LOOP PERFORM pg_temp.act_as(w);
  IF NOT can_read_entity_returns(w,e1) OR NOT returns_can_view_filing_scope(e1) OR pg_temp.refused(format('SELECT returns_filing_detail(%L)',f)) OR NOT EXISTS(SELECT 1 FROM returns_filing_queue_v2() WHERE filing_id=f) THEN RAISE EXCEPTION 'own regulator lost the return'; END IF; END LOOP;
 PERFORM pg_temp.act_as(ofc); IF NOT returns_can_file(e1) THEN RAISE EXCEPTION 'staff filing inside the regulator must keep working'; END IF;
 IF n=1 THEN PERFORM pg_temp.act_as(two); IF NOT can_read_entity_returns(two,e1) THEN RAISE EXCEPTION 'two-regulator authority lost'; END IF; END IF;
 RAISE NOTICE 'PASS returns staff keep the returns of their own regulators (second regulator checked: %)',n=1;

 PERFORM pg_temp.act_as(far);
 IF NOT has_permission(far,'returns_management','view') OR NOT has_permission(far,'returns_management','review') THEN RAISE EXCEPTION 'the other person must hold the returns rights'; END IF;
 IF can_read_entity_returns(far,e1) OR returns_can_view_filing_scope(e1) OR returns_can_file(e1) OR returns_can_prepare(e1) THEN RAISE EXCEPTION 'another regulator reaches the return'; END IF;
 IF EXISTS(SELECT 1 FROM returns_filing_queue_v2() WHERE filing_id=f) OR EXISTS(SELECT 1 FROM returns_filing_queue() WHERE filing_id=f) OR EXISTS(SELECT 1 FROM returns_entity_calendar(e1)) OR (returns_filing_queue_counts(NULL,NULL,e1)->>'total')::int<>0 THEN RAISE EXCEPTION 'another regulator sees it in lists or counts'; END IF;
 FOREACH q IN ARRAY ARRAY[format('SELECT returns_filing_detail(%L)',f),format('SELECT returns_entity_summary(%L::uuid)',e1),format('SELECT returns_compare_filing_versions(%L,%L)',v,v),format('SELECT returns_open_filing(%L)',p),
   format('SELECT returns_submit_filing(%L,true)',v),format('SELECT returns_validate_filing(%L)',v),format('SELECT returns_snapshot_filing_currency(%L)',f),format('SELECT returns_rebase_filing_currency(%L,''Attempt from elsewhere'')',f),
   format('SELECT returns_assign_filing(%L,%L,NULL)',f,far),format('SELECT returns_review_filing(%L,''ACCEPT'',''Attempt from elsewhere'')',v),format('SELECT returns_request_amendment(%L,''Attempt from elsewhere'')',f)] LOOP
  IF NOT pg_temp.refused(q) THEN RAISE EXCEPTION 'not refused for another regulator: %',q; END IF; END LOOP;
 PERFORM pg_temp.act_as(sup);
 IF NOT pg_temp.refused(format('SELECT returns_assign_filing(%L,%L,NULL)',f,far)) THEN RAISE EXCEPTION 'a return was given to another regulator''s officer'; END IF;
 -- giving a return and acting on it use one test
 IF (SELECT bool_or(id=far) FROM returns_assignable_officers(f)) OR NOT (SELECT bool_or(id=sup) FROM returns_assignable_officers(f)) THEN RAISE EXCEPTION 'wrong people offered'; END IF;
 IF pg_temp.refused(format('SELECT returns_assign_filing(%L,%L,NULL)',f,sup)) THEN RAISE EXCEPTION 'an eligible officer could not be given the return'; END IF;
 IF regulatory_scope_allows(ofc,'returns_management','review',NULL::uuid,NULL::uuid,NULL::uuid,e1,ofc) OR NOT pg_temp.refused(format('SELECT returns_assign_filing(%L,%L,NULL)',f,ofc)) THEN RAISE EXCEPTION 'an officer limited to assigned institutions was given an unassigned institution''s return'; END IF;
 PERFORM pg_temp.act_as(sa); INSERT INTO entity_supervision_assignments(entity_id,regulator_id,supervisor_id,lead_supervisor_user_id,status,effective_from) VALUES(e1,r1,ofc,ofc,'active',now()-interval '1 day');
 PERFORM pg_temp.act_as(sup);
 IF NOT regulatory_scope_allows(ofc,'returns_management','review',NULL::uuid,NULL::uuid,NULL::uuid,e1,ofc) OR pg_temp.refused(format('SELECT returns_assign_filing(%L,%L,NULL)',f,ofc)) THEN RAISE EXCEPTION 'an officer assigned to the institution must be given the return and able to act'; END IF;
 IF NOT pg_temp.refused(format('SELECT returns_assign_filing(%L,(SELECT id FROM profiles WHERE email=''m1415-readonly@qa.olras.invalid''),NULL)',f)) THEN RAISE EXCEPTION 'a read-only officer was given the return'; END IF;
 PERFORM pg_temp.act_as(far); IF EXISTS(SELECT 1 FROM returns_assignable_officers(f)) THEN RAISE EXCEPTION 'another regulator lists the officers'; END IF;
 RAISE NOTICE 'PASS another regulator is refused on every returns command';

 PERFORM pg_temp.act_as(inst);
 IF NOT can_read_entity_returns(inst,e1) THEN RAISE EXCEPTION 'the institution lost its own return'; END IF;
 RAISE NOTICE 'PASS institution users keep their own returns';

 -- older returns
 PERFORM pg_temp.act_as(sa);
 INSERT INTO returns_filed(entity_id,return_configuration_id,return_period,period_start_date,period_end_date,return_year,workflow_status,created_by) VALUES(e1,(SELECT id FROM return_configs LIMIT 1),'Q1','2026-01-01','2026-03-31',2026,'SUB',sa) RETURNING id INTO lr;
 IF can_read_return_filed(far,lr) OR can_mutate_return_filed(far,lr) OR legacy_return_can_file(far,e1,NULL) OR NOT can_read_return_filed(sup,lr) OR legacy_return_can_file(inst,e1,NULL) IS DISTINCT FROM returns_entitlement_ok(inst,e1) THEN RAISE EXCEPTION 'older return scope'; END IF;
 -- an institution user holds the returns rights, but only for the own institution
 DECLARE e2 uuid; l2 uuid; BEGIN INSERT INTO licensees(name,sector_id,status) VALUES('R Two Ltd',s1,'active') RETURNING id INTO e2;
  INSERT INTO returns_filed(entity_id,return_configuration_id,return_period,period_start_date,period_end_date,return_year,workflow_status,created_by) VALUES(e2,(SELECT id FROM return_configs LIMIT 1),'Q1','2026-01-01','2026-03-31',2026,'TEMP',sa) RETURNING id INTO l2;
  PERFORM pg_temp.act_as(inst); IF NOT has_permission(inst,'returns_management','edit') THEN RAISE EXCEPTION 'the institution user must hold the edit right'; END IF;
  IF can_read_return_filed(inst,l2) OR can_mutate_return_filed(inst,l2) OR legacy_return_can_file(inst,e2,NULL) OR has_portal_capability(inst,e2,'returns','can_view_status') OR NOT can_read_return_filed(inst,lr) THEN RAISE EXCEPTION 'institution user and older returns'; END IF;
  PERFORM pg_temp.act_as(sa); IF has_portal_capability(far,e2,'returns','can_view_status') OR NOT has_portal_capability(sup,e2,'returns','can_view_status') THEN RAISE EXCEPTION 'staff acting for an institution'; END IF;
 END;
 PERFORM pg_temp.act_as(far);
 FOREACH q IN ARRAY ARRAY[format('SELECT legacy_return_review_decision(%L,''approve'',''Attempt from elsewhere'')',lr),format('SELECT start_return_workflow(%L)',lr),format('SELECT recompute_return_ratios(%L)',lr),format('SELECT reject_return(%L,''Attempt from elsewhere'')',lr),format('SELECT snapshot_return_revision(%L,''submitted'')',lr)] LOOP
  IF NOT pg_temp.refused(q) THEN RAISE EXCEPTION 'older return not refused: %',q; END IF; END LOOP;
 IF has_function_privilege('authenticated','perform_return_workflow_transition(uuid,uuid,uuid,text,text,uuid)','execute') OR has_function_privilege('anon','perform_return_workflow_transition(uuid,uuid,uuid,text,text,uuid)','execute') THEN RAISE EXCEPTION 'a signed-in person can approve in another person''s name'; END IF;
 IF perform_return_workflow_transition(lr,NULL,NULL,'approve','Attempt from elsewhere',far)->>'http'<>'403' THEN RAISE EXCEPTION 'the approval service accepted another regulator''s officer'; END IF;
 RAISE NOTICE 'PASS older returns follow the institution and approvals cannot be impersonated';
END $$;
ROLLBACK;
