-- Rollback-only: an application is reached only inside the regulators a member of staff is explicitly authorised for.
-- Officers without responsibilities, with valid, expired and planned ones, and with authority in several regulators;
-- each checked for opening, listing, changing, acting, assigning, money and notices.
BEGIN;
\ir _own_people.sql
CREATE FUNCTION pg_temp.act_as(u uuid) RETURNS void LANGUAGE sql AS $$ SELECT set_config('request.jwt.claim.sub',u::text,true),set_config('request.jwt.claims',jsonb_build_object('sub',u,'role','authenticated')::text,true) $$;
-- what the list rule shows, without the row rules psql bypasses
CREATE FUNCTION pg_temp.listed(u uuid,a uuid) RETURNS boolean LANGUAGE sql AS $$
 SELECT application_read_all(u) OR COALESCE(x.regulator_id::text=ANY(application_read_keys(u)),false) OR COALESCE(x.regulator_id::text||':'||lower(x.data->>'sector_id')=ANY(application_read_keys(u)),false)
  OR ((x.regulator_id IS NULL OR x.applicant_id=u OR COALESCE(x.data->>'sector_id','') !~ '^[0-9a-fA-F-]{36}$' OR application_read_keys(u) IS NULL) AND can_read_application(u,x.id)) FROM applications x WHERE x.id=a $$;
CREATE FUNCTION pg_temp.expect(label text,u uuid,a uuid,want boolean) RETURNS void LANGUAGE plpgsql AS $$
DECLARE j jsonb;
BEGIN
 IF can_read_application(u,a)<>want THEN RAISE EXCEPTION '% - open: expected %',label,want; END IF;
 IF pg_temp.listed(u,a)<>want THEN RAISE EXCEPTION '% - list differs from the rule',label; END IF;
 IF can_mutate_application(u,a) AND NOT want THEN RAISE EXCEPTION '% - may change it',label; END IF;
 IF application_assignee_eligible(u,a) AND NOT want THEN RAISE EXCEPTION '% - offered as assignee',label; END IF;
 IF NOT want THEN
  PERFORM pg_temp.act_as(u);
  j:=perform_workflow_transition(a,NULL,NULL,'approve','Boundary check',u); IF j->>'code'<>'FORBIDDEN' THEN RAISE EXCEPTION '% - workflow action: %',label,j; END IF;
  j:=perform_final_workflow_approval(a,NULL,NULL,'Boundary check',u); IF j->>'code'<>'FORBIDDEN' THEN RAISE EXCEPTION '% - final approval: %',label,j; END IF;
  BEGIN PERFORM get_application_actions(a); RAISE EXCEPTION '% - history opened',label; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  BEGIN PERFORM decision_gate_status(a); RAISE EXCEPTION '% - decision checks opened',label; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  BEGIN UPDATE applications SET review_notes='x' WHERE id=a; RAISE EXCEPTION '% - record changed',label; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  IF EXISTS(SELECT 1 FROM jsonb_array_elements(my_work_queue(100)->'items') i WHERE i->>'id'=a::text) THEN RAISE EXCEPTION '% - in My Work',label; END IF;
  PERFORM pg_temp.act_as('00000000-0000-4000-8000-000000000001');
 END IF;
 RAISE NOTICE 'PASS % - %',label,CASE WHEN want THEN 'opens' ELSE 'refused everywhere' END;
END $$;
DO $$
DECLARE r1 uuid:=pg_temp.own_regulator('Regulator one'); r2 uuid:=pg_temp.own_regulator('Regulator two'); r3 uuid:=pg_temp.own_regulator('Regulator three');
 s1 uuid:=pg_temp.own_sector('Banking',r1); s1b uuid:=pg_temp.own_sector('Insurance',r1); s2 uuid:=pg_temp.own_sector('Leasing',r2); s0 uuid:=pg_temp.own_sector('Shared',NULL);
 off uuid:='00000000-0000-4000-8000-000000000103'; f uuid:=(SELECT id FROM regulatory_functions WHERE key='licensing'); g uuid:=(SELECT id FROM regulatory_functions WHERE key='complaints');
 none1 uuid:=pg_temp.clone_person(off,r1,'none-one'); noreg uuid:=pg_temp.clone_person(off,NULL,'none-unplaced'); val uuid:=pg_temp.clone_person(off,r1,'valid'); ex uuid:=pg_temp.clone_person(off,r1,'expired'); plan uuid:=pg_temp.clone_person(off,r1,'planned');
 multi uuid:=pg_temp.clone_person(off,r1,'multi'); named uuid:=pg_temp.clone_person(off,r1,'named-role'); comp uuid:=pg_temp.clone_person(off,r1,'complaints-elsewhere'); ro uuid:=pg_temp.clone_person('00000000-0000-4000-8000-000000000106',r1,'read-only');
 fin1 uuid:=pg_temp.clone_person('00000000-0000-4000-8000-000000000109',r1,'finance-one'); fin2 uuid:=pg_temp.clone_person('00000000-0000-4000-8000-000000000109',r2,'finance-two'); apr uuid:=pg_temp.clone_person('00000000-0000-4000-8000-000000000105',r1,'approver');
 cust uuid:=pg_temp.clone_person(off,r1,'applicant-one'); cust2 uuid:=pg_temp.clone_person(off,r1,'applicant-two');
 sa uuid:='00000000-0000-4000-8000-000000000001'; a1 uuid:=gen_random_uuid(); a1b uuid:=gen_random_uuid(); a2 uuid:=gen_random_uuid(); a0 uuid:=gen_random_uuid(); ax uuid:=gen_random_uuid(); p uuid; ro_id uuid; j jsonb; n int; perms int;
