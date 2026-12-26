-- Rollback-only tests: open work is never left without someone able to open and reassign it, on every route that
-- removes, ends, shortens or narrows a responsibility; and an officer is placed in a sector that has no regulator
-- only when their own organisation is unambiguous and permitted.
-- Needs the invented staff of db/snapshots/09-staff-sector-journeys.sql.
BEGIN;
\ir _own_people.sql
CREATE FUNCTION pg_temp.tok(u uuid,r uuid) RETURNS jsonb LANGUAGE sql AS $$SELECT COALESCE(jsonb_agg(jsonb_build_object('id',id,'updated_at',updated_at) ORDER BY id),'[]') FROM public.staff_portfolios WHERE user_id=u AND regulator_id=r$$;
CREATE FUNCTION pg_temp.refused(q text,pat text,label text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
 BEGIN EXECUTE q; EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE pat THEN RAISE NOTICE 'PASS refused - %: %',label,left(SQLERRM,170); RETURN; END IF; RAISE EXCEPTION '% - wrong refusal: %',label,SQLERRM; END;
 RAISE EXCEPTION '% - was accepted',label;
END $$;
DO $$
DECLARE r uuid:=pg_temp.own_regulator('Test regulator'); r2 uuid:=pg_temp.own_regulator('Other test regulator');
 u uuid:=pg_temp.clone_person('00000000-0000-4000-8000-000000000101',r,'officer-a'); c uuid:=pg_temp.clone_person('00000000-0000-4000-8000-000000000103',r,'officer-c'); sup uuid:=pg_temp.clone_person('00000000-0000-4000-8000-000000000104',r,'supervisor');
 ro uuid:=pg_temp.clone_person('00000000-0000-4000-8000-000000000106',r,'read-only'); b2 uuid:=pg_temp.clone_person('00000000-0000-4000-8000-000000000102',r,'officer-b'); oth uuid:=pg_temp.clone_person('00000000-0000-4000-8000-000000000107',r2,'other-regulator'); adm uuid:=pg_temp.clone_person('00000000-0000-4000-8000-000000000108',r,'structure');
 f uuid:=(SELECT id FROM regulatory_functions WHERE key='licensing'); g uuid:=(SELECT id FROM regulatory_functions WHERE key='complaints');
 bank uuid:=pg_temp.own_sector('Banking',r); ins uuid:=pg_temp.own_sector('Insurance',r); pen uuid:=gen_random_uuid();
 o uuid; app uuid:=gen_random_uuid(); pid uuid; prev jsonb; before jsonb; upd timestamptz; n int; j jsonb;
BEGIN
  SET CONSTRAINTS ALL IMMEDIATE;
 PERFORM staff_sector_responsibilities_change(u,bank,ARRAY[f],false,NULL,NULL,NULL,NULL,pg_temp.tok(u,r));
 PERFORM staff_sector_responsibilities_change(u,ins,ARRAY[f],false,NULL,NULL,NULL,NULL,pg_temp.tok(u,r));
 -- everybody else able to assign applications covers Insurance only
 FOR o IN SELECT id FROM profiles p WHERE p.id<>u AND regulatory_staff_identity_ok(p.id) AND NOT is_super_admin(p.id) AND has_permission(p.id,'application_management','edit') AND r=ANY(sec_user_regulators(p.id)) LOOP
  PERFORM staff_sector_responsibilities_change(o,ins,ARRAY[f],false,NULL,NULL,NULL,NULL,pg_temp.tok(o,r));
 END LOOP;
 INSERT INTO applications(id,applicant_id,application_number,license_type,request_kind,status,regulator_id,assigned_to,data)
  VALUES(app,'00000000-0000-4000-8000-000000000001','APP-SAFEGUARD-1','Commercial Bank','INITIAL','submitted',r,u,jsonb_build_object('sector_id',bank));
 UPDATE staff_portfolios SET effective_from=now()-interval '2 days' WHERE regulatory_function_id=f AND regulator_id=r; UPDATE staff_portfolio_scopes s SET effective_from=now()-interval '2 days' FROM staff_portfolios p WHERE p.id=s.portfolio_id AND p.regulatory_function_id=f AND p.regulator_id=r;
 SELECT id INTO pid FROM staff_portfolios WHERE user_id=u AND regulatory_function_id=f AND status='active';
 before:=(SELECT to_jsonb(a) FROM applications a WHERE a.id=app);

 prev:=staff_responsibility_removal_preview(u,bank,'{}',NULL);
 IF NOT (prev->>'blocked')::boolean OR prev->'items'->0->>'reference'<>'APP-SAFEGUARD-1' THEN RAISE EXCEPTION 'Preview: %',prev; END IF;
 IF (SELECT count(*) FROM staff_portfolio_scopes WHERE portfolio_id=pid AND ended_at IS NULL)<>2 THEN RAISE EXCEPTION 'Preview changed the responsibility'; END IF;
 RAISE NOTICE 'PASS preview names the work, says nobody is left, and changes nothing';

 PERFORM pg_temp.refused(format('SELECT staff_sector_responsibilities_change(%L,%L,''{}'',true,NULL,NULL,NULL,NULL,%L)',u,bank,pg_temp.tok(u,r)),'OPEN_WORK_WITHOUT_OWNER%','route 1 sector removal');
 PERFORM pg_temp.refused(format('SELECT staff_portfolio_scope_remove((SELECT id FROM staff_portfolio_scopes WHERE portfolio_id=%L AND sector_id=%L AND ended_at IS NULL))',pid,bank),'OPEN_WORK_WITHOUT_OWNER%','route 1b coverage line removal');
 PERFORM pg_temp.refused(format('SELECT staff_portfolio_end(%L,now())',pid),'OPEN_WORK_WITHOUT_OWNER%','route 2 whole responsibility ended');
 PERFORM pg_temp.refused(format('SELECT staff_portfolio_upsert(%L,%L,%L,NULL,now()-interval ''1 day'',NULL,''inactive'',NULL,%L)',u,r,f,pid),'OPEN_WORK_WITHOUT_OWNER%','route 2b made inactive');
 SELECT updated_at INTO upd FROM staff_portfolios WHERE id=pid;
 PERFORM pg_temp.refused(format('SELECT staff_portfolio_replace(%L,%L,%L,false,NULL,%L,NULL,NULL)',pid,upd,jsonb_build_array(jsonb_build_object('scope_kind','sector','sector_id',bank),jsonb_build_object('scope_kind','sector','sector_id',ins)),now()+interval '10 days'),'OPEN_WORK_WITHOUT_OWNER%','route 3 end date added');
 PERFORM pg_temp.refused(format('SELECT staff_portfolio_replace(%L,%L,%L,false,NULL,NULL,NULL,NULL)',pid,upd,jsonb_build_array(jsonb_build_object('scope_kind','sector','sector_id',ins))),'OPEN_WORK_WITHOUT_OWNER%','route 4 narrowed to Insurance');
 PERFORM pg_temp.refused(format('SELECT staff_responsibilities_batch_save(%L,%L,false)',u,jsonb_build_array(jsonb_build_object('regulatory_function_id',f,'regulator_id',r,'applies_to','sector','values',jsonb_build_array(ins),'mode','update','expected_updated_at',upd))),'OPEN_WORK_WITHOUT_OWNER%','route 4b narrowed in the batch editor');
 PERFORM pg_temp.refused(format('UPDATE staff_portfolio_scopes SET effective_to=now()+interval ''3 days'' WHERE portfolio_id=%L AND sector_id=%L',pid,bank),'OPEN_WORK_WITHOUT_OWNER%','route 3b one sector given an end date');
 PERFORM pg_temp.refused(format('DELETE FROM staff_portfolio_scopes WHERE portfolio_id=%L AND sector_id=%L',pid,bank),'OPEN_WORK_WITHOUT_OWNER%','direct deletion');
 -- all-sector coverage narrowed
 PERFORM staff_portfolio_replace(pid,upd,'[]',true,NULL,NULL,NULL,NULL);
 PERFORM pg_temp.refused(format('SELECT staff_portfolio_replace(%L,%L,%L,false,NULL,NULL,NULL,NULL)',pid,(SELECT updated_at FROM staff_portfolios WHERE id=pid),jsonb_build_array(jsonb_build_object('scope_kind','sector','sector_id',ins))),'OPEN_WORK_WITHOUT_OWNER%','route 4c all sectors narrowed to one');
 PERFORM staff_portfolio_replace(pid,(SELECT updated_at FROM staff_portfolios WHERE id=pid),jsonb_build_array(jsonb_build_object('scope_kind','sector','sector_id',bank),jsonb_build_object('scope_kind','sector','sector_id',ins)),false,NULL,NULL,NULL,NULL);
 RAISE NOTICE 'PASS widening and equal coverage stay allowed';
 -- a sector without open work, and an unrelated note change, are not blocked
 PERFORM staff_sector_responsibilities_change(u,ins,'{}',true,NULL,NULL,NULL,NULL,pg_temp.tok(u,r));
 RAISE NOTICE 'PASS a sector with no open work can be removed';
 IF NOT (SELECT is_super_admin('00000000-0000-4000-8000-000000000001')) THEN RAISE EXCEPTION 'fixture'; END IF;
 RAISE NOTICE 'PASS the Super Administrator was active throughout and was never counted as cover';

 -- an officer who may see but not assign (read only) is not cover
 PERFORM staff_sector_responsibilities_change(ro,bank,ARRAY[f],false,NULL,NULL,NULL,NULL,pg_temp.tok(ro,r));
 PERFORM pg_temp.refused(format('SELECT staff_sector_responsibilities_change(%L,%L,''{}'',true,NULL,NULL,NULL,NULL,%L)',u,bank,pg_temp.tok(u,r)),'OPEN_WORK_WITHOUT_OWNER%','a read-only colleague is not cover');
 -- a colleague whose cover has not started, or has expired, is not cover
 PERFORM staff_sector_responsibilities_change(c,bank,ARRAY[f],false,now()+interval '5 days',NULL,NULL,NULL,pg_temp.tok(c,r));
 PERFORM pg_temp.refused(format('SELECT staff_sector_responsibilities_change(%L,%L,''{}'',true,NULL,NULL,NULL,NULL,%L)',u,bank,pg_temp.tok(u,r)),'OPEN_WORK_WITHOUT_OWNER%','a future colleague is not cover');
 UPDATE staff_portfolio_scopes SET effective_from=now() WHERE sector_id=bank AND portfolio_id IN (SELECT id FROM staff_portfolios WHERE user_id=c AND regulatory_function_id=f);
 PERFORM staff_sector_responsibilities_change(u,bank,'{}',true,NULL,NULL,NULL,NULL,pg_temp.tok(u,r));
 RAISE NOTICE 'PASS removal allowed once an eligible officer covers the sector';
 IF (SELECT to_jsonb(a) FROM applications a WHERE a.id=app) IS DISTINCT FROM before THEN RAISE EXCEPTION 'Work was changed or transferred'; END IF;
 IF can_read_application(u,app) OR NOT can_read_application(c,app) THEN RAISE EXCEPTION 'Access after removal'; END IF;
 RAISE NOTICE 'PASS nothing transferred automatically; the ended officer is closed out and the colleague can open it';
 PERFORM set_config('request.jwt.claim.sub',c::text,true);
 IF NOT EXISTS(SELECT 1 FROM applications_needing_reassignment() x WHERE x.application_id=app) THEN RAISE EXCEPTION 'Not listed for reassignment'; END IF;
 IF EXISTS(SELECT 1 FROM application_eligible_assignees(ARRAY[app]) x WHERE x.user_id=u) THEN RAISE EXCEPTION 'Ended officer still offered'; END IF;
 PERFORM application_triage_update(ARRAY[app],NULL,NULL,c);
 IF (SELECT assigned_to FROM applications WHERE id=app)<>c THEN RAISE EXCEPTION 'Not reassigned'; END IF;
 RAISE NOTICE 'PASS the colleague is told it needs an officer and reassigns it';
 PERFORM set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',true);
 UPDATE applications SET status='withdrawn' WHERE id=app;
 PERFORM staff_sector_responsibilities_change(c,bank,'{}',true,NULL,NULL,NULL,NULL,pg_temp.tok(c,r));
 RAISE NOTICE 'PASS finished work never blocks a removal';

 -- a responsibility planned for later can be cancelled, and never closes the area of work
 o:=b2; DELETE FROM staff_portfolio_scopes WHERE portfolio_id IN (SELECT id FROM staff_portfolios WHERE user_id=o); DELETE FROM staff_portfolios WHERE user_id=o; SET CONSTRAINTS ALL IMMEDIATE;
 j:=staff_portfolio_upsert(o,r,f,NULL,now()+interval '9 days',NULL,'active',NULL,NULL); PERFORM staff_portfolio_end((j->>'id')::uuid,now());
 UPDATE staff_portfolios SET effective_from=now()-interval '1 day',effective_to=now()-interval '1 day' WHERE id=(j->>'id')::uuid;
 IF staff_function_ended(o,f) THEN RAISE EXCEPTION 'Cancelled plan closed the area of work'; END IF;
 RAISE NOTICE 'PASS a planned responsibility can be cancelled and never closes the area of work';

 -- ===== sector with no regulator =====
 INSERT INTO sectors(id,name,status,regulator_id) VALUES(pen,'Pension Trustees '||left(pen::text,8),'active',NULL);
 before:=(SELECT to_jsonb(s) FROM sectors s WHERE s.id=pen);
 PERFORM staff_sector_responsibilities_change(u,pen,ARRAY[f],false,NULL,NULL,NULL,NULL,pg_temp.tok(u,r));
 IF NOT EXISTS(SELECT 1 FROM staff_portfolios p JOIN staff_portfolio_scopes s ON s.portfolio_id=p.id WHERE p.user_id=u AND p.regulator_id=r AND s.sector_id=pen AND s.ended_at IS NULL) THEN RAISE EXCEPTION 'Not recorded under own organisation'; END IF;
 IF (SELECT to_jsonb(s) FROM sectors s WHERE s.id=pen) IS DISTINCT FROM before THEN RAISE EXCEPTION 'Sector was changed'; END IF;
 RAISE NOTICE 'PASS one clear organisation: recorded there, the sector still has no regulator';
 INSERT INTO applications(id,applicant_id,application_number,license_type,request_kind,status,regulator_id,data) VALUES(gen_random_uuid(),'00000000-0000-4000-8000-000000000001','APP-SAFEGUARD-2','Trustee','INITIAL','submitted',NULL,jsonb_build_object('sector_id',pen)) RETURNING id INTO app;
 -- Owner safeguard of 24 Dec 2026: covering the sector alone never opens an application whose regulator is unknown.
 IF can_read_application(u,app) OR can_read_application(c,app) OR NOT can_read_application('00000000-0000-4000-8000-000000000001',app) THEN RAISE EXCEPTION 'Unassigned-sector application access'; END IF;
 IF NOT EXISTS(SELECT 1 FROM applications_needing_reassignment() x WHERE x.application_id=app AND x.assigned_to IS NULL) THEN RAISE EXCEPTION 'Not listed for the Super Administrator'; END IF;
 IF EXISTS(SELECT 1 FROM application_eligible_assignees(ARRAY[app]) x WHERE NOT is_super_admin(x.user_id)) THEN RAISE EXCEPTION 'An officer was offered an application with no regulator'; END IF;
 IF (SELECT regulator_id FROM applications WHERE id=app) IS NOT NULL THEN RAISE EXCEPTION 'Application routing changed'; END IF;
 RAISE NOTICE 'PASS an application with no regulator is closed to every officer, listed for the Super Administrator, and its routing is untouched';
 -- none
 UPDATE profiles SET regulator_id=NULL WHERE id=ro; UPDATE staff_portfolios SET status='inactive' WHERE user_id=ro;
 PERFORM pg_temp.refused(format('SELECT staff_sector_responsibilities_change(%L,%L,%L,false,NULL,NULL,NULL,NULL,''[]'')',ro,pen,ARRAY[f]),'%not linked to one%','no organisation');
 -- several
 INSERT INTO staff_portfolios(user_id,regulator_id,regulatory_function_id,coverage_mode,effective_from,status) VALUES(sup,r2,g,'all',now(),'active');
 PERFORM pg_temp.refused(format('SELECT staff_sector_responsibilities_change(%L,%L,%L,false,NULL,NULL,NULL,NULL,%L)',sup,pen,ARRAY[f],pg_temp.tok(sup,r)),'%more than one%','more than one organisation');
 j:=staff_responsibilities_batch_save(sup,jsonb_build_array(jsonb_build_object('regulatory_function_id',(SELECT id FROM regulatory_functions WHERE key='returns'),'regulator_id',r,'applies_to','sector','values',jsonb_build_array(pen),'mode','create')),false);
 IF (j->>'ok')::boolean OR j->'errors'->0->>'code'<>'SECTOR_REGULATOR_UNRESOLVED' THEN RAISE EXCEPTION 'Batch editor accepted an ambiguous organisation: %',j; END IF;
 RAISE NOTICE 'PASS refused - several organisations in the batch editor';
 -- not permitted: an administrator of one regulator placing an officer of another
 PERFORM set_config('request.jwt.claim.sub',adm::text,true);
 PERFORM pg_temp.refused(format('SELECT staff_sector_responsibilities_change(%L,%L,%L,false,NULL,NULL,NULL,NULL,%L)',oth,pen,ARRAY[f],pg_temp.tok(oth,r2)),'portfolio_regulator_out_of_scope','organisation the administrator may not manage');
 IF staff_sector_regulator_context(oth,pen)->>'regulator_id' IS NOT NULL THEN RAISE EXCEPTION 'Context disclosed'; END IF;
 PERFORM set_config('request.jwt.claim.sub',c::text,true);
 PERFORM pg_temp.refused(format('SELECT staff_sector_regulator_context(%L,%L)',u,pen),'FORBIDDEN%','an officer without administration rights');
 IF EXISTS(SELECT 1 FROM sectors WHERE id=pen AND regulator_id IS NOT NULL) THEN RAISE EXCEPTION 'Sector regulator was set'; END IF;
 RAISE NOTICE 'PASS sector still has no regulator after every attempt';
END $$;
ROLLBACK;
