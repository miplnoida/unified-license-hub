-- Isolated, rollback-only regression fixtures. No auth users are created.
BEGIN;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
DO $test$
DECLARE u uuid:='00000000-0000-4000-8000-000000000011'; home uuid; crossreg uuid; sector1 uuid; sector2 uuid; e1 uuid; e2 uuid; portfolio uuid; roleid uuid; thread uuid; fn uuid; section_name text;
BEGIN
 SELECT regulator_id INTO home FROM profiles WHERE id=u;
 SELECT id INTO crossreg FROM regulators WHERE id<>home ORDER BY id LIMIT 1;
 SELECT id INTO sector1 FROM sectors WHERE regulator_id=home ORDER BY id LIMIT 1;
 SELECT id INTO sector2 FROM sectors WHERE regulator_id=crossreg ORDER BY id LIMIT 1;
 IF home IS NULL OR crossreg IS NULL OR sector1 IS NULL OR sector2 IS NULL THEN RAISE EXCEPTION 'required isolated regulator and sector fixtures missing'; END IF;
 INSERT INTO licensees(name,sector_id) VALUES('Roseau Assurance Ltd',sector1) RETURNING id INTO e1;
 INSERT INTO licensees(name,sector_id) VALUES('Victoria Assurance Ltd',sector2) RETURNING id INTO e2;
 INSERT INTO sec_roles(key,name,status) VALUES('scope_support_'||left(gen_random_uuid()::text,8),'Scope support verification','active') RETURNING id INTO roleid;
 INSERT INTO sec_role_permissions(role_id,permission_id) SELECT roleid,p.id FROM sec_permissions p JOIN sec_modules m ON m.id=p.module_id WHERE m.key IN ('prudential_supervision','returns_management','complaint_management','correspondence_management','operational_resilience','regulatory_requests','entity_structure','coordination','document_management','licensee_management') AND p.key='view';
 INSERT INTO sec_user_roles(user_id,role_id,status,assigned_by) VALUES(u,roleid,'active','00000000-0000-4000-8000-000000000001');
 SELECT id INTO fn FROM regulatory_functions WHERE key='licensing';
 INSERT INTO staff_portfolios(user_id,regulator_id,regulatory_function_id,status,effective_from,coverage_mode) VALUES(u,crossreg,fn,'active',now()-interval '1 day','all') RETURNING id INTO portfolio;
 IF NOT has_permission(u,'prudential_supervision','view') OR NOT has_permission(u,'returns_management','view') THEN RAISE EXCEPTION 'fixture lacks required positive module rights'; END IF;
 IF NOT module_entity_in_scope(u,e1,ARRAY['returns_management']) THEN RAISE EXCEPTION 'legitimate home returns record lost'; END IF;
 IF e360_section_in_scope(u,e2,'returns') THEN RAISE EXCEPTION 'licensing opened another regulators return section'; END IF;
 IF e360_section_in_scope(u,e2,'prudential') THEN RAISE EXCEPTION 'licensing opened another regulators supervision section'; END IF;
 FOR section_name IN SELECT unnest(ARRAY['resilience','regulatory_requests','correspondence','documents']) LOOP
 IF NOT e360_section_allowed(u,section_name) THEN RAISE EXCEPTION 'positive fixture lacks section right: %',section_name; END IF;
 IF NOT e360_section_in_scope(u,e1,section_name) THEN RAISE EXCEPTION 'mapped home section lost: %',section_name; END IF;
 IF e360_section_in_scope(u,e2,section_name) THEN RAISE EXCEPTION 'licensing opened unrelated section: %',section_name; END IF;
 END LOOP;
 IF supervisory_plan_scope_permits(u,'{}'::uuid[],crossreg,'PRUDENTIAL') THEN RAISE EXCEPTION 'licensing opened other regulator empty supervision plan'; END IF;
 IF NOT supervisory_plan_scope_permits(u,'{}'::uuid[],home,'PRUDENTIAL') THEN RAISE EXCEPTION 'home supervision plan lost'; END IF;
 IF supervisory_plan_scope_permits(u,ARRAY[e2],crossreg,'AML_CFT') IS DISTINCT FROM supervisory_plan_scope_permits(u,ARRAY[e2],crossreg) THEN RAISE EXCEPTION 'AML plan behaviour changed'; END IF;
 INSERT INTO correspondence_threads(subject,sender_name,sender_email,regulator_id,created_by) VALUES('Licensing scope verification','Victoria Office','scope-verification@qa.olras.invalid',crossreg,'00000000-0000-4000-8000-000000000001') RETURNING id INTO thread;
 IF correspondence_staff_in_scope(u,thread,false) THEN RAISE EXCEPTION 'licensing opened unrelated conversation'; END IF;
 IF thread=ANY(correspondence_staff_thread_ids(u)) THEN RAISE EXCEPTION 'conversation list bypasses function scope'; END IF;
 IF correspondence_record_in_scope(u,NULL,NULL,e2,crossreg) THEN RAISE EXCEPTION 'conversation creation borrows licensing institution reach'; END IF;
 IF NOT correspondence_record_in_scope(u,NULL,NULL,e1,home) THEN RAISE EXCEPTION 'home conversation reach lost'; END IF;
 IF has_function_privilege('authenticated','public.correspondence_record_in_scope(uuid,text,uuid,uuid,uuid)','execute') OR has_function_privilege('anon','public.correspondence_record_in_scope(uuid,text,uuid,uuid,uuid)','execute') THEN RAISE EXCEPTION 'private conversation helper exposed'; END IF;
 RAISE NOTICE 'PASS supporting scope: positive home access, negative institution sections, domain-aware plans, AML equivalence, conversation read/list/create, private helpers';
END $test$;
ROLLBACK;
