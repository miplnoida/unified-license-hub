-- Rollback-only: a sector with no regulator of its own (Real Estate) is authorised explicitly under Apex, for licensing
-- only, checked on the server whichever routine is called; access follows the regulator recorded on each application.
BEGIN;
\ir _own_people.sql
SELECT set_config('app.workflow_mutation_context','trusted',true);
CREATE FUNCTION pg_temp.as_server() RETURNS void LANGUAGE sql AS $$ SELECT set_config('request.jwt.claim.sub','',true),set_config('request.jwt.claim.role','service_role',true),set_config('request.jwt.claims','{"role":"service_role"}',true) $$;
CREATE FUNCTION pg_temp.as_admin() RETURNS void LANGUAGE sql AS $$ SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',true),set_config('request.jwt.claim.role','authenticated',true),set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000001","role":"authenticated"}',true) $$;
CREATE FUNCTION pg_temp.app(reg uuid,sec uuid,wf uuid,filer uuid) RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE a uuid:=gen_random_uuid(); u uuid; s uuid; r uuid:=gen_random_uuid(); BEGIN
 u:=pg_temp.clone_person((SELECT id FROM public.profiles WHERE email='officer-101@qa.olras.invalid'),NULL,'applicant');
 SELECT id INTO s FROM public.approval_steps WHERE workflow_id=wf AND step_order=1;
 INSERT INTO public.applications(id,applicant_id,license_type,status,regulator_id,filed_by,workflow_id,current_step_id,submitted_at,data) VALUES(a,u,'Test','in_progress',reg,filer,wf,s,now(),jsonb_build_object('sector_id',sec,'entity_name','Test '||a));
 INSERT INTO public.workflow_instances(workflow_id,entity_type,entity_id,current_step_id,status,started_at) VALUES(wf,'application',a,s,'active',now());
 INSERT INTO public.registrations(id,user_id,sector_id,sub_sector_id,category_id,applicant_name,first_name,last_name,telephone,email,status) VALUES(r,u,sec,(SELECT id FROM public.sub_sectors ORDER BY id LIMIT 1),(SELECT id FROM public.categories ORDER BY id LIMIT 1),'Test','A','B','7584520000',left(a::text,8)||'@qa.olras.invalid','approved');
 INSERT INTO public.registration_licensing_handoffs(registration_id,application_id) VALUES(r,a);
 RETURN a; END $$;
