-- Fix 12 of 12 - Stress scenarios (PRU-22): verification.
--
-- ============================================================================================
-- SECTION 0 - RUN BEFORE ACCEPTING. READ-ONLY. Changes nothing.
-- Each statement can be run on its own against the app.
-- ============================================================================================
-- 0a. NAME CLASH. Fix 12 only creates new objects. Any row here means the app already has an object
--     with one of the new names and accepting would fail (nothing would be replaced).
select 'table' as kind, c.relname as name from pg_class c join pg_namespace n on n.oid = c.relnamespace
 where n.nspname = 'public' and c.relname like 'prudential\_stress\_scenario%'
union all
select 'routine', p.proname from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname = 'public' and (p.proname like 'prudential\_stress\_scenario%' or p.proname like 'prudential\_stress\_run%'
        or p.proname in ('prudential_stress_eval_internal','prudential_stress_outcome_internal','prudential_stress_compute_internal',
                         'prudential_stress_threshold_at_internal','prudential_stress_return_candidates_internal',
                         'prudential_stress_shocked_reported_internal','prudential_stress_shockable_metrics',
                         'tg_prudential_stress_scenario_client_write_guard','tg_prudential_stress_run_immutable'))
 order by 1, 2;

-- 0b. MEASUREMENTS A SCENARIO MAY SHOCK (reported amounts) and the calculated ratios (cannot be shocked).
select m.code, m.name, m.unit, m.data_type,
       (m.is_calculated or exists (select 1 from public.metric_calculation_rules r where r.regulatory_metric_id = m.id and r.is_active)) as calculated
  from public.regulatory_metrics m where m.is_active order by calculated, m.code;

-- 0c. FORMULAS IN USE, and whether any takes another calculated ratio as an input (calculated in order).
select rm.code, r.version, r.expression, r.dependency_metric_codes, r.on_missing_dependency,
       exists (select 1 from unnest(r.dependency_metric_codes) d
                join public.regulatory_metrics m2 on m2.code = d
               where m2.is_calculated) as uses_a_calculated_input
  from public.metric_calculation_rules r join public.regulatory_metrics rm on rm.id = r.regulatory_metric_id
 where r.is_active order by rm.code, r.version desc;

-- 0d. THRESHOLDS IN FORCE TODAY (regulator time zone) - what a run would judge against.
select t.metric_key, t.label, s.name as sector, x.comparator, x.warn_value, x.breach_value, x.threshold_version
  from public.prudential_thresholds t
  left join public.sectors s on s.id = t.sector_id
  left join lateral public.prudential_resolve_threshold(t.metric_key, t.sector_id, public.returns_local_today()) x on true
 where t.is_active order by t.metric_key, sector nulls first;

-- 0e. INSTITUTIONS WITH NO ACCEPTED RETURN (a run is refused for these) - count only.
select count(*) filter (where not has_accepted) as institutions_without_accepted_return, count(*) as institutions
  from (select l.id, exists (select 1 from public.return_filings f join public.return_filing_versions v on v.return_filing_id = f.id
                              where f.entity_id = l.id and f.status <> 'WITHDRAWN' and v.status = 'ACCEPTED') as has_accepted
          from public.licensees l) q;

-- 0f. INSTITUTIONS WITH NO REGULATOR ON RECORD (every run is refused REGULATOR_MISMATCH for these).
select l.id, l.name from public.licensees l
 where cardinality(public.sec_entity_regulators(l.id)) = 0 order by l.name limit 200;

-- 0g. WHO CAN DRAFT / APPROVE (manage_config) AND WHO CAN RUN (edit). Fewer than two people with
--     manage_config for a regulator means nobody can approve a scenario there.
select p.full_name, p.email,
       public.has_permission(p.id,'prudential_supervision','manage_config') as can_draft_and_approve,
       public.has_permission(p.id,'prudential_supervision','edit') as can_run,
       public.is_super_admin(p.id) as super_administrator,
       public.user_regulator_scope_for(p.id,'prudential_supervision','manage_config') as regulators_managed
  from public.profiles p
 where public.is_internal_staff(p.id)
   and (public.has_permission(p.id,'prudential_supervision','manage_config')
        or public.has_permission(p.id,'prudential_supervision','edit') or public.is_super_admin(p.id))
 order by p.full_name;

