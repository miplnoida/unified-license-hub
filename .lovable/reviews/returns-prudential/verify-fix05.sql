-- Fix 5 of 12 - Returns form checks (RET-07): verification.
--
-- ============================================================================================
-- SECTION 0 - RUN BEFORE ACCEPTING: existing checks whose fields would be refused on Edit
-- READ-ONLY. Changes nothing. Can be run on its own against the app (copy this one statement).
-- Lists every existing form check whose total field or added fields are missing, or are not a
-- number field (number, decimal, calculated), on the form's currently published version.
-- These checks are NOT changed by Fix 5 and keep being applied at submission exactly as today;
-- they would only be refused when someone presses Edit and saves, until the fields are corrected.
-- An empty result means every existing check can be edited.
-- ============================================================================================
with served as (
  select distinct on (v.template_id) v.template_id, v.schema_snapshot
    from public.form_versions v
   where v.status = 'published' and (v.effective_from is null or v.effective_from <= now())
   order by v.template_id,
            (v.effective_until is null or v.effective_until::date >= current_date) desc, v.version desc
), fields as (
  select s.template_id,
         coalesce(fld->>'fieldName', fld->>'field_name') as field_name,
         coalesce(fld->>'type', fld->>'field_type')       as field_type
    from served s,
         jsonb_array_elements(case when jsonb_typeof(s.schema_snapshot)='array' then s.schema_snapshot else '[]'::jsonb end) sec,
         jsonb_array_elements(case when jsonb_typeof(sec->'fields')='array' then sec->'fields' else '[]'::jsonb end) fld
)
select t.name as form, r.rule_code, r.is_active, u.field_name,
       case when not exists (select 1 from served s where s.template_id = r.form_template_id)
              then 'form has no published version'
            when f.field_name is null then 'not on the published version'
            else 'not a number field (' || coalesce(f.field_type,'unknown') || ')' end as problem
  from public.return_form_validation_rules r
  join public.form_templates t on t.id = r.form_template_id
 cross join lateral unnest(array_prepend(r.lhs_field, r.rhs_fields)) as u(field_name)
  left join fields f on f.template_id = r.form_template_id and f.field_name = u.field_name
 where f.field_name is null or f.field_type is null or f.field_type not in ('number','decimal','calculated')
 order by t.name, r.rule_code, u.field_name;

-- ============================================================================================
-- SECTION 1 - behaviour checks. ISOLATED DRAFT DATABASE ONLY. One transaction, ROLLED BACK.
-- Every record created below is synthetic. Nothing in this file is part of the migration.
-- Signed-in personas are set through the request claims auth.uid() reads. The synthetic role is
-- created and granted as the TEST Super Administrator, never by the persona itself.
-- ============================================================================================
\set ON_ERROR_STOP on
begin;
create temp table f5(n serial, step text, result text) on commit drop;
do $$
declare
  u_admin uuid := '00000000-0000-4000-8000-000000000001';
  u_cfg uuid; u_noperm uuid;
  reg_a uuid; reg_b uuid;
  fa uuid := 'f5000000-0000-4000-8000-0000000000a1';  -- return form, regulator A, published + draft + scheduled
  fb uuid := 'f5000000-0000-4000-8000-0000000000b1';  -- return form, regulator B
  fn uuid := 'f5000000-0000-4000-8000-0000000000c1';  -- return form, no regulator
  fu uuid := 'f5000000-0000-4000-8000-0000000000d1';  -- return form, regulator A, no published version
  fx uuid := 'f5000000-0000-4000-8000-0000000000e1';  -- not a return form, regulator A
  role_id uuid := 'f5000000-0000-4000-8000-0000000000f1';
  rs_id uuid := 'f5000000-0000-4000-8000-0000000000f2';
  perm uuid; mod_id uuid; reg_scope uuid;
  c1 uuid; c2 uuid; cb uuid; cn uuid;
  md5_before text; md5_after text;
  good jsonb; j jsonb; t text; n int; x record;
  snap jsonb := '[{"id":"s1","title":"Balance","fields":[
     {"fieldName":"qa_f5_total_assets","type":"number","label":"Total assets"},
     {"fieldName":"qa_f5_total_liabilities","type":"decimal","label":"Total liabilities"},
     {"fieldName":"qa_f5_total_capital","type":"calculated","label":"Total capital"},
     {"fieldName":"qa_f5_auditor_name","type":"text","label":"Auditor name"}]}]';
