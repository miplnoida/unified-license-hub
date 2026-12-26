-- Rollback-only: licence files and actions follow the officer's licensing responsibilities, and a reassessment replaces the
-- person's finished Fit & Proper case.
BEGIN;
\ir _own_people.sql
CREATE FUNCTION pg_temp.act_as(u uuid) RETURNS void LANGUAGE sql AS $$ SELECT set_config('request.jwt.claim.sub',u::text,true),set_config('request.jwt.claims',jsonb_build_object('sub',u,'role','authenticated')::text,true) $$;
CREATE FUNCTION pg_temp.refused(q text) RETURNS boolean LANGUAGE plpgsql AS $$ BEGIN EXECUTE q; RETURN false; EXCEPTION WHEN insufficient_privilege THEN RETURN true; END $$;
DO $$
DECLARE r1 uuid:=pg_temp.own_regulator('Regulator one'); s1 uuid:=pg_temp.own_sector('Banking',r1); s2 uuid:=pg_temp.own_sector('Insurance',r1); sa uuid:='00000000-0000-4000-8000-000000000001'; src uuid;
 never uuid; bank uuid; ended uuid; l1 uuid; l2 uuid; fn uuid; p uuid; u uuid;
BEGIN
 SELECT id INTO src FROM profiles WHERE email='officer-101@qa.olras.invalid'; IF src IS NULL THEN RAISE EXCEPTION 'load db/snapshots/09 first'; END IF;
 SELECT id INTO fn FROM regulatory_functions WHERE module_key='license_management';
 never:=pg_temp.clone_person(src,r1,'licence-never'); bank:=pg_temp.clone_person(src,r1,'licence-banking'); ended:=pg_temp.clone_person(src,r1,'licence-ended');
 PERFORM pg_temp.act_as(sa);
 INSERT INTO licenses(license_number,license_type,status,holder_id,sector_id,regulator_id,valid_from,valid_until) VALUES('T-L1','Bank','active',gen_random_uuid(),s1,r1,now(),now()+interval '1 year') RETURNING id INTO l1;
 INSERT INTO licenses(license_number,license_type,status,holder_id,sector_id,regulator_id,valid_from,valid_until) VALUES('T-L2','Insurer','active',gen_random_uuid(),s2,r1,now(),now()+interval '1 year') RETURNING id INTO l2;
 INSERT INTO staff_portfolios(user_id,regulator_id,regulatory_function_id,status,effective_from,coverage_mode) VALUES(bank,r1,fn,'active',now()-interval '2 days','listed') RETURNING id INTO p;
 INSERT INTO staff_portfolio_scopes(portfolio_id,scope_kind,sector_id) VALUES(p,'sector',s1);
 INSERT INTO staff_portfolios(user_id,regulator_id,regulatory_function_id,status,effective_from,effective_to,coverage_mode) VALUES(ended,r1,fn,'active',now()-interval '2 days',now()-interval '1 day','all');
 IF NOT license_case_in_scope(never,l1) OR NOT license_case_in_scope(never,l2) OR NOT license_scope_ids(never) @> ARRAY[l1,l2] THEN RAISE EXCEPTION 'an officer without a recorded responsibility lost licences'; END IF;
 IF NOT license_case_in_scope(bank,l1) OR license_case_in_scope(bank,l2) OR NOT l1=ANY(license_scope_ids(bank)) OR l2=ANY(license_scope_ids(bank)) THEN RAISE EXCEPTION 'a Banking responsibility must open Banking licences only'; END IF;
 IF license_case_in_scope(ended,l1) OR license_scope_ids(ended) && ARRAY[l1,l2] THEN RAISE EXCEPTION 'an ended responsibility still opens licences'; END IF;
 PERFORM pg_temp.act_as(bank); IF NOT pg_temp.refused(format('SELECT license_lifecycle_step(%L,''START_RENEWAL'',''{}'',''Attempt'')',l2)) OR pg_temp.refused(format('SELECT license_lifecycle_step(%L,''START_RENEWAL'',''{}'',''Attempt'')',l1)) THEN RAISE EXCEPTION 'renewal must follow the sector responsibility'; END IF;
 PERFORM pg_temp.act_as(ended); IF NOT pg_temp.refused(format('SELECT license_lifecycle_step(%L,''START_RENEWAL'',''{}'',''Attempt'')',l1)) THEN RAISE EXCEPTION 'renewal after the responsibility ended'; END IF;
 RAISE NOTICE 'PASS licence files and actions follow licensing responsibilities';
END $$;
DO $$
DECLARE ofc uuid; ind uuid; ap uuid; ref text; a1 uuid; a2 uuid; c uuid; n int;
BEGIN
 SELECT id INTO ofc FROM profiles WHERE email='fitproper-110@qa.olras.invalid'; SELECT a.id,a.application_number INTO ap,ref FROM applications a WHERE a.application_number='APP-2026-000007' AND a.status NOT IN ('approved','rejected','withdrawn');
 IF ofc IS NULL OR ap IS NULL THEN RAISE NOTICE 'SKIPPED reassessment: needs an open practice application'; RETURN; END IF;
 PERFORM pg_temp.act_as('00000000-0000-4000-8000-000000000001');
 INSERT INTO fp_individuals(full_name,status) VALUES('Reassessed Person '||left(gen_random_uuid()::text,6),'active') RETURNING id INTO ind;
 a1:=(fp_assessment_initiate_for_application(ind,ref)->>'id')::uuid; SELECT count(*) INTO n FROM application_fp_links WHERE assessment_id=a1 AND is_required; IF n<>1 THEN RAISE EXCEPTION 'first case must be required'; END IF;
  UPDATE fp_assessments SET status='submitted' WHERE id=a1; INSERT INTO fp_screening_runs(assessment_id,individual_id,run_type,status,total_checks,total_hits) VALUES(a1,ind,'manual','completed',1,0);
 PERFORM fp_determination_record(a1,ind,'deferred','More information is needed from this person.');
 a2:=(fp_assessment_initiate_for_application(ind,ref)->>'id')::uuid;
 IF EXISTS(SELECT 1 FROM application_fp_links WHERE assessment_id=a1 AND is_required) OR NOT EXISTS(SELECT 1 FROM application_fp_links WHERE assessment_id=a2 AND is_required) THEN RAISE EXCEPTION 'the new case must replace the finished one'; END IF;
 IF application_fp_readiness(ap)->>'state'<>'REQUIRED_AND_INCOMPLETE' THEN RAISE EXCEPTION 'approval must wait for the new case'; END IF;
 RAISE NOTICE 'PASS a reassessment replaces the finished case and still blocks until decided';
END $$;
ROLLBACK;