-- 0h. INSTITUTIONS FILING MORE THAN ONE TYPE OF RETURN WITH AN ACCEPTED FILING (the officer must choose).
select l.name, count(distinct f.return_definition_id) as return_types
  from public.licensees l join public.return_filings f on f.entity_id = l.id and f.status <> 'WITHDRAWN'
  join public.return_filing_versions v on v.return_filing_id = f.id and v.status = 'ACCEPTED'
 group by l.name having count(distinct f.return_definition_id) > 1 order by l.name;

-- ============================================================================================
-- SECTION 1 - ISOLATED DRAFT ONLY. One transaction, rolled back. Needs the QA-F1 personas and the
-- Fix 12 fixtures (fix-12-fixtures.sql). Signed-in people are simulated through the request
-- claims; direct table writes as a signed-in user are tested over the API (see the access
-- evidence), because this session cannot take the signed-in database role.
-- ============================================================================================
begin;
create temp table f12(n serial, step text, result text) on commit drop;
do $$
declare
  u_admin uuid := '00000000-0000-4000-8000-000000000001';
  u_a uuid; u_b uuid; u_view uuid; u_ent uuid; u_f4 uuid;
  ei uuid := 'f4000000-0000-4000-8000-00000000000e';   -- QA-F4 Institution
  ea uuid := 'f1000000-0000-4000-8000-00000000000a';   -- QA-F1 Institution A (no regulator on record)
  rg uuid := '8dd8ac87-4e11-4a6b-8991-bf88cb03d7c3';
  d_q uuid := 'f4000000-0000-4000-8000-0000000000d1';  -- QA-F4 Quarterly Return
  d_c uuid := 'fc000000-0000-4000-8000-0000000000d2';  -- QA-F12 Capital Return
  d_s uuid := 'fc000000-0000-4000-8000-0000000000d3';  -- QA-F12 Staffing Return
  v_q uuid := 'fc000000-0000-4000-8000-0000000000e1';
  v_c uuid := 'fc000000-0000-4000-8000-0000000000e2';
  s1 uuid; s0 uuid; s2 uuid; s3 uuid; s4 uuid; s5 uuid; s1v2 uuid;
  j jsonb; t text; r1 uuid; r2 uuid; r3 uuid; r4 uuid; n int;
  before_rows text; before_side text; other_sector uuid; thr uuid; rs uuid;