begin
  select id into u_cfg    from auth.users where email='qa-f1-officer@qa.olras.invalid';
  select id into u_noperm from auth.users where email='qa-f1-prudential@qa.olras.invalid';
  select id into reg_a from regulators where code='FSRA';
  select id into reg_b from regulators where code='ACB';
  select id into mod_id from sec_modules where key='returns_management';
  select id into perm from sec_permissions where key='manage_config' and module_id=mod_id;
  select id into reg_scope from sec_scope_types where key='regulator';
  select md5(string_agg(r::text,'|' order by id)) into md5_before from return_form_validation_rules r;

  ---------------- fixtures (as the TEST Super Administrator) ----------------
  perform set_config('request.jwt.claims', json_build_object('sub',u_admin,'role','authenticated')::text, true);
  insert into form_templates(id,name,form_type,regulator_id,status) values
    (fa,'QA-F5 Balance Sheet (regulator A)','returns',reg_a,'published'),
    (fb,'QA-F5 Balance Sheet (regulator B)','returns',reg_b,'published'),
    (fn,'QA-F5 Balance Sheet (no regulator)','returns',null,'published'),
    (fu,'QA-F5 Unpublished Return Form','returns',reg_a,'draft'),
    (fx,'QA-F5 Licence Application Form','pre_license',reg_a,'published');
  insert into form_versions(template_id,version,schema_snapshot,status,published_at,effective_from) values
    (fa,1,snap,'published',now()-interval '10 days',null),
    (fb,1,snap,'published',now()-interval '10 days',null),
    (fn,1,snap,'published',now()-interval '10 days',null),
    (fx,1,snap,'published',now()-interval '10 days',null),
    (fu,1,snap,'draft',null,null);
  -- a draft version and a scheduled (future start) version of form A, each with one extra number field
  insert into form_versions(template_id,version,schema_snapshot,status) values
    (fa,2, jsonb_set(snap,'{0,fields}', snap->0->'fields' || '[{"fieldName":"qa_f5_draft_only","type":"number","label":"Draft only"}]'::jsonb),'draft');
  insert into form_versions(template_id,version,schema_snapshot,status,published_at,effective_from) values
    (fa,3, jsonb_set(snap,'{0,fields}', snap->0->'fields' || '[{"fieldName":"qa_f5_scheduled_only","type":"number","label":"Scheduled only"}]'::jsonb),
     'published', now(), now()+interval '30 days');

  insert into sec_roles(id,key,name,role_type,status) values (role_id,'qa_f5_returns_config','QA-F5 Returns Configuration Officer','internal','active');
  insert into sec_role_permissions(role_id,permission_id) values (role_id,perm);
  insert into sec_role_scopes(id,role_id,module_id,scope_type_id) values (rs_id,role_id,mod_id,reg_scope);
  insert into sec_role_scope_values(role_scope_id,value_kind,value_id) values (rs_id,'regulator',reg_a);
  insert into sec_user_roles(user_id,role_id,status,assigned_by) values (u_cfg,role_id,'active',u_admin);

  insert into f5(step,result) values ('0 fixture: scoped officer holds manage_config, scope regulator A only',
    format('permission=%s scope_A=%s scope_B=%s | other officer permission=%s',
      has_permission(u_cfg,'returns_management','manage_config'),
      regulatory_scope_allows(u_cfg,'returns_management','manage_config',reg_a,null,null,null,null),
      regulatory_scope_allows(u_cfg,'returns_management','manage_config',reg_b,null,null,null,null),
      has_permission(u_noperm,'returns_management','manage_config')));

  good := jsonb_build_object('form_template_id',fa,'rule_code','qa_f5_balance','label','QA-F5 balance sheet must balance',
    'message_template','Total assets {lhs} differs from liabilities plus capital {rhs} by {diff}.',
    'lhs_field','qa_f5_total_assets','rhs_fields',jsonb_build_array('qa_f5_total_liabilities','qa_f5_total_capital'),
    'tolerance','0.5','severity','WARNING');

  ---------------- A. permission and regulator scope ----------------
  perform set_config('request.jwt.claims', '', true);
  begin perform returns_save_form_check(good); t:='NOT REFUSED'; exception when others then t:=sqlstate||' '||sqlerrm; end;
  insert into f5(step,result) values ('A1 not signed in: create', t);

  perform set_config('request.jwt.claims', json_build_object('sub',u_noperm,'role','authenticated')::text, true);
  begin perform returns_save_form_check(good); t:='NOT REFUSED'; exception when others then t:=sqlstate||' '||sqlerrm; end;
  insert into f5(step,result) values ('A2 staff without manage_config: create', t);

  perform set_config('request.jwt.claims', json_build_object('sub',u_cfg,'role','authenticated')::text, true);
  begin c1 := returns_save_form_check(good); t:='created';
  exception when others then t:='REFUSED '||sqlstate||' '||sqlerrm; end;
  select t||format(' | code=%s active=%s severity=%s blocking=%s expression="%s" audit=%s', r.rule_code, r.is_active, r.severity, r.is_blocking, r.expression,
      (select count(*) from audit_logs a where a.entity_id=c1::text and a.action='RETURN_FORM_CHECK_CREATED' and a.user_id=u_cfg))
    into t from return_form_validation_rules r where r.id=c1;
  insert into f5(step,result) values ('A3 scoped officer creates a check on a regulator-A form', t);

  select count(*) into n from audit_logs where action like 'RETURN_FORM_CHECK%';
  begin perform returns_save_form_check(good || jsonb_build_object('form_template_id',fb)); t:='NOT REFUSED'; exception when others then t:=sqlstate||' '||sqlerrm; end;
  insert into f5(step,result) values ('A4 scoped officer creates on a regulator-B form', t||format(' | rows on form B=%s new audit=%s',
    (select count(*) from return_form_validation_rules where form_template_id=fb),
    (select count(*) from audit_logs where action like 'RETURN_FORM_CHECK%')-n));
  begin perform returns_save_form_check(good || jsonb_build_object('form_template_id',fn)); t:='NOT REFUSED'; exception when others then t:=sqlstate||' '||sqlerrm; end;
  insert into f5(step,result) values ('A5 scoped officer creates on a form with no regulator', t);
  begin j := returns_form_check_field_options(fb); t:='NOT REFUSED'; exception when others then t:=sqlstate||' '||sqlerrm; end;
  insert into f5(step,result) values ('A6 scoped officer reads field options of a regulator-B form', t);

  perform set_config('request.jwt.claims', json_build_object('sub',u_admin,'role','authenticated')::text, true);
  begin cb := returns_save_form_check(good || jsonb_build_object('form_template_id',fb)); t:='created'; exception when others then t:='REFUSED '||sqlstate||' '||sqlerrm; end;
  insert into f5(step,result) values ('A7 Super Administrator creates on a regulator-B form', t);
  begin cn := returns_save_form_check(good || jsonb_build_object('form_template_id',fn)); t:='created'; exception when others then t:='REFUSED '||sqlstate||' '||sqlerrm; end;
  insert into f5(step,result) values ('A8 Super Administrator creates on a form with no regulator', t);

  perform set_config('request.jwt.claims', json_build_object('sub',u_cfg,'role','authenticated')::text, true);
  select count(*) into n from audit_logs where action like 'RETURN_FORM_CHECK%';
  begin perform returns_save_form_check(good || jsonb_build_object('id',cb,'form_template_id',fb,'label','QA-F5 changed by out of scope officer')); t:='NOT REFUSED'; exception when others then t:=sqlstate||' '||sqlerrm; end;
  insert into f5(step,result) values ('A9 scoped officer edits a regulator-B check', t);
  begin perform returns_set_form_check_active(cb,false,'QA-F5 out of scope deactivation'); t:='NOT REFUSED'; exception when others then t:=sqlstate||' '||sqlerrm; end;
  insert into f5(step,result) values ('A10 scoped officer deactivates a regulator-B check', t||format(' | still active=%s label unchanged=%s new audit=%s',
    (select is_active from return_form_validation_rules where id=cb),
    (select label='QA-F5 balance sheet must balance' from return_form_validation_rules where id=cb),
    (select count(*) from audit_logs where action like 'RETURN_FORM_CHECK%')-n));
  begin perform returns_set_form_check_active(cn,false,'QA-F5 out of scope deactivation'); t:='NOT REFUSED'; exception when others then t:=sqlstate||' '||sqlerrm; end;
  insert into f5(step,result) values ('A11 scoped officer deactivates a check on the form with no regulator', t);

  -- scope without the permission: the role keeps regulator-A scope but loses manage_config
  perform set_config('request.jwt.claims', json_build_object('sub',u_admin,'role','authenticated')::text, true);
  delete from sec_role_permissions where sec_role_permissions.role_id='f5000000-0000-4000-8000-0000000000f1' and permission_id=perm;
  perform set_config('request.jwt.claims', json_build_object('sub',u_cfg,'role','authenticated')::text, true);
  begin perform returns_set_form_check_active(c1,false,'QA-F5 scope without permission'); t:='NOT REFUSED'; exception when others then t:=sqlstate||' '||sqlerrm; end;
  insert into f5(step,result) values ('A12 regulator-A scope but permission removed: deactivate', t);
  perform set_config('request.jwt.claims', json_build_object('sub',u_admin,'role','authenticated')::text, true);
  insert into sec_role_permissions(role_id,permission_id) values ('f5000000-0000-4000-8000-0000000000f1',perm);
  perform set_config('request.jwt.claims', json_build_object('sub',u_cfg,'role','authenticated')::text, true);

  ---------------- B. input rules (scoped officer, regulator-A form) ----------------
  for x in select * from (values
    ('B1 duplicate code on the same form', good),
    ('B2 malformed code', good || '{"rule_code":"1 bad"}'),
    ('B3 field not on the published version', good || '{"rule_code":"QA_F5_B3","lhs_field":"qa_f5_missing"}'),
    ('B4 text field as an added field', good || '{"rule_code":"QA_F5_B4","rhs_fields":["qa_f5_total_liabilities","qa_f5_auditor_name"]}'),
    ('B5 field only on a DRAFT version', good || '{"rule_code":"QA_F5_B5","rhs_fields":["qa_f5_draft_only"]}'),
    ('B6 field only on a SCHEDULED version', good || '{"rule_code":"QA_F5_B6","rhs_fields":["qa_f5_scheduled_only"]}'),
    ('B7 total field repeated among added fields', good || '{"rule_code":"QA_F5_B7","rhs_fields":["qa_f5_total_assets","qa_f5_total_capital"]}'),
    ('B8 same field added twice', good || '{"rule_code":"QA_F5_B8","rhs_fields":["qa_f5_total_capital","qa_f5_total_capital"]}'),
    ('B9 no added fields', good || '{"rule_code":"QA_F5_B9","rhs_fields":[]}'),
    ('B10 negative tolerance', good || '{"rule_code":"QA_F5_B10","tolerance":"-1"}'),
    ('B11 tolerance not a number', good || '{"rule_code":"QA_F5_B11","tolerance":"abc"}'),
    ('B12 severity not allowed', good || '{"rule_code":"QA_F5_B12","severity":"FATAL"}'),
    ('B13 name too short', good || '{"rule_code":"QA_F5_B13","label":"x"}'),
    ('B14 message too short', good || '{"rule_code":"QA_F5_B14","message_template":"short"}'),
    ('B15 form with no published version', good || jsonb_build_object('rule_code','QA_F5_B15','form_template_id','f5000000-0000-4000-8000-0000000000d1')),
    ('B16 form that is not a return form', good || jsonb_build_object('rule_code','QA_F5_B16','form_template_id','f5000000-0000-4000-8000-0000000000e1')),
    ('B17 unknown check id', good || jsonb_build_object('id',gen_random_uuid()))
  ) v(step,payload) loop
    begin perform returns_save_form_check(x.payload); t:='NOT REFUSED'; exception when others then t:=sqlstate||' '||sqlerrm; end;
    insert into f5(step,result) values (x.step, t);
  end loop;
  insert into f5(step,result) values ('B18 rows on form A after all refusals', (select count(*)::text from return_form_validation_rules where form_template_id=fa));
  j := returns_form_check_field_options(fa);
  insert into f5(step,result) values ('B19 field options offered for form A',
    format('has_published_version=%s fields=%s', j->>'has_published_version', (select string_agg(e->>'field_name'||':'||(e->>'field_type'), ', ') from jsonb_array_elements(j->'fields') e)));
  j := returns_form_check_field_options(fu);
  insert into f5(step,result) values ('B20 field options for the unpublished form', j::text);

  ---------------- C. edit ----------------
  begin perform returns_save_form_check(good || jsonb_build_object('id',c1)); t:='NOT REFUSED'; exception when others then t:=sqlstate||' '||sqlerrm; end;
  insert into f5(step,result) values ('C1 edit that changes nothing', t||format(' | update audits=%s', (select count(*) from audit_logs a where a.entity_id=c1::text and a.action='RETURN_FORM_CHECK_UPDATED')));
  begin perform returns_save_form_check(good || jsonb_build_object('id',c1,'rule_code','QA_F5_RENAMED')); t:='NOT REFUSED'; exception when others then t:=sqlstate||' '||sqlerrm; end;
  insert into f5(step,result) values ('C2 edit tries to change the code', t);
  begin perform returns_save_form_check(good || jsonb_build_object('id',c1,'form_template_id',fb)); t:='NOT REFUSED'; exception when others then t:=sqlstate||' '||sqlerrm; end;
  insert into f5(step,result) values ('C3 edit tries to move the check to another form', t);
  begin perform returns_save_form_check(good || jsonb_build_object('id',c1,'severity','ERROR','tolerance','0.01','rhs_fields',jsonb_build_array('qa_f5_total_liabilities'))); t:='updated';
  exception when others then t:='REFUSED '||sqlstate||' '||sqlerrm; end;
  select t||format(' | severity=%s blocking=%s tolerance=%s expression="%s" still active=%s', r.severity, r.is_blocking, r.tolerance, r.expression, r.is_active)
    into t from return_form_validation_rules r where r.id=c1;
  select t||format(' | audit before.severity=%s after.severity=%s before.rhs=%s after.rhs=%s by officer=%s',
      a.metadata->'before'->>'severity', a.metadata->'after'->>'severity', a.metadata->'before'->'rhs_fields', a.metadata->'after'->'rhs_fields', a.user_id=u_cfg)
    into t from audit_logs a where a.entity_id=c1::text and a.action='RETURN_FORM_CHECK_UPDATED';
  insert into f5(step,result) values ('C4 edit severity, tolerance and added fields', t);
  begin perform returns_save_form_check(good || jsonb_build_object('id',c1,'rhs_fields',jsonb_build_array('qa_f5_auditor_name'))); t:='NOT REFUSED'; exception when others then t:=sqlstate||' '||sqlerrm; end;
  insert into f5(step,result) values ('C5 edit to a text field', t);

  ---------------- D. activate / deactivate ----------------
  for x in select * from (values ('D1 deactivate with no reason', null::text), ('D2 deactivate with spaces only','            '),
                                 ('D3 deactivate with 9 characters','  too short  ')) v(step,reason) loop
    begin perform returns_set_form_check_active(c1,false,x.reason); t:='NOT REFUSED'; exception when others then t:=sqlstate||' '||sqlerrm; end;
    insert into f5(step,result) values (x.step, t||format(' | still active=%s', (select is_active from return_form_validation_rules where id=c1)));
  end loop;
  begin perform returns_set_form_check_active(c1,true); t:='NOT REFUSED'; exception when others then t:=sqlstate||' '||sqlerrm; end;
  insert into f5(step,result) values ('D4 activate a check that is already active', t);
  begin perform returns_set_form_check_active(c1,false,'  superseded  '); t:='deactivated';
  exception when others then t:='REFUSED '||sqlstate||' '||sqlerrm; end;
  select t||format(' | active=%s audit reason="%s" by officer=%s at=%s', (select is_active from return_form_validation_rules where id=c1),
      a.metadata->>'reason', a.user_id=u_cfg, a.created_at is not null)
    into t from audit_logs a where a.entity_id=c1::text and a.action='RETURN_FORM_CHECK_DEACTIVATED';
  insert into f5(step,result) values ('D5 deactivate with a 10-character reason', t);
  begin perform returns_set_form_check_active(c1,false,'QA-F5 second deactivation'); t:='NOT REFUSED'; exception when others then t:=sqlstate||' '||sqlerrm; end;
  insert into f5(step,result) values ('D6 deactivate a check that is already inactive', t);
  begin perform returns_set_form_check_active(c1,true); t:='activated';
  exception when others then t:='REFUSED '||sqlstate||' '||sqlerrm; end;
  insert into f5(step,result) values ('D7 activate without a reason', t||format(' | active=%s audit=%s',
    (select is_active from return_form_validation_rules where id=c1),
    (select count(*) from audit_logs a where a.entity_id=c1::text and a.action='RETURN_FORM_CHECK_ACTIVATED')));
  begin perform returns_set_form_check_active(gen_random_uuid(),false,'QA-F5 unknown check id'); t:='NOT REFUSED'; exception when others then t:=sqlstate||' '||sqlerrm; end;
  insert into f5(step,result) values ('D8 unknown check id', t);
  -- an existing check whose field is no longer a number field can still be switched off
  update form_versions set status='draft' where template_id=fb and version=1;
  perform set_config('request.jwt.claims', json_build_object('sub',u_admin,'role','authenticated')::text, true);
  begin perform returns_set_form_check_active(cb,false,'QA-F5 form no longer published'); t:='deactivated'; exception when others then t:='REFUSED '||sqlstate||' '||sqlerrm; end;
  insert into f5(step,result) values ('D9 deactivate a check whose form lost its published version', t);

  ---------------- F. effect at submission checks (returns_validate_filing is unchanged) ----------------
  -- Existing synthetic draft return (Fix 2 fixture) whose one form is the QA-F2 capital form.
  declare
    ver uuid := 'f1000000-0000-4000-8000-0000000000a7';   -- DRAFT version
    sealed_ver uuid := 'f1000000-0000-4000-8000-0000000000a6'; -- SUBMITTED version
    f2form uuid := 'f2000000-0000-4000-8000-000000000001';
    resp uuid; cf uuid; sealed_before text; sealed_after text;
  begin
    perform set_config('request.jwt.claims', json_build_object('sub',u_admin,'role','authenticated')::text, true);
    insert into form_responses(template_id,version_id,user_id,response_data,status)
      select f2form, r.form_version_id, u_admin, '{"qa_f2_total_capital":"1200","qa_f2_rwa":"1000"}'::jsonb, 'draft'
        from return_filing_form_requirements r where r.return_filing_version_id=ver and r.form_template_id=f2form
      returning id into resp;
    update return_filing_form_requirements set form_response_id=resp, completion_status='COMPLETED'
     where return_filing_version_id=ver and form_template_id=f2form;
    select md5(coalesce(string_agg(vr::text,'|' order by vr.id),'')) into sealed_before from return_filing_validation_results vr where return_filing_version_id=sealed_ver;

    j := returns_validate_filing(ver);
    insert into f5(step,result) values ('F1 before any check on the form: results for QA_F5_CAPITAL',
      (select count(*)::text from return_filing_validation_results where return_filing_version_id=ver and rule_code='QA_F5_CAPITAL')||' | can_submit='||(j->>'can_submit'));
    cf := returns_save_form_check(jsonb_build_object('form_template_id',f2form,'rule_code','QA_F5_CAPITAL','label','QA-F5 capital equals risk-weighted assets',
      'message_template','Capital {lhs} differs from risk-weighted assets {rhs} by {diff}.','lhs_field','qa_f2_total_capital',
      'rhs_fields',jsonb_build_array('qa_f2_rwa'),'tolerance','0.01','severity','ERROR'));
    j := returns_validate_filing(ver);
    insert into f5(step,result) values ('F2 check added and active: applied at validation',
      (select format('results=%s severity=%s blocking=%s message="%s"', count(*), min(severity), bool_and(is_blocking), min(message))
         from return_filing_validation_results where return_filing_version_id=ver and rule_code='QA_F5_CAPITAL')||' | can_submit='||(j->>'can_submit'));
    perform returns_set_form_check_active(cf,false,'QA-F5 switched off for the test');
    j := returns_validate_filing(ver);
    insert into f5(step,result) values ('F3 check deactivated: no longer applied',
      (select count(*)::text from return_filing_validation_results where return_filing_version_id=ver and rule_code='QA_F5_CAPITAL')||' | can_submit='||(j->>'can_submit'));
    perform returns_set_form_check_active(cf,true);
    j := returns_validate_filing(ver);
    insert into f5(step,result) values ('F4 check re-activated: applied again',
      (select count(*)::text from return_filing_validation_results where return_filing_version_id=ver and rule_code='QA_F5_CAPITAL')||' | can_submit='||(j->>'can_submit'));
    j := returns_validate_filing(sealed_ver);
    select md5(coalesce(string_agg(vr::text,'|' order by vr.id),'')) into sealed_after from return_filing_validation_results vr where return_filing_version_id=sealed_ver;
    insert into f5(step,result) values ('F5 sealed (submitted) version keeps its recorded results',
      format('unchanged=%s sealed=%s', sealed_before=sealed_after, j->>'sealed'));
  end;

  ---------------- E. existing rows ----------------
  select md5(string_agg(r::text,'|' order by id)) into md5_after from return_form_validation_rules r
   where r.form_template_id not in (fa,fb,fn,'f2000000-0000-4000-8000-000000000001');
  insert into f5(step,result) values ('E1 the pre-existing checks are unchanged', format('same fingerprint=%s (%s rows)', md5_before=md5_after,
    (select count(*) from return_form_validation_rules where form_template_id not in (fa,fb,fn,'f2000000-0000-4000-8000-000000000001'))));
end $$;
select n, step, result from f5 order by n;

-- grants on the new routines
select p.proname,
       has_function_privilege('anon', p.oid, 'execute')          as anon,
       has_function_privilege('authenticated', p.oid, 'execute') as authenticated,
       has_function_privilege('service_role', p.oid, 'execute')  as service_role
  from pg_proc p
 where p.pronamespace='public'::regnamespace
   and p.proname in ('returns_save_form_check','returns_set_form_check_active','returns_form_check_field_options',
                     'returns_config_scope_require','returns_form_check_fields')
 order by 1;
rollback;
