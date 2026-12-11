-- Fix 6 of 12 - Prudential detection: verification.
--
-- ============================================================================================
-- SECTION 0 - RUN BEFORE ACCEPTING. READ-ONLY. Changes nothing.
-- Each statement can be run on its own against the app.
-- ============================================================================================
-- 0a. Breaches or early-warning alerts that already have more than one open supervisory action.
--     An empty result means the one-open-action index installs on acceptance. Any row here means
--     the index is skipped (the migration still succeeds and the routine check stays active).
select a.source_type, a.source_id, count(*) as open_actions,
       string_agg(a.action_reference, ', ' order by a.created_at) as action_references
  from public.prudential_actions a
 where a.source_id is not null
   and a.source_type in ('return_breach', 'ewi_alert')
   and a.status not in ('completed', 'waived', 'cancelled')
 group by a.source_type, a.source_id
having count(*) > 1;

-- 0b. Institutions the daily sweep will skip because they have no accepted filing
--     (today the sweep also evaluates their submitted, unaccepted filings).
select l.id, l.name,
       (select count(*) from public.return_filings f
          join public.return_filing_versions v on v.return_filing_id = f.id
         where f.entity_id = l.id and v.status in ('SUBMITTED', 'UNDER_REVIEW')) as unaccepted_versions
  from public.licensees l
 where not exists (select 1 from public.return_filings f
                     join public.return_filing_versions v on v.return_filing_id = f.id and v.status = 'ACCEPTED'
                    where f.entity_id = l.id and coalesce(f.status, '') <> 'WITHDRAWN')
   and exists (select 1 from public.return_filings f where f.entity_id = l.id)
 order by l.name;

-- 0c. Active thresholds that use "between" / "outside" without an upper value. After Fix 6 these
--     are reported as "not evaluated: threshold missing upper value" until the value is entered.
select t.id, t.metric_key, t.label, t.comparator, t.breach_value, t.upper_value
  from public.prudential_thresholds t
 where t.is_active and t.comparator in ('between', 'outside') and t.upper_value is null;

-- 0d. AFTER ACCEPTING: which of the two guarded indexes exist (2 rows = both installed).
select indexname from pg_indexes
 where schemaname = 'public'
   and indexname in ('prudential_actions_open_source_uq', 'prudential_escalations_breach_uq');

-- ============================================================================================
-- SECTION 1 - behaviour checks. ISOLATED DRAFT DATABASE ONLY. One transaction, ROLLED BACK.
-- Uses the committed synthetic Fix 1 fixtures (QA-F1 Institution A / B, submitted Q2 filings).
-- Thresholds, metric values and personas are created inside the transaction and rolled back.
-- ============================================================================================
\set ON_ERROR_STOP on
begin;
create temp table f6(n serial, step text, result text) on commit drop;
do $$
declare
  u_admin uuid := '00000000-0000-4000-8000-000000000001';
  ea uuid := 'f1000000-0000-4000-8000-00000000000a';
  eb uuid := 'f1000000-0000-4000-8000-00000000000b';
  fa uuid := 'f1000000-0000-4000-8000-0000000000a4';
  va uuid := 'f1000000-0000-4000-8000-0000000000a6';
  vb uuid := 'f1000000-0000-4000-8000-0000000000b6';
  pa uuid := 'f1000000-0000-4000-8000-0000000000a2';
  pb uuid := 'f1000000-0000-4000-8000-0000000000b2';
  m_car uuid; m_liq uuid; m_npl uuid; m_cir uuid; m_loss uuid;
  t_car uuid; v2 uuid; b_car uuid; b_car2 uuid; alert uuid; rule uuid;
  j jsonb; t text; n int; x record; q0 int; act public.prudential_actions;