begin
  select id into u_a    from auth.users where email='qa-f1-prudential@qa.olras.invalid';  -- manage_config + edit
  select id into u_b    from auth.users where email='qa-f1-officer@qa.olras.invalid';     -- manage_config, no edit
  select id into u_view from auth.users where email='qa-f1-viewonly@qa.olras.invalid';    -- view only
  select id into u_ent  from auth.users where email='qa-f1-entity-a@qa.olras.invalid';    -- institution user
  select id into u_f4   from auth.users where email='qa-f4-submitter@qa.olras.invalid';   -- member of QA-F4 Institution
  insert into f12(step,result) values ('P0 personas',
    format('A manage_config=%s edit=%s | B manage_config=%s edit=%s | view-only manage_config=%s edit=%s | regulator today=%s | institution regulators=%s',
      has_permission(u_a,'prudential_supervision','manage_config'), has_permission(u_a,'prudential_supervision','edit'),
      has_permission(u_b,'prudential_supervision','manage_config'), has_permission(u_b,'prudential_supervision','edit'),
      has_permission(u_view,'prudential_supervision','manage_config'), has_permission(u_view,'prudential_supervision','edit'),
      returns_local_today(), sec_entity_regulators(ei)));

  ---------------- A. Drafting ----------------
  perform set_config('request.jwt.claims', json_build_object('sub',u_a,'role','authenticated')::text, true);
  j := prudential_stress_scenario_save(jsonb_build_object('name','QA-F12 Capital and credit shock','regulator_id',rg,
        'description','QA-F12 capital falls 30 percent and bad loans rise by 50',
        'shocks', jsonb_build_array(
          jsonb_build_object('metric_code','TOTAL_CAPITAL','shock_type','percent','shock_value',-30),
          jsonb_build_object('metric_code','NON_PERFORMING_LOANS','shock_type','absolute','shock_value',50))));
  s1 := (j->>'id')::uuid;
  insert into f12(step,result) values ('A1 officer A drafts a scenario',
    format('status=%s version=%s shocks=%s', j->>'status', j->>'version',
      (select string_agg(metric_code||' '||shock_type||' '||shock_value, ', ' order by metric_code) from prudential_stress_scenario_shocks where scenario_id=s1)));
  begin perform prudential_stress_scenario_save(jsonb_build_object('name','QA-F12 ratio shock','regulator_id',rg,'shocks',
      jsonb_build_array(jsonb_build_object('metric_code','CAPITAL_ADEQUACY_RATIO','shock_type','percent','shock_value',-10)))); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f12(step,result) values ('A2 shock on a calculated ratio', t);
  begin perform prudential_stress_scenario_save(jsonb_build_object('name','QA-F12 range','regulator_id',rg,'shocks',
      jsonb_build_array(jsonb_build_object('metric_code','TOTAL_CAPITAL','shock_type','percent','shock_value',-150)))); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f12(step,result) values ('A3 percent change below -100', t);
  begin perform prudential_stress_scenario_save(jsonb_build_object('name','QA-F12 unknown','regulator_id',rg,'shocks',
      jsonb_build_array(jsonb_build_object('metric_code','NO_SUCH_CODE','shock_type','percent','shock_value',-10)))); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f12(step,result) values ('A4 unknown measurement', t);
  begin perform prudential_stress_scenario_save(jsonb_build_object('name','QA-F12 twice','regulator_id',rg,'shocks',
      jsonb_build_array(jsonb_build_object('metric_code','RWA','shock_type','percent','shock_value',10),
                        jsonb_build_object('metric_code','RWA','shock_type','absolute','shock_value',5)))); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f12(step,result) values ('A5 same measurement twice', t);
  begin perform prudential_stress_scenario_save(jsonb_build_object('name','QA-F12 no regulator')); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f12(step,result) values ('A6 no regulator given', t);
  perform set_config('request.jwt.claims', json_build_object('sub',u_view,'role','authenticated')::text, true);
  begin perform prudential_stress_scenario_save(jsonb_build_object('name','QA-F12 view only','regulator_id',rg)); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f12(step,result) values ('A7 view-only officer drafts', t);
  perform set_config('request.jwt.claims', '{"role":"anon"}', true);
  begin perform prudential_stress_scenario_save(jsonb_build_object('name','QA-F12 nobody','regulator_id',rg)); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f12(step,result) values ('A8 nobody signed in drafts', t);

  perform set_config('request.jwt.claims', json_build_object('sub',u_a,'role','authenticated')::text, true);
  begin perform prudential_stress_scenario_run(ei, s1, d_q); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f12(step,result) values ('A9 run a draft scenario', t);
  j := prudential_stress_scenario_save(jsonb_build_object('name','QA-F12 empty scenario','regulator_id',rg)); s0 := (j->>'id')::uuid;
  begin perform prudential_stress_scenario_submit(s0); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f12(step,result) values ('A10 submit with no shocks', t);
  j := prudential_stress_scenario_submit(s1);
  insert into f12(step,result) values ('A11 officer A submits', format('status=%s submitted_by=%s', j->>'status',
    (select email from auth.users where id=(j->>'submitted_by')::uuid)));
  begin perform prudential_stress_scenario_save(jsonb_build_object('name','QA-F12 changed while pending'), s1); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f12(step,result) values ('A12 change while pending approval', t);
  begin perform prudential_stress_scenario_run(ei, s1, d_q); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f12(step,result) values ('A13 run a scenario pending approval', t);

  ---------------- B. A different person approves ----------------
  begin perform prudential_stress_scenario_decide(s1, 'approve'); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f12(step,result) values ('B1 officer A approves their own scenario', t);
  begin perform prudential_stress_scenario_decide(s1, 'return', 'QA-F12 returning my own scenario'); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f12(step,result) values ('B2 officer A returns their own scenario', t);
  perform set_config('request.jwt.claims', json_build_object('sub',u_admin,'role','authenticated')::text, true);
  j := prudential_stress_scenario_save(jsonb_build_object('name','QA-F12 administrator scenario','regulator_id',rg,'shocks',
      jsonb_build_array(jsonb_build_object('metric_code','RWA','shock_type','percent','shock_value',20)))); s2 := (j->>'id')::uuid;
  perform prudential_stress_scenario_submit(s2);
  begin perform prudential_stress_scenario_decide(s2, 'approve'); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f12(step,result) values ('B3 Super Administrator approves a scenario they drafted (no exemption)', t);
  -- someone who only edited (not the creator, not the submitter)
  perform set_config('request.jwt.claims', json_build_object('sub',u_a,'role','authenticated')::text, true);
  j := prudential_stress_scenario_save(jsonb_build_object('name','QA-F12 liquidity shock','regulator_id',rg,'shocks',
      jsonb_build_array(jsonb_build_object('metric_code','LIQUID_ASSETS','shock_type','percent','shock_value',-40)))); s3 := (j->>'id')::uuid;
  perform set_config('request.jwt.claims', json_build_object('sub',u_b,'role','authenticated')::text, true);
  perform prudential_stress_scenario_save(jsonb_build_object('name','QA-F12 liquidity shock','description','QA-F12 edited by officer B'), s3);
  perform set_config('request.jwt.claims', json_build_object('sub',u_a,'role','authenticated')::text, true);
  perform prudential_stress_scenario_submit(s3);
  perform set_config('request.jwt.claims', json_build_object('sub',u_b,'role','authenticated')::text, true);
  begin perform prudential_stress_scenario_decide(s3, 'approve'); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f12(step,result) values ('B4 officer B, who only edited the draft, approves', t);
  perform set_config('request.jwt.claims', json_build_object('sub',u_admin,'role','authenticated')::text, true);
  j := prudential_stress_scenario_decide(s3, 'approve');
  insert into f12(step,result) values ('B5 a third person approves it', format('status=%s approved_by=%s', j->>'status',
    (select email from auth.users where id=(j->>'approved_by')::uuid)));
  perform set_config('request.jwt.claims', json_build_object('sub',u_view,'role','authenticated')::text, true);
  begin perform prudential_stress_scenario_decide(s1, 'approve'); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f12(step,result) values ('B6 view-only officer approves', t);
  perform set_config('request.jwt.claims', json_build_object('sub',u_b,'role','authenticated')::text, true);
  begin perform prudential_stress_scenario_decide(s1, 'return', 'short'); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f12(step,result) values ('B7 return with a short reason', t);
  j := prudential_stress_scenario_decide(s1, 'return', 'QA-F12 add the description of the credit shock');
  insert into f12(step,result) values ('B8 officer B returns with a reason', format('status=%s reason=%s', j->>'status', j->>'return_reason'));
  perform set_config('request.jwt.claims', json_build_object('sub',u_a,'role','authenticated')::text, true);
  j := prudential_stress_scenario_save(jsonb_build_object('name','QA-F12 Capital and credit shock',
        'description','QA-F12 capital falls 30 percent; non-performing loans rise by 50'), s1);
  insert into f12(step,result) values ('B9 officer A corrects the returned scenario', format('status=%s shocks kept=%s', j->>'status',
    (select count(*) from prudential_stress_scenario_shocks where scenario_id=s1)));
  perform prudential_stress_scenario_submit(s1);
  perform set_config('request.jwt.claims', json_build_object('sub',u_b,'role','authenticated')::text, true);
  j := prudential_stress_scenario_decide(s1, 'approve');
  insert into f12(step,result) values ('B10 officer B approves', format('status=%s approved_by=%s', j->>'status',
    (select email from auth.users where id=(j->>'approved_by')::uuid)));
  begin perform prudential_stress_scenario_decide(s1, 'approve'); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f12(step,result) values ('B11 approve an already approved scenario', t);

  ---------------- C. Running ----------------
  begin perform prudential_stress_scenario_run(ei, s1, d_q); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f12(step,result) values ('C1 officer B (manage_config, no edit) runs', t);
  perform set_config('request.jwt.claims', json_build_object('sub',u_view,'role','authenticated')::text, true);
  begin perform prudential_stress_scenario_run(ei, s1, d_q); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f12(step,result) values ('C2 view-only officer runs', t);
  perform set_config('request.jwt.claims', json_build_object('sub',u_a,'role','authenticated')::text, true);
  begin perform prudential_stress_scenario_run(ei, s1); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f12(step,result) values ('C3 run without choosing a return type (institution files three)', t);
  begin perform prudential_stress_scenario_run(ei, s1, d_s); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f12(step,result) values ('C4 run on the staffing return (reports nothing the scenario shocks)', t);
  begin perform prudential_stress_scenario_run(ei, s1, gen_random_uuid()); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f12(step,result) values ('C5 run on a return type with no accepted filing', t);
  insert into f12(step,result) values ('C6 return types offered for this scenario',
    (select string_agg((x->>'name')||' ('||(x->>'shocked_reported')||' shocked)', ', ' order by x->>'name')
       from jsonb_array_elements(prudential_stress_run_return_options(ei, s1)) x));
  begin perform prudential_stress_scenario_run(ea, s1, null); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f12(step,result) values ('C7 run on an institution of another regulator', t);

  select md5(string_agg(md5(mv::text), '' order by mv.id)) || ' rows=' || count(*) into before_rows
    from return_metric_values mv where mv.entity_id = ei;
  select format('breaches=%s alerts=%s stress events=%s actions=%s notifications=%s risk of record=%s filing versions=%s',
      (select count(*) from return_threshold_breaches), (select count(*) from prudential_ewi_alerts),
      (select count(*) from prudential_stress_events), (select count(*) from prudential_actions),
      (select count(*) from notification_event_queue), (select count(*) from prudential_risk_of_record),
      (select md5(string_agg(md5(v::text), '' order by v.id)) from return_filing_versions v)) into before_side;

  j := prudential_stress_scenario_run(ei, s1, d_q); r1 := (j->>'id')::uuid;
  insert into f12(step,result) values ('C8 officer A runs on the quarterly return',
    format('run %s | return=%s v%s period end=%s | thresholds as of %s changed=%s', j->>'run_number',
      j->'inputs'->'return'->>'filing_reference', j->'inputs'->'return'->>'version_number', j->>'period_end',
      j->>'threshold_date', j->>'thresholds_changed'));
  insert into f12(step,result) values ('C9 amounts: reported -> shocked',
    (select string_agg(format('%s %s -> %s%s', x->>'code', x->>'reported', x->>'shocked',
        coalesce(' ('||(x->>'shock_type')||' '||(x->>'shock_value')||')','')), ' | ' order by x->>'code')
       from jsonb_array_elements(j->'results'->'amounts') x));
  insert into f12(step,result) values ('C10 ratios: baseline -> shocked, outcome',
    (select string_agg(format('%s %s -> %s [%s -> %s]', x->>'code',
        round((x->'baseline'->>'value')::numeric, 4), round((x->'shocked'->>'value')::numeric, 4),
        coalesce(x->>'baseline_outcome','no threshold'), coalesce(x->>'shocked_outcome','no threshold')), ' | ' order by x->>'code')
       from jsonb_array_elements(j->'results'->'ratios') x));
  insert into f12(step,result) values ('C11 threshold stored with the run',
    (select format('%s: threshold_id set=%s version=%s version_id set=%s comparator=%s warn=%s breach=%s', k,
        (v->>'threshold_id') is not null, v->>'version', (v->>'version_id') is not null, v->>'comparator', v->>'warn_value', v->>'breach_value')
       from jsonb_each(j->'inputs'->'thresholds') as e(k, v) limit 1));
  select count(*) into n
    from jsonb_array_elements(j->'results'->'ratios') x
    join regulatory_metrics m on m.code = x->>'code'
    join return_metric_values mv on mv.regulatory_metric_id = m.id and mv.return_filing_version_id = v_q
   where mv.source_kind = 'CALCULATED'
     and (x->'baseline'->>'value')::numeric is distinct from mv.value_numeric;
  insert into f12(step,result) values ('C12 baseline equals the ratios stored on the return',
    format('ratios compared=%s differing=%s', (select count(*) from return_metric_values where return_filing_version_id=v_q and source_kind='CALCULATED'), n));
  insert into f12(step,result) values ('C13 return figures unchanged by the run',
    case when before_rows = (select md5(string_agg(md5(mv::text), '' order by mv.id)) || ' rows=' || count(*)
                               from return_metric_values mv where mv.entity_id = ei) then 'unchanged' else 'CHANGED' end);
  insert into f12(step,result) values ('C14 no breach, alert, stress event, action, notification, rating or filing version created',
    case when before_side = format('breaches=%s alerts=%s stress events=%s actions=%s notifications=%s risk of record=%s filing versions=%s',
      (select count(*) from return_threshold_breaches), (select count(*) from prudential_ewi_alerts),
      (select count(*) from prudential_stress_events), (select count(*) from prudential_actions),
      (select count(*) from notification_event_queue), (select count(*) from prudential_risk_of_record),
      (select md5(string_agg(md5(v::text), '' order by v.id)) from return_filing_versions v)) then 'unchanged: '||split_part(before_side,' filing',1) else 'CHANGED' end);

  j := prudential_stress_scenario_run(ei, s1, d_c); r2 := (j->>'id')::uuid;
  insert into f12(step,result) values ('C15 second run, capital return',
    format('run %s | %s', j->>'run_number',
      (select string_agg(format('%s %s -> %s [%s -> %s]', x->>'code',
        round((x->'baseline'->>'value')::numeric, 4), round((x->'shocked'->>'value')::numeric, 4),
        coalesce(x->>'baseline_outcome','no threshold'), coalesce(x->>'shocked_outcome','no threshold')), ' | ')
         from jsonb_array_elements(j->'results'->'ratios') x)));
  insert into f12(step,result) values ('C16 shock on a measurement the return does not report',
    (select string_agg((x->>'code')||': '||(x->>'reason'), ', ') from jsonb_array_elements(j->'results'->'shocks_not_applied') x));
  begin update prudential_stress_scenario_runs set results = '{}'::jsonb where id = r1; t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f12(step,result) values ('C17 change a stored run (even with owner rights)', t);
  begin delete from prudential_stress_scenario_runs where id = r1; t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f12(step,result) values ('C18 delete a stored run (even with owner rights)', t);
  j := prudential_stress_run_verify(r1);
  insert into f12(step,result) values ('C19 check reproduction of run 1', format('matches=%s', j->>'matches'));

  ---------------- D. Reproducible after formulas and thresholds change; current thresholds are used ----------------
  select threshold_id into thr from prudential_resolve_threshold('CAPITAL_ADEQUACY_RATIO', (select sector_id from licensees where id=ei), returns_local_today());
  insert into prudential_threshold_versions(threshold_id, version, warn_value, breach_value, comparator, effective_from, effective_to, published_by)
  values (thr, 99, 13, 9, '>=', returns_local_today(), returns_local_today() + 20, u_admin);
  insert into f12(step,result) values ('D1 a different threshold version is put in force for today only (period end keeps the earlier one)',
    (select format('today: v%s warn=%s breach=%s | at period end: v%s warn=%s breach=%s',
        a.threshold_version, a.warn_value, a.breach_value, b.threshold_version, b.warn_value, b.breach_value)
       from prudential_resolve_threshold('CAPITAL_ADEQUACY_RATIO', (select sector_id from licensees where id=ei), returns_local_today()) a,
            prudential_resolve_threshold('CAPITAL_ADEQUACY_RATIO', (select sector_id from licensees where id=ei), date '2027-03-31') b));
  j := prudential_stress_scenario_run(ei, s1, d_q); r3 := (j->>'id')::uuid;
  insert into f12(step,result) values ('D2 a new run judges against today''s thresholds and carries the note',
    format('run %s | thresholds_changed=%s | judged v%s warn=%s | stored for reference at period end v%s warn=%s | CAR %s',
      j->>'run_number', j->>'thresholds_changed',
      j->'inputs'->'thresholds'->'CAPITAL_ADEQUACY_RATIO'->>'version', j->'inputs'->'thresholds'->'CAPITAL_ADEQUACY_RATIO'->>'warn_value',
      j->'inputs'->'thresholds_at_period_end'->'CAPITAL_ADEQUACY_RATIO'->>'version', j->'inputs'->'thresholds_at_period_end'->'CAPITAL_ADEQUACY_RATIO'->>'warn_value',
      (select format('%s -> %s [%s -> %s]', round((x->'baseline'->>'value')::numeric,4), round((x->'shocked'->>'value')::numeric,4), x->>'baseline_outcome', x->>'shocked_outcome')
         from jsonb_array_elements(j->'results'->'ratios') x where x->>'code'='CAPITAL_ADEQUACY_RATIO')));
  insert into metric_calculation_rules(regulatory_metric_id, version, expression, dependency_metric_codes, on_missing_dependency, is_active)
  select regulatory_metric_id, version + 50, '(TOTAL_CAPITAL / RWA) * 200', dependency_metric_codes, on_missing_dependency, true
    from metric_calculation_rules r join regulatory_metrics m on m.id = r.regulatory_metric_id
   where m.code = 'CAPITAL_ADEQUACY_RATIO' and r.is_active order by version desc limit 1;
  j := prudential_stress_scenario_run(ei, s1, d_q); r4 := (j->>'id')::uuid;
  insert into f12(step,result) values ('D3 after the formula is changed a new run uses the new formula',
    (select format('run %s | CAR baseline %s (formula %s)', j->>'run_number', round((x->'baseline'->>'value')::numeric,4), x->>'expression')
       from jsonb_array_elements(j->'results'->'ratios') x where x->>'code'='CAPITAL_ADEQUACY_RATIO'));
  insert into f12(step,result) values ('D4 earlier runs still reproduce from their stored inputs',
    format('run 1 matches=%s | run 2 matches=%s | run 3 matches=%s',
      prudential_stress_run_verify(r1)->>'matches', prudential_stress_run_verify(r2)->>'matches', prudential_stress_run_verify(r3)->>'matches'));
  insert into f12(step,result) values ('D5 run 1 kept its own threshold and no note',
    (select format('thresholds_changed=%s judged v%s warn=%s', r.thresholds_changed,
        r.inputs->'thresholds'->'CAPITAL_ADEQUACY_RATIO'->>'version', r.inputs->'thresholds'->'CAPITAL_ADEQUACY_RATIO'->>'warn_value')
       from prudential_stress_scenario_runs r where r.id = r1));

  ---------------- E. Missing input, sector, versions, retire ----------------
  insert into return_metric_values(return_filing_version_id, entity_id, regulatory_metric_id, reporting_period_id, value_numeric, availability, availability_reason, source_kind)
  select v_c, ei, m.id, 'fc000000-0000-4000-8000-0000000000b2', x.val, x.av, case when x.av <> 'AVAILABLE' then 'QA-F12 not reported' end, 'REPORTED'
    from (values ('NON_PERFORMING_LOANS', 10::numeric, 'AVAILABLE'), ('GROSS_LOANS', null::numeric, 'NOT_AVAILABLE')) x(code, val, av)
    join regulatory_metrics m on m.code = x.code;
  j := prudential_stress_scenario_run(ei, s1, d_c);
  insert into f12(step,result) values ('E1 a ratio whose input was not reported',
    (select format('%s baseline=%s (%s, missing %s) shocked=%s outcome=%s', x->>'code', x->'baseline'->>'availability',
        x->'baseline'->>'reason', x->'baseline'->>'missing_input', x->'shocked'->>'availability', coalesce(x->>'shocked_outcome','no threshold'))
       from jsonb_array_elements(j->'results'->'ratios') x where x->>'code'='NPL_RATIO'));

  select id into other_sector from sectors where regulator_id = rg and id <> (select sector_id from licensees where id=ei) limit 1;
  perform set_config('request.jwt.claims', json_build_object('sub',u_admin,'role','authenticated')::text, true);
  j := prudential_stress_scenario_save(jsonb_build_object('name','QA-F12 other sector scenario','regulator_id',rg,'sector_id',other_sector,'shocks',
      jsonb_build_array(jsonb_build_object('metric_code','TOTAL_CAPITAL','shock_type','percent','shock_value',-10)))); s4 := (j->>'id')::uuid;
  perform prudential_stress_scenario_submit(s4);
  perform set_config('request.jwt.claims', json_build_object('sub',u_b,'role','authenticated')::text, true);
  perform prudential_stress_scenario_decide(s4, 'approve');
  perform set_config('request.jwt.claims', json_build_object('sub',u_a,'role','authenticated')::text, true);
  begin perform prudential_stress_scenario_run(ei, s4, d_q); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f12(step,result) values ('E2 run a scenario made for another sector', t);
  insert into f12(step,result) values ('E3 scenarios offered for the institution',
    (select string_agg(x->>'name', ', ' order by x->>'name') from jsonb_array_elements(prudential_stress_scenarios_for_entity(ei)) x));
  begin perform prudential_stress_scenario_save(jsonb_build_object('name','QA-F12 wrong sector','regulator_id',rg,'sector_id',gen_random_uuid())); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f12(step,result) values ('E4 scenario for a sector that is not the regulator''s', t);

  j := prudential_stress_scenario_save(jsonb_build_object('name','QA-F12 Capital and credit shock','shocks',
      jsonb_build_array(jsonb_build_object('metric_code','TOTAL_CAPITAL','shock_type','percent','shock_value',-50))), s1);
  s1v2 := (j->>'id')::uuid;
  insert into f12(step,result) values ('E5 changing an approved scenario creates a new draft version',
    format('new version=%s status=%s | version 1 status=%s shocks unchanged=%s', j->>'version', j->>'status',
      (select status from prudential_stress_scenarios where id=s1),
      (select string_agg(metric_code||' '||shock_value, ', ' order by metric_code) from prudential_stress_scenario_shocks where scenario_id=s1)));
  begin perform prudential_stress_scenario_save(jsonb_build_object('name','QA-F12 Capital and credit shock'), s1); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f12(step,result) values ('E6 a second unapproved version of the same scenario', t);
  j := prudential_stress_scenario_run(ei, s1, d_q);
  insert into f12(step,result) values ('E7 version 1 still runs while version 2 is unapproved', format('run %s scenario version=%s', j->>'run_number', j->>'scenario_version'));
  perform prudential_stress_scenario_submit(s1v2);
  perform set_config('request.jwt.claims', json_build_object('sub',u_b,'role','authenticated')::text, true);
  perform prudential_stress_scenario_decide(s1v2, 'approve');
  insert into f12(step,result) values ('E8 version 2 approved by officer B',
    (select string_agg(format('v%s %s%s', version, status, coalesce(' ('||retire_reason||')','')), ' | ' order by version)
       from prudential_stress_scenarios where scenario_key = (select scenario_key from prudential_stress_scenarios where id=s1)));
  perform set_config('request.jwt.claims', json_build_object('sub',u_a,'role','authenticated')::text, true);
  begin perform prudential_stress_scenario_run(ei, s1, d_q); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f12(step,result) values ('E9 run the replaced version 1', t);
  insert into f12(step,result) values ('E10 run 1 (made with version 1) still reproduces', prudential_stress_run_verify(r1)->>'matches');
  begin perform prudential_stress_scenario_retire(s1v2, 'short'); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f12(step,result) values ('E11 retire with a short reason', t);
  j := prudential_stress_scenario_retire(s1v2, 'QA-F12 scenario no longer used');
  begin perform prudential_stress_scenario_run(ei, s1v2, d_q); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f12(step,result) values ('E12 run a retired scenario', t);

  ---------------- F. Scope and who may read ----------------
  -- officer A's role is narrowed, inside this transaction only, to another institution
  begin
    select sc.id into rs
      from sec_user_roles ur join sec_role_permissions rp on rp.role_id = ur.role_id
      join sec_permissions p on p.id = rp.permission_id join sec_modules m on m.id = p.module_id
      join sec_role_scopes sc on sc.role_id = ur.role_id and sc.module_id = m.id
     where ur.user_id = u_a and m.key = 'prudential_supervision' and p.key = 'edit' limit 1;
    update sec_role_scopes set scope_type_id = (select id from sec_scope_types where key='institution') where id = rs;
    delete from sec_role_scope_values where role_scope_id = rs;
    insert into sec_role_scope_values(role_scope_id, value_kind, value_id) values (rs, 'institution', ea);
    insert into f12(step,result) values ('F1 officer A narrowed to another institution (this transaction only)',
      format('edit permission=%s scoped edit on QA-F4=%s', has_permission(u_a,'prudential_supervision','edit'),
        has_scoped_permission(u_a,'prudential_supervision','edit', ei, (select sector_id from licensees where id=ei), null::uuid)));
    begin perform prudential_stress_scenario_run(ei, s3, d_q); t := 'NOT REFUSED';
    exception when others then t := sqlstate||' '||sqlerrm; end;
    insert into f12(step,result) values ('F2 officer with edit but not scoped to the institution runs', t);
  exception when others then
    insert into f12(step,result) values ('F1 officer A narrowed to another institution', 'FIXTURE NOT POSSIBLE: '||sqlstate||' '||sqlerrm);
  end;

  perform set_config('request.jwt.claims', json_build_object('sub',u_ent,'role','authenticated')::text, true);
  begin perform prudential_stress_scenarios_list(); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f12(step,result) values ('F3 institution user lists scenarios', t);
  perform set_config('request.jwt.claims', json_build_object('sub',u_f4,'role','authenticated')::text, true);
  begin perform prudential_stress_scenario_runs_list(ei); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f12(step,result) values ('F4 member of the institution lists its runs', t);
  begin perform prudential_stress_run_get(r1); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f12(step,result) values ('F5 member of the institution opens a run', t);
  begin perform prudential_stress_run_verify(r1); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f12(step,result) values ('F6 member of the institution checks a run', t);
  begin perform prudential_stress_scenarios_for_entity(ei); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f12(step,result) values ('F7 member of the institution lists scenarios for it', t);
  insert into f12(step,result) values ('F8 read rule for institution users',
    format('scenario reader: institution user=%s member=%s | run reader: institution user=%s member=%s | view-only officer on scenarios=%s',
      prudential_stress_scenario_can_read(u_ent), prudential_stress_scenario_can_read(u_f4),
      prudential_stress_run_can_read(u_ent, ei), prudential_stress_run_can_read(u_f4, ei), prudential_stress_scenario_can_read(u_view)));
  insert into f12(step,result) values ('F9 audit entries written',
    (select string_agg(a||'='||c, ', ' order by a) from (
       select action as a, count(*) as c from audit_logs where action like 'prudential_stress_scenario%' group by action) q));
end $$;
select n, step, result from f12 order by n;
rollback;
