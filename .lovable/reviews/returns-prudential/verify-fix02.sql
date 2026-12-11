-- Fix 2 of 12: verification, run in ONE ROLLED-BACK transaction on an ISOLATED DRAFT DATABASE ONLY.
-- Fixtures: fix-01-fixtures.sql + fix-02-fixtures.sql. Personas are set through the request claims auth.uid() reads.
-- The session role is the sandbox role, so row-level read/write rules are NOT exercised here; routines and triggers are.
\set ON_ERROR_STOP on
begin;
create temp table f2(n serial, step text, result text) on commit drop;
do $$
declare u_officer uuid; u_entity uuid; u_app uuid; u_admin uuid := '00000000-0000-4000-8000-000000000001';
  tpl uuid := 'f2000000-0000-4000-8000-000000000001'; ver uuid := 'f2000000-0000-4000-8000-000000000002';
  req_a uuid := 'f2000000-0000-4000-8000-0000000000a8'; req_b uuid := 'f2000000-0000-4000-8000-0000000000b8';
  va uuid := 'f1000000-0000-4000-8000-0000000000a7'; vb uuid := 'f1000000-0000-4000-8000-0000000000b7';
  r1 uuid := 'f2000000-0000-4000-8000-0000000000c1'; r2 uuid := 'f2000000-0000-4000-8000-0000000000c2';
  rx uuid := 'f2000000-0000-4000-8000-0000000000c3'; r3 uuid := 'f2000000-0000-4000-8000-0000000000c4';
  tpl2 uuid := 'f2000000-0000-4000-8000-000000000003'; ver2 uuid := 'f2000000-0000-4000-8000-000000000004';
  ver1b uuid := 'f2000000-0000-4000-8000-000000000005';
  m uuid; r jsonb; t text; v_new uuid; req_new uuid; app uuid := 'f2000000-0000-4000-8000-0000000000e1';
  ra uuid := 'f2000000-0000-4000-8000-0000000000e2';