begin
  select id into m_car  from regulatory_metrics where code='CAPITAL_ADEQUACY_RATIO';
  select id into m_liq  from regulatory_metrics where code='LIQUIDITY_RATIO';
  select id into m_npl  from regulatory_metrics where code='NPL_RATIO';
  select id into m_cir  from regulatory_metrics where code='COST_INCOME_RATIO';
  select id into m_loss from regulatory_metrics where code='LOSS_RATIO';

  ---------------- A. PRU-13 shared comparator rule ----------------
  for x in
    select * from (values
      ('>= 8, value 6',            '>=', 6::numeric, 10::numeric, 8::numeric, null::numeric, 'breach'),
      ('>= warn 10, value 9',      '>=', 9, 10, 8, null, 'warn'),
      ('>= 8, value 12',           '>=', 12, 10, 8, null, null),
      ('<= 10, value 12',          '<=', 12, 5, 10, null, 'breach'),
      ('<= warn 5, value 7',       '<=', 7, 5, 10, null, 'warn'),
      ('>  8, value 8',            '>',  8, null, 8, null, 'breach'),
      ('<  8, value 8',            '<',  8, null, 8, null, 'breach'),
      ('=  8, value 9',            '=',  9, null, 8, null, 'breach'),
      ('=  8, value 8',            '=',  8, null, 8, null, null),
      ('between 20-60, value 75',  'between', 75, null, 20, 60, 'breach'),
      ('between 20-60, value 10',  'between', 10, null, 20, 60, 'breach'),
      ('between 20-60, value 40',  'between', 40, null, 20, 60, null),
      ('between 20-60 warn 30, value 25', 'between', 25, 30, 20, 60, 'warn'),
      ('between, no upper value',  'between', 40, null, 20, null, 'not_evaluated_missing_upper'),
      ('outside 20-60, value 40',  'outside', 40, null, 20, 60, 'breach'),
      ('outside 20-60, value 75',  'outside', 75, null, 20, 60, null),
      ('outside, no upper value',  'outside', 40, null, 20, null, 'not_evaluated_missing_upper'),
      ('unknown comparator',       '~',  1, 2, 3, null, null)
    ) c(label, cmp, val, warn, breach, upper, expected)
  loop
    t := prudential_threshold_level(x.cmp, x.val, x.warn, x.breach, x.upper);
    insert into f6(step,result) values ('A comparator: '||x.label,
      format('%s (expected %s) %s', coalesce(t,'none'), coalesce(x.expected,'none'),
             case when t is not distinct from x.expected then 'OK' else 'MISMATCH' end));
  end loop;

  ---------------- fixtures (rolled back) ----------------
  insert into prudential_thresholds(metric_key,label,comparator,warn_value,breach_value,upper_value,effective_from) values
    ('CAPITAL_ADEQUACY_RATIO','QA-F6 capital adequacy minimum','>=',10,8,null,'2020-01-01'),
    ('LIQUIDITY_RATIO','QA-F6 liquidity band','between',null,20,60,'2020-01-01'),
    ('NPL_RATIO','QA-F6 non-performing loans ceiling','<=',5,10,null,'2020-01-01'),
    ('COST_INCOME_RATIO','QA-F6 cost income band without upper value','between',null,30,null,'2020-01-01'),
    ('LOSS_RATIO','QA-F6 loss ratio band','between',null,40,80,'2020-01-01');
  select id into t_car from prudential_thresholds where label='QA-F6 capital adequacy minimum';
  insert into return_metric_values(return_filing_version_id,entity_id,regulatory_metric_id,reporting_period_id,value_numeric) values
    (va,ea,m_car,pa,6), (va,ea,m_liq,pa,75), (va,ea,m_npl,pa,7), (va,ea,m_cir,pa,50), (va,ea,m_loss,pa,55),
    (vb,eb,m_car,pb,6);
  select count(*) into q0 from notification_event_queue;

  ---------------- B. accept the return: detection runs automatically ----------------
  perform set_config('request.jwt.claims', json_build_object('sub',u_admin,'role','authenticated')::text, true);
  begin perform returns_review_filing(va,'START_REVIEW',null); t := 'review started'; exception when others then t := 'REFUSED '||sqlstate||' '||sqlerrm; end;
  insert into f6(step,result) values ('B1 start review (normal command)', t);
  begin perform returns_review_filing(va,'ACCEPT',null); t := 'accepted'; exception when others then t := 'REFUSED '||sqlstate||' '||sqlerrm; end;
  insert into f6(step,result) values ('B2 accept the return (normal command)', t);
  perform set_config('request.jwt.claims', '', true);

  select string_agg(format('%s/%s new_breaches=%s new_warnings=%s carried=%s not_evaluated=%s engine=%s%s',
           r.trigger_kind, r.status, r.breaches_created, r.warnings_created,
           r.result->>'carried_forward', r.result->>'not_evaluated', r.engine_version,
           coalesce(' ERROR '||r.error_detail,'')), ' | ') into t
    from prudential_detection_runs r where r.return_filing_version_id = va;
  insert into f6(step,result) values ('B3 detection run recorded by the acceptance itself (expected 1 completed run: 2 breaches, 1 warning, 1 not evaluated)', coalesce(t,'NO RUN'));
  select string_agg(format('%s %s value=%s', b.metric_key, b.level, b.value), ' | ' order by b.metric_key) into t
    from return_threshold_breaches b where b.return_filing_version_id = va;
  insert into f6(step,result) values ('B4 breach records (expected CAR breach, LIQUIDITY breach via between, NPL warn)', coalesce(t,'none'));
  select string_agg(format('%s: %s', e->>'metric', e->>'outcome'), ' | ' order by e->>'metric') into t
    from prudential_detection_runs r, jsonb_array_elements(r.result->'evaluations') e where r.return_filing_version_id = va;
  insert into f6(step,result) values ('B5 evaluations (COST_INCOME not evaluated: missing upper value; LOSS within tolerance)', t);
  insert into f6(step,result) values ('B6 after acceptance: breaches / links / breach escalations / current list',
    format('%s / %s / %s / %s (expected 3 / 3 / 2 / 3)',
      (select count(*) from return_threshold_breaches where return_filing_version_id=va),
      (select count(*) from prudential_breach_run_links k join return_threshold_breaches b on b.id=k.breach_id where b.return_filing_version_id=va),
      (select count(*) from prudential_escalations where entity_id=ea and related_type='breach' and escalation_type='threshold_breach'),
      (select count(*) from v_prudential_current_breaches where entity_id=ea)));
  select string_agg(format('%s x%s', q.event_key, q.c), ' | ' order by q.event_key) into t
    from (select event_key, count(*) c from notification_event_queue
           where payload->>'entity_id' = ea::text and event_key like 'prudential%' group by 1) q;
  insert into f6(step,result) values ('B7 notices queued (expected breach notice x3; early-warning notice x1 for the warn level - PRU-28)', coalesce(t,'none'));
  select format('status=%s priority=%s linked_to=%s hub_entry=%s reason=%s', e.status, e.priority, e.related_type, e.escalation_id is not null, e.reason) into t
    from prudential_escalations e where e.entity_id=ea and e.related_type='breach' and e.evidence->>'metric_code'='CAPITAL_ADEQUACY_RATIO';
  insert into f6(step,result) values ('B8 escalation opened for the capital breach', coalesce(t,'none'));
  insert into f6(step,result) values ('B9 escalation audit entries (expected 2)',
    (select count(*)::text from compliance_audit_logs a where a.object_type='prudential_escalation'
       and a.object_id in (select e.id::text from prudential_escalations e where e.entity_id=ea and e.related_type='breach')));

  ---------------- C. PRU-12 run detection again, twice ----------------
  select count(*) into n from notification_event_queue;
  j := _prudential_canonical_detect_run(va,'manual_sweep',null);
  insert into f6(step,result) values ('C1 second run result (expected 0 new, 3 carried forward)',
    format('new_breaches=%s new_warnings=%s carried_forward=%s not_evaluated=%s', j->>'breaches_created', j->>'warnings_created', j->>'carried_forward', j->>'not_evaluated'));
  j := _prudential_canonical_detect_run(va,'scheduled_sweep',null);
  insert into f6(step,result) values ('C2 third run result (expected 0 new, 3 carried forward)',
    format('new_breaches=%s new_warnings=%s carried_forward=%s', j->>'breaches_created', j->>'warnings_created', j->>'carried_forward'));
  insert into f6(step,result) values ('C3 after three runs: breaches / links / breach escalations / current list / new notices',
    format('%s / %s / %s / %s / %s (expected 3 / 9 / 2 / 3 / 0)',
      (select count(*) from return_threshold_breaches where return_filing_version_id=va),
      (select count(*) from prudential_breach_run_links k join return_threshold_breaches b on b.id=k.breach_id where b.return_filing_version_id=va),
      (select count(*) from prudential_escalations where entity_id=ea and related_type='breach'),
      (select count(*) from v_prudential_current_breaches where entity_id=ea),
      (select count(*) from notification_event_queue) - n));
  insert into f6(step,result) values ('C4 REQUESTED TEST: capital ratio below threshold, detection run three times',
    format('breach records=%s, escalations=%s (expected exactly 1 and 1)',
      (select count(*) from return_threshold_breaches where return_filing_version_id=va and regulatory_metric_id=m_car),
      (select count(*) from prudential_escalations where entity_id=ea and related_type='breach' and evidence->>'metric_code'='CAPITAL_ADEQUACY_RATIO')));
  select b.id into b_car from return_threshold_breaches b where b.return_filing_version_id=va and regulatory_metric_id=m_car;
  insert into f6(step,result) values ('C5 the breach keeps its first run ("first detected in")',
    (select (b.detection_run_id = (select r.id from prudential_detection_runs r where r.return_filing_version_id=va order by r.started_at limit 1))::text
       from return_threshold_breaches b where b.id=b_car));
  begin update return_threshold_breaches set notified=true where id=b_car; t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f6(step,result) values ('C6 breach record still locked against any update', t);
  insert into f6(step,result) values ('C7 risk score count: current, unacknowledged, breach level, by institution (PRU-19)',
    format('%s (expected 2; the warning is not counted)',
      (select count(*) from v_prudential_current_breaches where entity_id=ea and level='breach' and acknowledged_at is null)));

  ---------------- D. a changed threshold is a different breach ----------------
  -- fixture only: a new threshold version (7 instead of 8) is published for the same period
  perform set_config('app.version_maintenance','on',true);
  update prudential_thresholds set breach_value=7 where id=t_car;
  perform set_config('app.version_maintenance','off',true);
  j := _prudential_canonical_detect_run(va,'manual_sweep',null);
  insert into f6(step,result) values ('D1 run after the capital threshold changed (expected 1 new, 2 carried forward)',
    format('new_breaches=%s carried_forward=%s', j->>'breaches_created', j->>'carried_forward'));
  insert into f6(step,result) values ('D2 capital breach records / current capital breaches / open capital escalations',
    format('%s / %s / %s (expected 2 / 1 / 1: no second escalation while one is open for the same period and metric)',
      (select count(*) from return_threshold_breaches where return_filing_version_id=va and regulatory_metric_id=m_car),
      (select count(*) from v_prudential_current_breaches where entity_id=ea and regulatory_metric_id=m_car),
      (select count(*) from prudential_escalations where entity_id=ea and related_type='breach' and evidence->>'metric_code'='CAPITAL_ADEQUACY_RATIO')));

  ---------------- E. PRU-17 accepted version wins ----------------
  begin j := _prudential_canonical_detect_run(vb,'manual',null); t := format('evaluated, new_breaches=%s', j->>'breaches_created');
  exception when others then t := 'REFUSED '||sqlstate||' '||sqlerrm; end;
  insert into f6(step,result) values ('E1 submitted version of a filing with NO accepted version (manual detection, as before)', t);
  insert into return_filing_versions(return_filing_id,version_number,status) values (fa,2,'SUBMITTED') returning id into v2;
  insert into return_metric_values(return_filing_version_id,entity_id,regulatory_metric_id,reporting_period_id,value_numeric) values (v2,ea,m_car,pa,3);
  begin perform _prudential_canonical_detect_run(v2,'manual',null); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f6(step,result) values ('E2 newer unaccepted version of a filing that has an accepted version', t);
  insert into f6(step,result) values ('E3 nothing recorded for the refused version',
    format('runs=%s breaches=%s', (select count(*) from prudential_detection_runs where return_filing_version_id=v2),
                                   (select count(*) from return_threshold_breaches where return_filing_version_id=v2)));

  ---------------- F. PRU-01 sweep work list ----------------
  select string_agg(format('%s -> %s', l.name, case when s.return_filing_version_id is null then 'skip (no accepted filing)'
                                                    when s.return_filing_version_id = va then 'accepted version 1' else 'OTHER' end), ' | ' order by l.name) into t
    from prudential_sweep_targets(null, 500, null) s join licensees l on l.id = s.entity_id;
  insert into f6(step,result) values ('F1 work list: every institution, accepted version only', t);
  n := 0; t := '';
  declare cur uuid := null; pg int := 0; r record;
  begin
    loop
      select * into r from prudential_sweep_targets(cur, 1, null);
      exit when not found;
      pg := pg + 1; n := n + 1; cur := r.entity_id;
    end loop;
    insert into f6(step,result) values ('F2 paging with a page size of 1',
      format('%s pages, %s institutions (table holds %s)', pg, n, (select count(*) from licensees)));
  end;
  insert into f6(step,result) values ('F3 single-institution filter',
    (select count(*)::text||' row(s)' from prudential_sweep_targets(null, 500, ea)));

  ---------------- G. PRU-18 one open action per breach / alert ----------------
  perform set_config('request.jwt.claims', json_build_object('sub',u_admin,'role','authenticated')::text, true);
  begin act := prudential_action_issue(ea,'remediation_plan','QA-F6 capital restoration plan','QA-F6 restore the capital adequacy ratio above the minimum','high',current_date+30,null,'return_breach',b_car);
    t := 'issued '||(act.action_reference is not null)::text;
  exception when others then t := 'REFUSED '||sqlstate||' '||sqlerrm; end;
  insert into f6(step,result) values ('G1 first action for the breach', t);
  begin perform prudential_action_issue(ea,'remediation_plan','QA-F6 second plan for the same breach','QA-F6 a second open action for the same breach','high',current_date+30,null,'return_breach',b_car);
    t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||regexp_replace(sqlerrm,'PA-[0-9]+-[0-9]+','PA-…'); end;
  insert into f6(step,result) values ('G2 second open action for the same breach', t);
  update prudential_actions set status='cancelled', cancellation_reason='QA-F6 fixture' where id=act.id;
  begin perform prudential_action_issue(ea,'remediation_plan','QA-F6 plan after the first was cancelled','QA-F6 a new action once the first one is cancelled','high',current_date+30,null,'return_breach',b_car);
    t := 'issued';
  exception when others then t := 'REFUSED '||sqlstate||' '||sqlerrm; end;
  insert into f6(step,result) values ('G3 new action after the first was cancelled', t);
  insert into prudential_ewi_rules(code,name,rule_type,params,severity,version,is_active) values ('QA-F6-EWI','QA-F6 alert rule','canonical_threshold_approach','{}','critical',1,false) returning id into rule;
  insert into prudential_ewi_alerts(entity_id,rule_id,rule_code,period_end,metric_key,severity) values (ea,rule,'QA-F6-EWI','2026-06-30','CAPITAL_ADEQUACY_RATIO','critical') returning id into alert;
  begin perform prudential_action_issue(ea,'remediation_plan','QA-F6 alert action','QA-F6 first action for the early-warning alert','high',current_date+30,null,'ewi_alert',alert); t := 'issued';
  exception when others then t := 'REFUSED '||sqlstate||' '||sqlerrm; end;
  insert into f6(step,result) values ('G4 first action for an early-warning alert', t);
  begin perform prudential_action_issue(ea,'remediation_plan','QA-F6 alert action again','QA-F6 second action for the same early-warning alert','high',current_date+30,null,'ewi_alert',alert); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||regexp_replace(sqlerrm,'PA-[0-9]+-[0-9]+','PA-…'); end;
  insert into f6(step,result) values ('G5 second open action for the same alert', t);
  t := '';
  for n in 1..2 loop
    begin perform prudential_action_issue(ea,'remediation_plan','QA-F6 escalation action '||n,'QA-F6 action from another source type, number '||n,'high',current_date+30,null,'escalation',b_car); t := t||'issued ';
    exception when others then t := t||'REFUSED '||sqlerrm||' '; end;
  end loop;
  insert into f6(step,result) values ('G6 two open actions from another source (escalation): today''s behaviour kept', t);
  begin
    insert into prudential_actions(entity_id,source_type,source_id,action_type,title,status) values (ea,'return_breach',b_car,'remediation_plan','QA-F6 direct duplicate','open');
    t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f6(step,result) values ('G7 uniqueness index refuses a duplicate that bypasses the routine', t);
  perform set_config('request.jwt.claims', '', true);

  ---------------- H. grants and objects ----------------
  insert into f6(step,result) values ('H1 internal routines not callable from the browser (authenticated / anon / service_role)',
    format('threshold rule %s/%s/%s | sweep work list %s/%s/%s | engine %s/%s/%s',
      has_function_privilege('authenticated','public.prudential_threshold_level(text,numeric,numeric,numeric,numeric)','execute'),
      has_function_privilege('anon','public.prudential_threshold_level(text,numeric,numeric,numeric,numeric)','execute'),
      has_function_privilege('service_role','public.prudential_threshold_level(text,numeric,numeric,numeric,numeric)','execute'),
      has_function_privilege('authenticated','public.prudential_sweep_targets(uuid,integer,uuid)','execute'),
      has_function_privilege('anon','public.prudential_sweep_targets(uuid,integer,uuid)','execute'),
      has_function_privilege('service_role','public.prudential_sweep_targets(uuid,integer,uuid)','execute'),
      has_function_privilege('authenticated','public._prudential_canonical_detect_run(uuid,text,uuid)','execute'),
      has_function_privilege('anon','public._prudential_canonical_detect_run(uuid,text,uuid)','execute'),
      has_function_privilege('service_role','public._prudential_canonical_detect_run(uuid,text,uuid)','execute')));
  insert into f6(step,result) values ('H2 link list: signed-in users read only; no client writes',
    format('authenticated select=%s insert=%s update=%s delete=%s | anon select=%s | row security=%s | read rule=%s',
      has_table_privilege('authenticated','public.prudential_breach_run_links','select'),
      has_table_privilege('authenticated','public.prudential_breach_run_links','insert'),
      has_table_privilege('authenticated','public.prudential_breach_run_links','update'),
      has_table_privilege('authenticated','public.prudential_breach_run_links','delete'),
      has_table_privilege('anon','public.prudential_breach_run_links','select'),
      (select relrowsecurity from pg_class where oid='public.prudential_breach_run_links'::regclass),
      (select pg_get_expr(polqual, polrelid) from pg_policy where polrelid='public.prudential_breach_run_links'::regclass)));
  insert into f6(step,result) values ('H3 guarded indexes present in this draft',
    (select string_agg(indexname, ', ' order by indexname) from pg_indexes where schemaname='public'
       and indexname in ('prudential_actions_open_source_uq','prudential_escalations_breach_uq')));
  insert into f6(step,result) values ('H4 breach lock trigger untouched',
    (select string_agg(tgname, ', ') from pg_trigger where tgrelid='public.return_threshold_breaches'::regclass and tgname='tg_rtb_no_update'));
end $$;
select n, step, result from f6 order by n;
rollback;
