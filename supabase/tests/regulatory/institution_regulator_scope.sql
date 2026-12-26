-- Rollback-only: institutions and licences follow the member of staff's regulators; "view all institutions" opens the
-- record and nothing else; institution users and applicants reach only their own licences. Row rules on the live
-- connection are covered by .lovable/reviews/staff-sectors/institution-access.txt.
BEGIN;
\ir _own_people.sql
CREATE FUNCTION pg_temp.act_as(u uuid) RETURNS void LANGUAGE sql AS $$ SELECT set_config('request.jwt.claim.sub',u::text,true),set_config('request.jwt.claims',jsonb_build_object('sub',u,'role','authenticated')::text,true) $$;
CREATE FUNCTION pg_temp.refused(label text,q text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE n int;
BEGIN
 BEGIN EXECUTE q; GET DIAGNOSTICS n=ROW_COUNT; EXCEPTION WHEN insufficient_privilege THEN RETURN; END;
 RAISE EXCEPTION '% - was allowed (% rows)',label,n;
END $$;
-- what the list rules show, without the row rules psql bypasses
CREATE FUNCTION pg_temp.lists(u uuid,e uuid) RETURNS boolean LANGUAGE sql AS $$ SELECT licensee_read_all(u) OR e=ANY(licensee_read_ids(u)) OR can_read_licensee(u,e) $$;
CREATE FUNCTION pg_temp.lists_licence(u uuid,l uuid) RETURNS boolean LANGUAGE sql AS $$ SELECT license_read_all(u) OR l=ANY(license_read_ids(u)) OR can_read_license(u,l) $$;
DO $$
DECLARE r1 uuid:=pg_temp.own_regulator('Regulator one'); r2 uuid:=pg_temp.own_regulator('Regulator two'); s1 uuid:=pg_temp.own_sector('Banking',r1); s2 uuid:=pg_temp.own_sector('Leasing',r2); s0 uuid:=pg_temp.own_sector('Shared',NULL);
 off uuid:='00000000-0000-4000-8000-000000000103'; rd uuid:='00000000-0000-4000-8000-000000000106';
 general uuid:=pg_temp.clone_person(rd,r1,'general'); two uuid:=pg_temp.clone_person(rd,r1,'both'); unplaced uuid:=pg_temp.clone_person(rd,NULL,'unplaced'); explicit uuid:=pg_temp.clone_person(off,r1,'explicit'); own2 uuid:=pg_temp.clone_person(off,r2,'own-two');
 aml uuid:=pg_temp.clone_person(rd,r1,'aml-reader'); inst uuid:=pg_temp.clone_person(rd,NULL,'institution-user'); sa uuid:='00000000-0000-4000-8000-000000000001';
 e1 uuid; e2 uuid; e0 uuid; l1 uuid; l2 uuid; l0 uuid; n int; j jsonb; w uuid; role_l uuid;
BEGIN
 INSERT INTO licensees(name,sector_id,status) VALUES('T One Ltd',s1,'active') RETURNING id INTO e1; INSERT INTO licensees(name,sector_id,status) VALUES('T Two Ltd',s2,'active') RETURNING id INTO e2; INSERT INTO licensees(name,sector_id,status) VALUES('T None Ltd',s0,'active') RETURNING id INTO e0;
 INSERT INTO licenses(holder_id,license_type,sector_id,regulator_id,license_number) VALUES(e1,'Bank',s1,r1,'T-L1') RETURNING id INTO l1; INSERT INTO licenses(holder_id,license_type,sector_id,regulator_id,license_number) VALUES(e2,'Lessor',s2,r2,'T-L2') RETURNING id INTO l2;
 INSERT INTO entity_licenses(entity_id,license_id,is_primary,effective_from) VALUES(e1,l1,true,now()),(e2,l2,true,now());
 INSERT INTO license_conditions(license_id,description,category) VALUES(l2,'Quarterly capital report','general');
 INSERT INTO staff_portfolios(user_id,regulator_id,coverage_mode,effective_from,status) VALUES(two,r2,'all',now()-interval '2 days','active');
 INSERT INTO sec_user_roles(user_id,role_id,status,assigned_by) SELECT aml,rp.role_id,'active',sa FROM sec_role_permissions rp JOIN sec_permissions p ON p.id=rp.permission_id JOIN sec_modules m ON m.id=p.module_id WHERE m.key='aml_supervision' AND p.key='view' LIMIT 1;
 -- an institution user of institution one, holding the ordinary institution role
 DELETE FROM sec_user_roles WHERE user_id=inst; DELETE FROM user_dynamic_roles WHERE user_id=inst; DELETE FROM user_roles WHERE user_id=inst; INSERT INTO user_roles(user_id,role) VALUES(inst,'licensee_primary');
 UPDATE profiles SET user_type=(enum_range(NULL::user_type))[1],role='licensee_primary',regulator_id=NULL,licensee_id=e1 WHERE id=inst; SELECT id INTO role_l FROM sec_roles WHERE name='Licensee Primary User'; INSERT INTO sec_user_roles(user_id,role_id,status,assigned_by) VALUES(inst,role_l,'active',sa);

 IF NOT has_permission(explicit,'licensee_management','view_all_entities') OR has_permission(general,'licensee_management','view_all_entities') THEN RAISE EXCEPTION 'test people do not hold the expected rights'; END IF;

 FOR w,j IN SELECT * FROM (VALUES
   (general,'{"T One Ltd":true,"T Two Ltd":false,"T None Ltd":false}'::jsonb),(two,'{"T One Ltd":true,"T Two Ltd":true,"T None Ltd":false}'),(unplaced,'{"T One Ltd":false,"T Two Ltd":false,"T None Ltd":false}'),
   (explicit,'{"T One Ltd":true,"T Two Ltd":true,"T None Ltd":true}'),(aml,'{"T One Ltd":true,"T Two Ltd":true,"T None Ltd":true}'),(sa,'{"T One Ltd":true,"T Two Ltd":true,"T None Ltd":true}'),(inst,'{"T One Ltd":true,"T Two Ltd":false,"T None Ltd":false}')) v(u,x) LOOP
  PERFORM pg_temp.act_as(w);
  SELECT count(*) INTO n FROM jsonb_each_text(j) t JOIN licensees l ON l.name=t.key WHERE t.value::boolean<>pg_temp.lists(w,l.id);
  IF n<>0 THEN RAISE EXCEPTION 'institution list wrong for %',(SELECT full_name FROM profiles WHERE id=w); END IF;
  SELECT count(*) INTO n FROM (VALUES(l1,'T One Ltd'),(l2,'T Two Ltd')) v(id,nm) WHERE (j->>nm)::boolean<>pg_temp.lists_licence(w,v.id);
  IF n<>0 THEN RAISE EXCEPTION 'licence list wrong for %',(SELECT full_name FROM profiles WHERE id=w); END IF;
  IF can_read_licensee(w,e2)<>(j->>'T Two Ltd')::boolean OR can_read_licensee(w,e0)<>(j->>'T None Ltd')::boolean THEN RAISE EXCEPTION 'open differs from list for %',w; END IF;
 END LOOP;
 RAISE NOTICE 'PASS lists and direct opening: general, two regulators, unplaced, explicit, AML reader, Super Administrator, institution user';

 -- the explicit right opens the record and no further
 PERFORM pg_temp.act_as(explicit);
 IF license_scope_open(explicit,'case') OR l2=ANY(license_scope_ids(explicit)) OR license_case_in_scope(explicit,l2) THEN RAISE EXCEPTION 'explicit right opened licence case files'; END IF;
 IF can_mutate_licensee(explicit,e2) OR can_mutate_license(explicit,l2) THEN RAISE EXCEPTION 'explicit right may change records'; END IF;
 PERFORM pg_temp.refused('institution change',format('UPDATE licensees SET name=''x'' WHERE id=%L',e2)); PERFORM pg_temp.refused('licence change',format('UPDATE licenses SET status=''suspended'' WHERE id=%L',l2));
 PERFORM pg_temp.refused('licence case',format('SELECT license_case(%L,''internal'')',l2)); PERFORM pg_temp.refused('suspension',format('SELECT license_lifecycle_action(%L,''BEGIN_SUSPENSION'',''{}'',''Boundary check only'')',l2));
 PERFORM pg_temp.refused('condition',format('SELECT license_condition_create(%L,''general'',''Boundary check'',NULL,NULL,NULL,NULL)',l2)); PERFORM pg_temp.refused('publication policy',format('SELECT entity_set_publication_policy(%L,(SELECT key FROM registry_publication_policies WHERE is_active LIMIT 1),''x'')',e2));
 IF license_fee_ledger(l2) IS NOT NULL THEN RAISE EXCEPTION 'explicit right opened the fee ledger'; END IF;
 IF (entity360_section(e2,'documents')->>'allowed')::boolean OR NOT (entity360_section(e2,'identity')->>'allowed')::boolean THEN RAISE EXCEPTION 'profile sections wrong'; END IF;
 PERFORM pg_temp.act_as(own2); IF license_case(l2,'internal') IS NULL OR NOT can_mutate_licensee(own2,e2) OR can_mutate_licensee(own2,e1) THEN RAISE EXCEPTION 'own regulator access changed'; END IF;
 RAISE NOTICE 'PASS explicit right: record only; case, fees, documents, changes and actions refused; own regulator unchanged';

 PERFORM pg_temp.act_as(inst);
 IF license_scope_open(inst,'record') OR l2=ANY(license_scope_ids(inst)) OR NOT l1=ANY(license_scope_ids(inst)) THEN RAISE EXCEPTION 'institution user reads another licence'; END IF;
 PERFORM pg_temp.refused('institution user, other licence case',format('SELECT license_case(%L,''external'')',l2));
 IF license_case(l1,'external') IS NULL THEN RAISE EXCEPTION 'institution user lost its own licence'; END IF;
 IF has_function_privilege('authenticated','entity_attach_license(uuid,uuid,boolean,text)','execute') OR has_function_privilege('authenticated','entity_create_local(text,jsonb,uuid,text,text,uuid)','execute') OR has_function_privilege('authenticated','entity_resolution_finalise(uuid,text,uuid,uuid,uuid,text)','execute') THEN RAISE EXCEPTION 'internal routines are callable'; END IF;
 RAISE NOTICE 'PASS institution user: own licence only, no staff records written';

 -- Finance: named only for payments it may verify, and never the application itself
 DECLARE fin1 uuid:=pg_temp.clone_person('00000000-0000-4000-8000-000000000109',r1,'finance-one'); fin2 uuid:=pg_temp.clone_person('00000000-0000-4000-8000-000000000109',r2,'finance-two'); ap uuid:=gen_random_uuid(); pay uuid:=gen_random_uuid(); who text;
 BEGIN
  PERFORM pg_temp.act_as(sa); INSERT INTO applications(id,applicant_id,entity_id,application_number,license_type,request_kind,status,regulator_id,submitted_at,data) VALUES(ap,inst,e1,'T-PAY-1','Bank','INITIAL','submitted',r1,now(),jsonb_build_object('sector_id',s1));
  INSERT INTO payments(id,application_id,user_id,amount,currency,status,payment_method) VALUES(pay,ap,inst,100,'XCD','pending_verification','bank_transfer');
  PERFORM pg_temp.act_as(fin1); SELECT application_number||'/'||license_type||'/'||applicant_name INTO who FROM payment_application_labels(ARRAY[pay]); IF who IS DISTINCT FROM 'T-PAY-1/Bank/institution-user' THEN RAISE EXCEPTION 'Finance label: %',who; END IF;
  IF can_read_application(fin1,ap) THEN RAISE EXCEPTION 'Finance opened the application'; END IF;
  FOREACH w IN ARRAY ARRAY[fin2,general,explicit,inst] LOOP PERFORM pg_temp.act_as(w); IF EXISTS(SELECT 1 FROM payment_application_labels(ARRAY[pay])) THEN RAISE EXCEPTION 'label shown to someone who may not verify'; END IF; END LOOP;
  RAISE NOTICE 'PASS Finance: number, type and name only for payments it may verify';
 END;
END $$;
ROLLBACK;