CREATE FUNCTION pg_temp.move(a uuid,act text,u uuid) RETURNS text LANGUAGE sql AS $$ SELECT CASE WHEN r->>'success'='true' THEN CASE WHEN r->>'remark_only'='true' THEN 'REMARK' ELSE 'MOVED' END WHEN r->>'final_approval'='true' THEN 'FINAL' ELSE r->>'code' END FROM (SELECT public.perform_workflow_transition(a,NULL,NULL,act,'Stage check',u) r) x $$;
CREATE FUNCTION pg_temp.fin(a uuid,u uuid) RETURNS text LANGUAGE plpgsql AS $$ DECLARE r jsonb; BEGIN r:=public.perform_final_workflow_approval(a,NULL,NULL,'Stage check',u); RETURN CASE WHEN r->>'success'='true' THEN 'APPROVED' ELSE r->>'code' END; EXCEPTION WHEN insufficient_privilege THEN RETURN split_part(SQLERRM,':',1); END $$;
CREATE FUNCTION pg_temp.at(a uuid) RETURNS int LANGUAGE sql AS $$ SELECT s.step_order FROM public.workflow_instances i JOIN public.approval_steps s ON s.id=i.current_step_id WHERE i.entity_id=a $$;
CREATE FUNCTION pg_temp.eq(label text,got text,want text) RETURNS void LANGUAGE plpgsql AS $$ BEGIN IF got IS DISTINCT FROM want THEN RAISE EXCEPTION '%: got %, expected %',label,got,want; END IF; RAISE NOTICE 'PASS %',label; END $$;
CREATE FUNCTION pg_temp.person(label text,home uuid,VARIADIC roles uuid[]) RETURNS uuid LANGUAGE plpgsql AS $$ DECLARE u uuid; BEGIN u:=pg_temp.clone_person((SELECT id FROM public.profiles WHERE email='officer-101@qa.olras.invalid'),home,label); PERFORM public.sec_assign_user_roles(u,roles); RETURN u; END $$;
CREATE FUNCTION pg_temp.tok(u uuid,r uuid) RETURNS jsonb LANGUAGE sql AS $$SELECT COALESCE(jsonb_agg(jsonb_build_object('id',id,'updated_at',updated_at) ORDER BY id),'[]') FROM public.staff_portfolios WHERE user_id=u AND regulator_id=r$$;
CREATE FUNCTION pg_temp.pf(u uuid,r uuid,k text) RETURNS uuid LANGUAGE sql AS $$SELECT p.id FROM public.staff_portfolios p JOIN public.regulatory_functions f ON f.id=p.regulatory_function_id WHERE p.user_id=u AND p.regulator_id=r AND f.key=k AND p.status='active'$$;
CREATE FUNCTION pg_temp.act_as(u uuid) RETURNS void LANGUAGE sql AS $$ SELECT set_config('request.jwt.claim.sub',u::text,true),set_config('request.jwt.claim.role','authenticated',true),set_config('request.jwt.claims',jsonb_build_object('sub',u,'role','authenticated')::text,true) $$;
-- the four save routines, called directly, each adding one sector
CREATE FUNCTION pg_temp.add_first(u uuid,r uuid,k text,s uuid) RETURNS text LANGUAGE sql AS $$ SELECT public.staff_sector_responsibilities_change(u,s,ARRAY[(SELECT id FROM public.regulatory_functions WHERE key=k)],false,NULL,NULL,NULL,NULL,pg_temp.tok(u,r))::text $$;
CREATE FUNCTION pg_temp.edit_add(p uuid,VARIADIC ss uuid[]) RETURNS text LANGUAGE sql AS $$ SELECT public.staff_portfolio_replace(p,(SELECT updated_at FROM public.staff_portfolios WHERE id=p),
  (SELECT jsonb_agg(jsonb_build_object('scope_kind','sector','sector_id',x)) FROM (SELECT sector_id x FROM public.staff_portfolio_scopes WHERE portfolio_id=p AND ended_at IS NULL UNION SELECT unnest(ss)) y),false,NULL,NULL,NULL,NULL)::text $$;