begin
  select id into u_officer from auth.users where email='qa-f1-officer@qa.olras.invalid';
  select id into u_entity  from auth.users where email='qa-f1-entity-a@qa.olras.invalid';
  -- applicant persona for the application-lock check: an account WITHOUT application_management.edit
  -- (the existing lock lets holders of that permission through; the QA-F1 institution user holds it)
  select id into u_app from auth.users where email='qa-f1-viewonly@qa.olras.invalid';

  -- extra synthetic form / version used only for refusal cases (rolled back)
  perform set_config('app.form_publish_context','trusted',true);
  insert into form_templates(id,name,form_type,status) values (tpl2,'QA-F2 Other Form','returns','published');
  insert into form_versions(id,template_id,version,status,schema_snapshot) values
   (ver2,tpl2,1,'published','[{"id":"s","title":"S","fields":[{"field_name":"x","label":"X","field_type":"text"}]}]'),
   (ver1b,tpl,2,'draft','[{"id":"s","title":"S","fields":[{"field_name":"x","label":"X","field_type":"text"}]}]');
  perform set_config('app.form_publish_context','',true);

  perform set_config('request.jwt.claims', json_build_object('sub',u_officer,'role','authenticated')::text, true);

  ---------------- 3. attach refusals ----------------
  insert into form_responses(id,template_id,version_id,user_id,response_data,entity_type,entity_id)
    values (rx,tpl,ver,u_officer,'{}','return_filing_requirement',req_a);
  begin perform public.returns_attach_form_response(req_b, rx, 'COMPLETED'); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f2(step,result) values ('3a attach answers of another part', t);
  delete from form_responses where id = rx;
  insert into f2(step,result) values ('2x delete of an unattached draft answer set (unsealed)', 'allowed');

  insert into form_responses(id,template_id,version_id,user_id,response_data,entity_type,entity_id)
    values (rx,tpl2,ver2,u_officer,'{}','return_filing_requirement',req_b);
  begin perform public.returns_attach_form_response(req_b, rx, 'COMPLETED'); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f2(step,result) values ('3b attach answers of another form', t);
  delete from form_responses where id = rx;

  insert into form_responses(id,template_id,version_id,user_id,response_data,entity_type,entity_id)
    values (rx,tpl,ver1b,u_officer,'{}','return_filing_requirement',req_b);
  begin perform public.returns_attach_form_response(req_b, rx, 'COMPLETED'); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f2(step,result) values ('3c attach answers of another form version', t);
  delete from form_responses where id = rx;

  insert into form_responses(id,template_id,version_id,user_id,response_data,entity_type,entity_id)
    values (rx,tpl,ver,u_officer,'{}','application',gen_random_uuid());
  begin perform public.returns_attach_form_response(req_b, rx, 'COMPLETED'); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f2(step,result) values ('3d attach answers not created for a return part', t);
  delete from form_responses where id = rx;

  ---------------- 1. the requested test: 1200 / 10000 ----------------
  insert into form_responses(id,template_id,version_id,user_id,response_data,entity_type,entity_id)
    values (r1,tpl,ver,u_officer,'{"qa_f2_total_capital":"1200","qa_f2_rwa":10000}','return_filing_requirement',req_b);
  begin perform public.returns_attach_form_response(req_b, r1, 'COMPLETED'); t := 'accepted';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f2(step,result) values ('3e attach the correct answers', t);
  update form_responses set response_data = response_data where id = r1;
  insert into f2(step,result) values ('2a update while the version is a draft', 'allowed');

  begin r := public.returns_submit_filing(vb, true); t := r::text;
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f2(step,result) values ('1a submit', t);
  insert into f2(step,result) select '1b version status', status from return_filing_versions where id = vb;
  insert into f2(step,result)
    select '1c metric '||rm.code, coalesce(trim_scale(mv.value_numeric)::text,'null')||' '||mv.source_kind||' '||mv.availability
           ||case when mv.source_form_response_id = r1 then ' from-answers' else '' end
           ||coalesce(' resolved='||(mv.calculation_inputs->>'resolved'),'')
      from return_metric_values mv join regulatory_metrics rm on rm.id = mv.regulatory_metric_id
     where mv.return_filing_version_id = vb order by rm.code;
  insert into f2(step,result) select '1d metric rows on the version (expect 3)', count(*)::text from return_metric_values where return_filing_version_id = vb;

  ---------------- 2. lock after submission ----------------
  begin update form_responses set response_data = '{"qa_f2_total_capital":"999999","qa_f2_rwa":1}' where id = r1; t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f2(step,result) values ('2b author updates answers after submission', t);
  begin delete from form_responses where id = r1; t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f2(step,result) values ('2c author deletes answers after submission', t);
  begin update form_responses set entity_id = req_a where id = r1; t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f2(step,result) values ('2d author re-points answers to another part', t);
  begin update form_responses set entity_type = 'application' where id = r1; t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f2(step,result) values ('2e author relabels answers as non-return', t);
  begin insert into form_responses(id,template_id,version_id,user_id,response_data,entity_type,entity_id)
          values (rx,tpl2,ver2,u_officer,'{}','return_filing_requirement',req_b); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f2(step,result) values ('2f new answer set for a sealed part', t);
  perform set_config('request.jwt.claims', json_build_object('sub',u_admin,'role','authenticated')::text, true);
  begin update form_responses set response_data = '{}' where id = r1; t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f2(step,result) values ('2g Super Administrator updates sealed answers', t);
  insert into f2(step,result) select '2h stored answers after refusals', response_data::text from form_responses where id = r1;

  -- correction version still accepts answers
  begin r := public.returns_review_filing(vb, 'REQUEST_CORRECTION', 'QA-F2 correction requested for verification'); t := r::text;
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f2(step,result) values ('2i reviewer requests a correction', t);
  select v.id into v_new from return_filing_versions v where v.supersedes_version_id = vb;
  select q.id into req_new from return_filing_form_requirements q where q.return_filing_version_id = v_new;
  perform set_config('request.jwt.claims', json_build_object('sub',u_officer,'role','authenticated')::text, true);
  begin
    insert into form_responses(id,template_id,version_id,user_id,response_data,entity_type,entity_id)
      values (r3,tpl,ver,u_officer,'{"qa_f2_total_capital":"1300","qa_f2_rwa":"10000"}','return_filing_requirement',req_new);
    perform public.returns_attach_form_response(req_new, r3, 'COMPLETED');
    t := 'accepted on version '||coalesce((select status from return_filing_versions where id = v_new),'?');
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f2(step,result) values ('2j answers on the new correction version', t);
  begin update form_responses set response_data = '{}' where id = r1; t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f2(step,result) values ('2k answers of the superseded version', t);

  ---------------- 4. priority of form_submission_values ----------------
  insert into form_responses(id,template_id,version_id,user_id,response_data,entity_type,entity_id)
    values (r2,tpl,ver,u_officer,'{"qa_f2_total_capital":"1,200.00","qa_f2_rwa":"10000"}','return_filing_requirement',req_a);
  perform public.returns_attach_form_response(req_a, r2, 'COMPLETED');
  insert into form_submission_values(response_id, form_version_id, form_field_definition_id, value_number)
    values (r2, ver, 'f2000000-0000-4000-8000-000000000011', 5000);
  perform public.returns_extract_metrics(va); perform public.returns_calculate_metrics(va);
  insert into f2(step,result)
    select '4 priority '||rm.code, trim_scale(mv.value_numeric)::text||' '||mv.source_kind
      from return_metric_values mv join regulatory_metrics rm on rm.id = mv.regulatory_metric_id
     where mv.return_filing_version_id = va order by rm.code;
  delete from form_submission_values where response_id = r2;
  perform public.returns_extract_metrics(va); perform public.returns_calculate_metrics(va);
  insert into f2(step,result)
    select '4b without submission values (answer "1,200.00") '||rm.code, trim_scale(mv.value_numeric)::text||' '||mv.source_kind
      from return_metric_values mv join regulatory_metrics rm on rm.id = mv.regulatory_metric_id
     where mv.return_filing_version_id = va order by rm.code;

  ---------------- 5. rule selection and order ----------------
  select id into m from regulatory_metrics where code = 'CAPITAL_ADEQUACY_RATIO';
  insert into metric_calculation_rules(regulatory_metric_id, version, expression, dependency_metric_codes, on_missing_dependency, is_active)
    values (m, 2, '(TOTAL_CAPITAL / RWA) * 1000', '{TOTAL_CAPITAL,RWA}', 'NOT_AVAILABLE', true),
           (m, 3, '(TOTAL_CAPITAL / RWA) * 7', '{TOTAL_CAPITAL,RWA}', 'NOT_AVAILABLE', false);
  insert into regulatory_metrics(id, code, name, data_type, is_calculated, effective_from, is_active) values
    ('f2000000-0000-4000-8000-0000000000d1','QA_F2_CHAIN','QA-F2 chained','NUMERIC',true,'2026-01-01',true),
    ('f2000000-0000-4000-8000-0000000000d2','QA_F2_FUTURE','QA-F2 not yet effective','NUMERIC',true,'2027-01-01',true),
    ('f2000000-0000-4000-8000-0000000000d3','QA_F2_CYC_A','QA-F2 circular A','NUMERIC',true,'2026-01-01',true),
    ('f2000000-0000-4000-8000-0000000000d4','QA_F2_CYC_B','QA-F2 circular B','NUMERIC',true,'2026-01-01',true),
    ('f2000000-0000-4000-8000-0000000000d5','QA_F2_THIRD','QA-F2 whole-number division','NUMERIC',true,'2026-01-01',true),
    ('f2000000-0000-4000-8000-0000000000d6','QA_F2_ENDED','QA-F2 no longer effective','NUMERIC',true,'2026-01-01',true);
  update regulatory_metrics set effective_to = '2026-08-31' where id = 'f2000000-0000-4000-8000-0000000000d6';
  insert into metric_calculation_rules(regulatory_metric_id, version, expression, dependency_metric_codes, on_missing_dependency, is_active) values
    ('f2000000-0000-4000-8000-0000000000d1',1,'CAPITAL_ADEQUACY_RATIO / 2','{CAPITAL_ADEQUACY_RATIO}','ERROR',true),
    ('f2000000-0000-4000-8000-0000000000d2',1,'RWA * 2','{RWA}','ERROR',true),
    ('f2000000-0000-4000-8000-0000000000d3',1,'QA_F2_CYC_B + 1','{QA_F2_CYC_B}','ERROR',true),
    ('f2000000-0000-4000-8000-0000000000d4',1,'QA_F2_CYC_A + 1','{QA_F2_CYC_A}','ERROR',true),
    ('f2000000-0000-4000-8000-0000000000d5',1,'RWA / 3','{RWA}','ERROR',true),
    ('f2000000-0000-4000-8000-0000000000d6',1,'RWA * 3','{RWA}','ERROR',true);
  perform public.returns_extract_metrics(va); perform public.returns_calculate_metrics(va);
  insert into f2(step,result)
    select '5 rules '||rm.code, coalesce(round(mv.value_numeric,4)::text,'null')||' '||mv.source_kind||' '||mv.availability
           ||coalesce(' rule v'||(select version::text from metric_calculation_rules x where x.id = mv.calculation_rule_id),'')
           ||coalesce(' ('||mv.availability_reason||')','')
      from return_metric_values mv join regulatory_metrics rm on rm.id = mv.regulatory_metric_id
     where mv.return_filing_version_id = va order by rm.code;
  insert into f2(step,result)
    select '5b not calculated (expect all four ratios with outside inputs, FUTURE and ENDED)', string_agg(rm.code, ', ' order by rm.code)
      from regulatory_metrics rm where rm.is_calculated
       and not exists (select 1 from return_metric_values mv where mv.return_filing_version_id = va and mv.regulatory_metric_id = rm.id);

  ---------------- 6. existing application lock unchanged ----------------
  insert into f2(step,result)
    select '6a application lock definition md5 (function|trigger)',
           md5(pg_get_functiondef('public.tg_form_responses_application_lock()'::regprocedure))||'|'||
           (select md5(pg_get_triggerdef(oid)) from pg_trigger where tgname='trg_form_responses_application_lock');
  begin
    perform set_config('request.jwt.claims', '', true);
    perform set_config('app.workflow_mutation_context','trusted',true);
    insert into applications(id, applicant_id, license_type, request_kind, status) values (app, u_app, 'QA-F2 synthetic', 'INITIAL', 'draft');
    perform set_config('app.workflow_mutation_context','',true);
    perform set_config('request.jwt.claims', json_build_object('sub',u_app,'role','authenticated')::text, true);
    insert into form_responses(id,template_id,version_id,user_id,response_data,entity_type,entity_id)
      values (ra,tpl,ver,u_app,'{"a":1}','application',app);
    update form_responses set response_data = '{"a":2}' where id = ra;
    insert into f2(step,result) values ('6b editable application: applicant (no application edit permission) changes answers', 'allowed');
    perform set_config('request.jwt.claims', '', true);
    perform set_config('app.workflow_mutation_context','trusted',true);
    update applications set status = 'submitted', submitted_at = now() where id = app;
    perform set_config('app.workflow_mutation_context','',true);
    perform set_config('request.jwt.claims', json_build_object('sub',u_app,'role','authenticated')::text, true);
    begin update form_responses set response_data = '{"a":3}' where id = ra; t := 'NOT REFUSED';
    exception when others then t := sqlstate||' '||sqlerrm; end;
    insert into f2(step,result) values ('6c submitted application: applicant changes answers', t);
    perform set_config('request.jwt.claims', json_build_object('sub',u_admin,'role','authenticated')::text, true);
    begin update form_responses set response_data = '{"a":4}' where id = ra; t := 'allowed';
    exception when others then t := sqlstate||' '||sqlerrm; end;
    insert into f2(step,result) values ('6d submitted application: Super Administrator changes answers', t);
  exception when others then
    insert into f2(step,result) values ('6 application behaviour check could not be set up', sqlstate||' '||sqlerrm);
  end;
end $$;
select n, step, result from f2 order by n;
select 'evaluator' as step, public.returns_eval_arithmetic('(1200 / 10000) * 100') as "1200/10000*100",
       public.returns_eval_arithmetic('7 / 2') as "7/2", public.returns_eval_arithmetic('-(2+3)*4/8 - -1') as "unary",
       public.returns_eval_arithmetic('2*(3+4)-10/4') as "precedence";
rollback;