BEGIN
 -- two external applicants
 DELETE FROM sec_user_roles WHERE user_id IN (cust,cust2); DELETE FROM user_dynamic_roles WHERE user_id IN (cust,cust2); DELETE FROM user_roles WHERE user_id IN (cust,cust2);
 UPDATE profiles SET user_type=(enum_range(NULL::user_type))[1],role='applicant',regulator_id=NULL WHERE id IN (cust,cust2); INSERT INTO user_roles(user_id,role) VALUES(cust,'applicant'),(cust2,'applicant') ON CONFLICT DO NOTHING;
 INSERT INTO applications(id,applicant_id,application_number,license_type,request_kind,status,regulator_id,submitted_at,data) VALUES
  (a1,cust,'T-BND-1','Bank','INITIAL','submitted',r1,now(),jsonb_build_object('sector_id',s1)),
  (a1b,cust,'T-BND-1B','Insurer','INITIAL','submitted',r1,now(),jsonb_build_object('sector_id',s1b)),
  (a2,cust2,'T-BND-2','Lessor','INITIAL','submitted',r2,now(),jsonb_build_object('sector_id',s2)),
  (a0,cust2,'T-BND-0','Trustee','INITIAL','submitted',NULL,now(),jsonb_build_object('sector_id',s0)),
  -- another regulator's application in a sector the officer covers: the sector must not open it
  (ax,cust2,'T-BND-X','Bank','INITIAL','submitted',r2,now(),jsonb_build_object('sector_id',s1));
 INSERT INTO staff_portfolios(user_id,regulator_id,regulatory_function_id,coverage_mode,effective_from,status) VALUES(val,r1,f,'listed',now()-interval '5 days','active') RETURNING id INTO p; INSERT INTO staff_portfolio_scopes(portfolio_id,scope_kind,sector_id,effective_from) VALUES(p,'sector',s1,now()-interval '5 days');
 INSERT INTO staff_portfolios(user_id,regulator_id,regulatory_function_id,coverage_mode,effective_from,effective_to,status) VALUES(ex,r1,f,'listed',now()-interval '9 days',now()-interval '1 day','active') RETURNING id INTO p; INSERT INTO staff_portfolio_scopes(portfolio_id,scope_kind,sector_id,effective_from) VALUES(p,'sector',s1,now()-interval '9 days');
 INSERT INTO staff_portfolios(user_id,regulator_id,regulatory_function_id,coverage_mode,effective_from,status) VALUES(plan,r2,f,'all',now()+interval '5 days','active'),(comp,r2,g,'all',now()-interval '5 days','active');
 FOREACH p IN ARRAY ARRAY[r1,r2] LOOP INSERT INTO staff_portfolios(user_id,regulator_id,regulatory_function_id,coverage_mode,effective_from,status) VALUES(multi,p,f,'all',now()-interval '5 days','active'); END LOOP;

 PERFORM pg_temp.expect('no responsibility, own regulator',none1,a1,true); PERFORM pg_temp.expect('no responsibility, own regulator, any sector',none1,a1b,true);
 PERFORM pg_temp.expect('no responsibility, other regulator',none1,a2,false); PERFORM pg_temp.expect('no responsibility and no regulator recorded',noreg,a1,false);
 PERFORM pg_temp.expect('valid responsibility, own sector',val,a1,true); PERFORM pg_temp.expect('valid responsibility, other sector',val,a1b,false); PERFORM pg_temp.expect('valid responsibility, same sector at another regulator',val,ax,false);
 PERFORM pg_temp.expect('expired responsibility',ex,a1,false); PERFORM pg_temp.expect('expired responsibility, other regulator',ex,a2,false);
 PERFORM pg_temp.expect('responsibility not started yet, own regulator unchanged',plan,a1,true); PERFORM pg_temp.expect('responsibility not started yet, other regulator',plan,a2,false);
 PERFORM pg_temp.expect('responsibilities in two regulators, first',multi,a1,true); PERFORM pg_temp.expect('responsibilities in two regulators, second',multi,a2,true);
 PERFORM pg_temp.expect('complaints authority elsewhere never opens licensing work',comp,a2,false);
 PERFORM pg_temp.expect('regulator unknown, officer',none1,a0,false); PERFORM pg_temp.expect('regulator unknown, two-regulator officer',multi,a0,false); PERFORM pg_temp.expect('regulator unknown, Super Administrator',sa,a0,true);
 PERFORM pg_temp.expect('Super Administrator, any regulator',sa,a2,true);
 PERFORM pg_temp.expect('approver, own regulator',apr,a1,true); PERFORM pg_temp.expect('approver, other regulator',apr,a2,false);
 IF (SELECT assigned_to IS NOT NULL OR review_notes IS NOT NULL OR status<>'submitted' FROM applications WHERE id=a2) THEN RAISE EXCEPTION 'A refused action changed the application'; END IF;

 -- a role limited to named regulators is explicit authority
 INSERT INTO sec_roles(key,name,role_type,role_category,status,is_system,created_by) VALUES('t_named_'||left(r1::text,8),'Named regulators','internal','custom','active',false,sa) RETURNING id INTO ro_id;
 INSERT INTO sec_role_scopes(role_id,module_id,scope_type_id,created_by) VALUES(ro_id,(SELECT id FROM sec_modules WHERE key='application_management'),(SELECT id FROM sec_scope_types WHERE key='regulator'),sa) RETURNING id INTO p;
 INSERT INTO sec_role_scope_values(role_scope_id,value_kind,value_id) VALUES(p,'regulator',r2);
 INSERT INTO sec_user_roles(user_id,role_id,status,assigned_by) VALUES(named,ro_id,'active',sa);
 PERFORM pg_temp.expect('role naming the second regulator',named,a2,true); PERFORM pg_temp.expect('role naming the second regulator, own regulator kept',named,a1,true);
 INSERT INTO applications(id,applicant_id,application_number,license_type,request_kind,status,regulator_id,data) VALUES(gen_random_uuid(),cust2,'T-BND-3','Bank','INITIAL','submitted',r3,'{}') RETURNING id INTO p;
 PERFORM pg_temp.expect('role naming the second regulator, a third stays closed',named,p,false); PERFORM pg_temp.expect('responsibilities in two regulators, a third stays closed',multi,p,false);

 -- wider regulators never add a permission: a read-only officer authorised in both may open, not change or be assigned
 INSERT INTO sec_user_roles(user_id,role_id,status,assigned_by) VALUES(ro,ro_id,'active',sa);
 PERFORM pg_temp.expect('read-only with two regulators',ro,a2,true);
 IF can_mutate_application(ro,a2) OR application_assignee_eligible(ro,a2) OR has_permission(ro,'application_management','edit') OR has_permission(ro,'application_management','workflow_action') THEN RAISE EXCEPTION 'Regulator authority added a permission'; END IF;
 RAISE NOTICE 'PASS more regulators never add a permission';

 -- applicants
 IF NOT can_read_application(cust,a1) OR can_read_application(cust,a2) OR NOT can_read_application(cust2,a0) THEN RAISE EXCEPTION 'Applicant access changed'; END IF;
 RAISE NOTICE 'PASS applicants open their own applications only, whatever the regulator';

 -- finance: own regulator's money only
 INSERT INTO payments(user_id,application_id,amount,currency,status) VALUES(cust,a1,10,'XCD','pending_verification') RETURNING id INTO p;
 IF NOT payment_finance_can_read(fin1,p) OR payment_finance_can_read(fin2,p) OR NOT fee_can_view_application_finance(fin1,a1) OR fee_can_view_application_finance(fin2,a1) THEN RAISE EXCEPTION 'Finance access'; END IF;
 PERFORM pg_temp.act_as(fin2); IF payment_finance_decide(p,'verify')->>'code'<>'FORBIDDEN' THEN RAISE EXCEPTION 'Other regulator verified a payment'; END IF;
 PERFORM pg_temp.act_as(fin1); j:=payment_finance_decide(p,'verify'); IF j->>'code'='FORBIDDEN' THEN RAISE EXCEPTION 'Authorised Finance refused: %',j; END IF;
 RAISE NOTICE 'PASS Finance sees and decides payments of its own regulator only';

 -- notices: an officer cannot send one about an application they cannot open
 PERFORM pg_temp.act_as(none1);
 PERFORM pg_temp.act_as(sa);
 INSERT INTO sec_roles(key,name,role_type,role_category,status,is_system,created_by) VALUES('t_notify_'||left(r1::text,8),'May notify','internal','custom','active',false,sa) RETURNING id INTO ro_id;
 INSERT INTO sec_role_permissions(role_id,permission_id,created_by) SELECT ro_id,q.id,sa FROM sec_permissions q JOIN sec_modules m ON m.id=q.module_id WHERE m.key='workflow_management' AND q.key='workflow_action';
 INSERT INTO sec_user_roles(user_id,role_id,status,assigned_by) VALUES(none1,ro_id,'active',sa);
 PERFORM pg_temp.act_as(none1);
 SELECT count(*) INTO n FROM notifications;
 BEGIN PERFORM workflow_notification_emit('application',a2,'Notice','Text'); RAISE EXCEPTION 'Notice sent about another regulator''s application'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 IF (SELECT count(*) FROM notifications)<>n THEN RAISE EXCEPTION 'Notice stored'; END IF;
 PERFORM workflow_notification_emit('application',a1,'Notice','Text');
 RAISE NOTICE 'PASS notices follow the same rule';
END $$;
ROLLBACK;