CREATE FUNCTION pg_temp.batch(u uuid,r uuid,k text,s uuid) RETURNS text LANGUAGE sql AS $$ SELECT public.staff_responsibilities_batch_save(u,jsonb_build_array(jsonb_build_object('regulatory_function_id',(SELECT id FROM public.regulatory_functions WHERE key=k),'regulator_id',r,'applies_to','sector','values',jsonb_build_array(s),'mode','create')),false)::text $$;
CREATE FUNCTION pg_temp.state() RETURNS text LANGUAGE sql AS $$ SELECT md5((SELECT string_agg(t::text,'' ORDER BY id) FROM public.staff_portfolios t)||(SELECT string_agg(t::text,'' ORDER BY id) FROM public.staff_portfolio_scopes t)) $$;
CREATE FUNCTION pg_temp.refused(q text,pat text,label text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE b text:=pg_temp.state(); r text; BEGIN
 BEGIN EXECUTE q INTO r; EXCEPTION WHEN OTHERS THEN IF SQLERRM NOT LIKE pat THEN RAISE EXCEPTION '% - wrong refusal: %',label,SQLERRM; END IF; r:=NULL; END;
 IF r IS NOT NULL AND (r::jsonb->>'ok' IS DISTINCT FROM 'false' OR r NOT LIKE pat) THEN RAISE EXCEPTION '% - was accepted: %',label,r; END IF;
 IF pg_temp.state()<>b THEN RAISE EXCEPTION '% - something was saved',label; END IF;
 RAISE NOTICE 'PASS refused, nothing saved - %',label; END $$;
DO $t$
DECLARE apex constant uuid:='074dbd46-12dd-43da-9076-8a335d88b9cf'; ibr constant uuid:='00c4544b-1f9b-4495-b752-5d516623457f'; sl constant uuid:='8dd8ac87-4e11-4a6b-8991-bf88cb03d7c3';
 re constant uuid:='7cdfbbba-ee15-4da1-a88a-41845255dcc2'; edu constant uuid:='580485b1-c837-453e-8c70-d0a8b578dd6e'; ai constant uuid:='6c4faa23-9cc6-41d3-9027-38b3345f76de'; wf constant uuid:='ca9bbe0a-6d29-40b4-891b-861a214070c2';
 o uuid:=public.licensing_restricted_officer_role(); d uuid:=public.licensing_restricted_approver_role(); an constant uuid:='53d2b0ac-d874-4a71-90a3-833b40c3e7f0'; ls constant uuid:='324cd2a4-97f9-414f-8e13-afa890e48d87';
 aarti uuid; anisha uuid; eduonly uuid; bank uuid; none uuid; adm uuid; plain uuid; far uuid; two uuid; dead uuid; slsec uuid[]; nosec uuid; inact uuid;
 a uuid; b uuid; c uuid; foreign_app uuid; unknown_app uuid; p uuid; q text; k text; u uuid; before_re jsonb; before_app jsonb; j jsonb;
BEGIN
 SET CONSTRAINTS ALL IMMEDIATE;
 before_re:=(SELECT to_jsonb(s) FROM public.sectors s WHERE id=re);
 PERFORM pg_temp.eq('Real Estate has no regulator, as in the app',before_re->>'regulator_id',NULL);
 slsec:=ARRAY(SELECT id FROM public.sectors WHERE regulator_id=sl AND status='active' ORDER BY name);
 DELETE FROM public.licensing_gate_configs WHERE regulator_id=apex; INSERT INTO public.licensing_gate_configs(gate_key,applicability,is_active,regulator_id) SELECT g,'NOT_APPLICABLE',true,apex FROM unnest(ARRAY['forms_documents','fees','fit_and_proper']) g;
 PERFORM pg_temp.as_admin();
 aarti:=pg_temp.person('licensing operations',NULL,an,o); anisha:=pg_temp.person('licensing decisions',ibr,ls,d);
 eduonly:=pg_temp.person('education only',NULL,an,o,d); bank:=pg_temp.person('banks only',ibr,an,o,d); none:=pg_temp.person('no responsibility',NULL,an,o,d); two:=pg_temp.person('apex home',apex,an);
 adm:=pg_temp.clone_person('00000000-0000-4000-8000-000000000108',apex,'apex administrator'); far:=pg_temp.clone_person('00000000-0000-4000-8000-000000000108',sl,'other administrator');

 -- ===== nothing is worked out from another sector =====
 PERFORM pg_temp.add_first(aarti,apex,'licensing',edu); PERFORM pg_temp.add_first(anisha,ibr,'licensing',ai); PERFORM pg_temp.add_first(anisha,apex,'licensing',edu); PERFORM pg_temp.add_first(eduonly,apex,'licensing',edu); PERFORM pg_temp.add_first(bank,ibr,'licensing',ai);
 PERFORM pg_temp.refused(format('SELECT pg_temp.add_first(%L,%L,''licensing'',%L)',aarti,apex,re),'%not worked out from the person''s other sectors%','Real Estate inferred from Education & Training');
 PERFORM pg_temp.refused(format('SELECT pg_temp.batch(%L,%L,''licensing'',%L)',aarti,apex,re),'%SECTOR_REGULATOR_UNRESOLVED%','the same through the several-areas editor');
 PERFORM pg_temp.refused(format('SELECT pg_temp.add_first(%L,%L,''licensing'',%L)',anisha,apex,re),'%more than one%','a person with two regulators and no explicit choice');

 -- ===== the explicit choice =====
 PERFORM pg_temp.edit_add(pg_temp.pf(aarti,apex,'licensing'),re); PERFORM pg_temp.edit_add(pg_temp.pf(anisha,apex,'licensing'),re);
 PERFORM pg_temp.eq('Real Estate recorded for both under Apex licensing only',(SELECT count(*)::text||string_agg(DISTINCT pp.regulator_id::text||f.key,'') FROM public.staff_portfolio_scopes s JOIN public.staff_portfolios pp ON pp.id=s.portfolio_id JOIN public.regulatory_functions f ON f.id=pp.regulatory_function_id WHERE s.sector_id=re AND s.ended_at IS NULL AND pp.user_id IN(aarti,anisha)),'2'||apex||'licensing');
 PERFORM pg_temp.add_first(aarti,ibr,'licensing',ai); PERFORM pg_temp.add_first(aarti,sl,'licensing',slsec[1]); PERFORM pg_temp.edit_add(pg_temp.pf(aarti,sl,'licensing'),VARIADIC slsec);
 PERFORM pg_temp.eq('ten Saint Lucia sectors listed separately',(SELECT count(*)::text FROM public.staff_portfolio_scopes WHERE portfolio_id=pg_temp.pf(aarti,sl,'licensing') AND ended_at IS NULL),'10');
 PERFORM pg_temp.add_first(anisha,sl,'licensing',slsec[1]); PERFORM pg_temp.edit_add(pg_temp.pf(anisha,sl,'licensing'),VARIADIC ARRAY(SELECT x FROM unnest(slsec) x WHERE x<>(SELECT id FROM public.sectors WHERE name='Demo sector')));
 -- ending and adding it back keep working
 PERFORM pg_temp.eq('Real Estate can be edited afterwards',(public.staff_sector_regulator_context(anisha,re)->>'regulator_id'),apex::text);

 -- ===== direct requests =====
 p:=pg_temp.pf(eduonly,apex,'licensing');
 INSERT INTO public.regulators(name,code,status) VALUES('Closed regulator','T-CLOSED','inactive') RETURNING id INTO dead;
 PERFORM public.staff_portfolio_upsert(two,dead,(SELECT id FROM public.regulatory_functions WHERE key='licensing'));
 PERFORM pg_temp.refused(format('SELECT public.staff_portfolio_scope_add(%L,''sector'',%L)::text',pg_temp.pf(two,dead,'licensing'),re),'SECTOR_REGULATOR_INACTIVE%','an inactive regulator');
 FOR k IN SELECT key FROM public.regulatory_functions WHERE status='active' AND key NOT IN('licensing','aml_cft') ORDER BY key LOOP
  p:=(public.staff_portfolio_upsert(anisha,apex,(SELECT id FROM public.regulatory_functions WHERE key=k))->>'id')::uuid;
  PERFORM pg_temp.refused(format('SELECT public.staff_portfolio_scope_add(%L,''sector'',%L)::text',p,re),'SECTOR_AREA_NOT_ALLOWED%','Real Estate for '||k||' (add coverage)');
  PERFORM pg_temp.refused(format('SELECT public.staff_portfolio_replace(%L,(SELECT updated_at FROM public.staff_portfolios WHERE id=%L),%L,false,NULL,NULL,NULL,NULL)::text',p,p,jsonb_build_array(jsonb_build_object('scope_kind','sector','sector_id',re))),'SECTOR_AREA_NOT_ALLOWED%','Real Estate for '||k||' (edit)');
  DELETE FROM public.staff_portfolios WHERE id=p;
  -- holding it for licensing never opens the door for another area
  PERFORM pg_temp.refused(format('SELECT pg_temp.add_first(%L,%L,%L,%L)',anisha,apex,k,re),'%SECTOR_AREA_NOT_ALLOWED%','Real Estate for '||k||' (sector form)');
  PERFORM pg_temp.refused(format('SELECT pg_temp.batch(%L,%L,%L,%L)',anisha,apex,k,re),'%SECTOR_AREA_NOT_ALLOWED%','Real Estate for '||k||' (several areas)');
 END LOOP;
 p:=pg_temp.pf(eduonly,apex,'licensing');
 PERFORM pg_temp.refused(format('SELECT pg_temp.edit_add(%L,%L)',p,slsec[1]),'SECTOR_OUTSIDE_REGULATOR%','a Saint Lucia sector under Apex (edit)');
 PERFORM pg_temp.refused(format('SELECT public.staff_portfolio_scope_add(%L,''sector'',%L)::text',p,ai),'SECTOR_OUTSIDE_REGULATOR%','another regulator''s sector under Apex (add coverage)');
 PERFORM pg_temp.refused(format('SELECT pg_temp.batch(%L,%L,''licensing'',%L)',none,apex,slsec[1]),'SECTOR_OUTSIDE_REGULATOR%','a Saint Lucia sector under Apex (several areas)');
 -- moving a saved entry
 p:=pg_temp.pf(aarti,apex,'licensing');
 PERFORM pg_temp.refused(format('SELECT public.staff_portfolio_upsert(%L,%L,(SELECT id FROM public.regulatory_functions WHERE key=''complaints''),NULL,now(),NULL,''active'',NULL,%L)::text',aarti,apex,p),'SECTOR_AREA_NOT_ALLOWED%','moving the entry to another area of work');
 PERFORM pg_temp.refused(format('SELECT public.staff_portfolio_upsert(%L,%L,(SELECT id FROM public.regulatory_functions WHERE key=''aml_cft''),NULL,now(),NULL,''active'',NULL,%L)::text',aarti,apex,p),'SECTOR_AREA_NOT_ALLOWED%','moving the entry to AML/CFT');
 PERFORM pg_temp.refused(format('SELECT public.staff_portfolio_upsert(%L,%L,(SELECT id FROM public.regulatory_functions WHERE key=''licensing''),NULL,now(),NULL,''active'',NULL,%L)::text',aarti,dead,p),'%','moving the entry to another regulator');
 -- who may save
 p:=pg_temp.pf(eduonly,apex,'licensing');
 PERFORM pg_temp.act_as(anisha); PERFORM pg_temp.refused(format('SELECT pg_temp.edit_add(%L,%L)',p,re),'FORBIDDEN%','an officer without administrator rights (edit)');
 PERFORM pg_temp.refused(format('SELECT public.staff_portfolio_scope_add(%L,''sector'',%L)::text',p,re),'FORBIDDEN%','an officer without administrator rights (add coverage)');
 PERFORM pg_temp.act_as(far); PERFORM pg_temp.refused(format('SELECT pg_temp.edit_add(%L,%L)',p,re),'portfolio_regulator_out_of_scope','an administrator of another regulator (edit)');
 PERFORM pg_temp.refused(format('SELECT public.staff_portfolio_scope_add(%L,''sector'',%L)::text',p,re),'portfolio_regulator_out_of_scope','an administrator of another regulator (add coverage)');
 PERFORM pg_temp.refused(format('SELECT pg_temp.batch(%L,%L,''licensing'',%L)',none,apex,re),'portfolio_regulator_out_of_scope','an administrator of another regulator (several areas)');
 PERFORM pg_temp.as_admin(); PERFORM pg_temp.add_first(adm,apex,'licensing',edu); PERFORM pg_temp.act_as(adm);
 PERFORM pg_temp.refused(format('SELECT pg_temp.edit_add(%L,%L)',pg_temp.pf(adm,apex,'licensing'),re),'own_portfolio_refused','an administrator adding it to their own entry');
 -- the regulator's own administrator may, for someone else
 PERFORM pg_temp.edit_add(p,re); PERFORM pg_temp.eq('Apex''s own administrator may authorise it for someone else',(SELECT count(*)::text FROM public.staff_portfolio_scopes WHERE portfolio_id=p AND sector_id=re AND ended_at IS NULL),'1');
 PERFORM public.staff_portfolio_scope_remove((SELECT id FROM public.staff_portfolio_scopes WHERE portfolio_id=p AND sector_id=re AND ended_at IS NULL));
 PERFORM pg_temp.eq('and end it again',(SELECT count(*)::text FROM public.staff_portfolio_scopes WHERE portfolio_id=p AND sector_id=re AND ended_at IS NULL),'0');
 -- a recorded duty that names the sector still allows joint supervision
 PERFORM pg_temp.as_admin();
 INSERT INTO public.regulator_mandates(regulator_id,regulatory_function_id,sector_id,responsibility_type,status) SELECT apex,id,ai,'JOINT','active' FROM public.regulatory_functions WHERE key='licensing';
 PERFORM public.staff_portfolio_scope_add(p,'sector',ai); PERFORM pg_temp.eq('a duty naming the sector is still honoured',(SELECT count(*)::text FROM public.staff_portfolio_scopes WHERE portfolio_id=p AND sector_id=ai AND ended_at IS NULL),'1');
 DELETE FROM public.staff_portfolio_scopes WHERE portfolio_id=p AND sector_id=ai; DELETE FROM public.regulator_mandates WHERE regulator_id=apex AND sector_id=ai;

 -- ===== records =====
 PERFORM set_config('request.jwt.claims','',true),set_config('request.jwt.claim.role','',true),set_config('request.jwt.claim.sub','',true);
 a:=pg_temp.app(apex,re,wf,NULL); b:=pg_temp.app(apex,re,wf,anisha); foreign_app:=pg_temp.app(sl,re,wf,NULL); c:=pg_temp.app(apex,re,wf,NULL);
 INSERT INTO public.applications(applicant_id,license_type,status,submitted_at,data) VALUES((SELECT applicant_id FROM public.applications WHERE id=a),'Test','submitted',now(),jsonb_build_object('sector_id',re)) RETURNING id INTO unknown_app;
 before_app:=(SELECT jsonb_agg(jsonb_build_object('r',regulator_id,'s',data->>'sector_id') ORDER BY id) FROM public.applications WHERE id IN(foreign_app,unknown_app));
 PERFORM pg_temp.eq('who opens the Apex Real Estate application',concat_ws(',',public.can_read_application(aarti,a),public.can_read_application(anisha,a),public.can_read_application(eduonly,a),public.can_read_application(bank,a),public.can_read_application(none,a)),'t,t,f,f,f');
 PERFORM pg_temp.eq('nobody but a Super Administrator opens the Saint Lucia Real Estate application',concat_ws(',',public.can_read_application(aarti,foreign_app),public.can_read_application(anisha,foreign_app),public.can_read_application(eduonly,foreign_app),public.can_read_application(bank,foreign_app),public.can_read_application('00000000-0000-4000-8000-000000000001',foreign_app)),'f,f,f,f,t');
 PERFORM pg_temp.eq('nor one with no recorded regulator',concat_ws(',',public.can_read_application(aarti,unknown_app),public.can_read_application(anisha,unknown_app),public.can_read_application('00000000-0000-4000-8000-000000000001',unknown_app)),'f,f,t');
 INSERT INTO public.licenses(license_number,license_type,status,regulator_id,sector_id,application_id,holder_id) SELECT 'T-RE-'||left(id::text,8),'Test','active',regulator_id,re,id,applicant_id FROM public.applications WHERE id IN(c,foreign_app);
 FOREACH u IN ARRAY ARRAY[aarti,anisha] LOOP
  PERFORM pg_temp.eq('licences follow their own regulator',(SELECT string_agg(public.license_within_responsibility(u,l.id)::text,',' ORDER BY l.regulator_id=apex DESC) FROM public.licenses l WHERE l.application_id IN(c,foreign_app)),'true,false');
  FOR k IN SELECT unnest(ARRAY['complaint_management','returns_management','enforcement_management','inspection_management','prudential_supervision','market_conduct','fit_and_proper','registration_management']) LOOP
   IF apex=ANY(public.sec_user_regulators(u,ARRAY[k])) THEN RAISE EXCEPTION 'Real Estate licensing opened % under Apex',k; END IF;
  END LOOP;
  IF apex=ANY(public.staff_application_regulators(u,'finance')) OR apex=ANY(public.staff_application_regulators(u,'fit_and_proper')) THEN RAISE EXCEPTION 'Real Estate licensing opened payments or fit and proper'; END IF;
 END LOOP;
 RAISE NOTICE 'PASS no other area of work opens under Apex';

 -- ===== the two stages =====
 PERFORM pg_temp.as_server();
 PERFORM pg_temp.eq('education-only refused',pg_temp.move(a,'approve',eduonly),'FORBIDDEN'); PERFORM pg_temp.eq('banks-only refused',pg_temp.move(a,'approve',bank),'FORBIDDEN'); PERFORM pg_temp.eq('no responsibility refused',pg_temp.move(a,'approve',none),'FORBIDDEN');
 PERFORM pg_temp.eq('officer refused on the Saint Lucia application',pg_temp.move(foreign_app,'approve',aarti),'FORBIDDEN');
 PERFORM pg_temp.eq('approver refused at the officer stage',pg_temp.move(a,'approve',anisha),'WRONG_APPROVER');
 PERFORM pg_temp.eq('officer completes the officer stage',pg_temp.move(a,'approve',aarti)||pg_temp.at(a),'MOVED2');
 PERFORM pg_temp.eq('officer refused final approval',pg_temp.fin(a,aarti),'WRONG_APPROVER'); PERFORM pg_temp.eq('education-only refused final approval',pg_temp.fin(a,eduonly),'FORBIDDEN');
 PERFORM pg_temp.eq('approver gives final approval',pg_temp.fin(a,anisha),'APPROVED');
 PERFORM pg_temp.move(b,'approve',aarti); PERFORM pg_temp.eq('approver refused for her own filing',pg_temp.fin(b,anisha),'MAKER_CANNOT_DECIDE');

 PERFORM pg_temp.eq('Real Estate is unchanged after everything',(SELECT to_jsonb(s) FROM public.sectors s WHERE id=re)::text,before_re::text);
 PERFORM pg_temp.eq('recorded regulators are unchanged',(SELECT jsonb_agg(jsonb_build_object('r',regulator_id,'s',data->>'sector_id') ORDER BY id) FROM public.applications WHERE id IN(foreign_app,unknown_app))::text,before_app::text);
END $t$;
ROLLBACK;
