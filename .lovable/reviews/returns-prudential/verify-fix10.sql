-- Fix 10 of 12 - Group consolidation (PRU-21): verification.
--
-- ============================================================================================
-- SECTION 0 - RUN BEFORE ACCEPTING. READ-ONLY. Changes nothing.
-- Each statement can be run on its own against the app.
-- ============================================================================================
-- 0a. What exists today. Fix 10 changes none of these rows.
select (select count(*) from public.financial_groups) as groups,
       (select count(*) from public.group_consolidated_snapshots) as snapshots,
       (select count(*) from public.group_risk_scores) as group_scores,
       (select count(*) from public.group_ewi_alerts) as group_alerts,
       (select count(*) from public.group_consolidation_methods) as methodology_versions,
       (select count(*) from public.intragroup_exposures) as exposures;

-- 0b. EXISTING SNAPSHOTS. All were calculated with the earlier method (averages of member ratios) and
--     stay as they are, labelled as such, until the period is recomputed. Members listed here had no
--     accepted return for the period, so the earlier figures used a submitted or under-review version.
select g.name as group_name, s.period_key, s.computed_at, s.member_count,
       (select string_agg(distinct l.name, ', ')
          from public.financial_group_members m
          join public.licensees l on l.id = m.licensee_id
          join public.return_filings f on f.entity_id = m.licensee_id
          join public.reporting_periods rp on rp.id = f.reporting_period_id and rp.period_label = s.period_key
         where m.group_id = s.group_id and m.consolidation_treatment <> 'excluded'
           and exists (select 1 from public.return_filing_versions v where v.return_filing_id = f.id and v.status in ('SUBMITTED','UNDER_REVIEW'))
           and not exists (select 1 from public.return_filing_versions v where v.return_filing_id = f.id and v.status = 'ACCEPTED')) as members_without_accepted_return
  from public.group_consolidated_snapshots s
  join public.financial_groups g on g.id = s.group_id
 order by g.name, s.period_key;

-- 0c. METHODOLOGY RULES MARKED "ELIMINATE" (active versions). After Fix 10 a marked amount takes off
--     only the exposure types listed on that rule: rules with none listed eliminate nothing until an
--     officer saves a new methodology version; rules on a ratio or an unknown code are ignored.
select g.name as group_name, x.version, r->>'ratio_key' as code,
       case when rm.id is null then 'unknown code - ignored'
            when exists (select 1 from public.metric_calculation_rules c where c.regulatory_metric_id = rm.id and c.is_active) then 'a ratio (calculated) - ignored'
            when jsonb_typeof(r->'exposure_types') = 'array' and jsonb_array_length(r->'exposure_types') > 0 then 'amount - types listed'
            else 'amount - NO types listed: nothing taken off until types are chosen' end as after_fix_10
  from public.group_consolidation_methods x
  join public.financial_groups g on g.id = x.group_id
  cross join lateral jsonb_array_elements(x.ratio_rules) r
  left join public.regulatory_metrics rm on upper(rm.code) = upper(r->>'ratio_key')
 where x.is_active and coalesce((r->>'eliminate')::boolean, false)
 order by g.name, code;

-- 0d. EQUITY-METHOD MEMBERS. Today they count in full; after Fix 10 they are not summed.
select g.name as group_name, l.name as member, m.ownership_percentage
  from public.financial_group_members m
  join public.financial_groups g on g.id = m.group_id
  join public.licensees l on l.id = m.licensee_id
 where m.consolidation_treatment = 'equity'
 order by 1, 2;

-- 0e. GROUPS WHOSE SUMMED MEMBERS REPORT IN DIFFERENT CURRENCIES for the same period end. Their currency
--     amounts, and every ratio using them, will show "Not available: members report in different currencies".
select g.name as group_name, rp.period_end,
       string_agg(distinct l.name || ' (' || coalesce(nullif(btrim(f.reporting_currency), ''), 'not stamped on the return') || ')', ', ') as members
  from public.financial_group_members m
  join public.financial_groups g on g.id = m.group_id
  join public.licensees l on l.id = m.licensee_id
  join public.return_filings f on f.entity_id = m.licensee_id and f.status <> 'WITHDRAWN'
  join public.reporting_periods rp on rp.id = f.reporting_period_id
 where m.consolidation_treatment in ('full', 'proportional')
   and exists (select 1 from public.return_filing_versions v where v.return_filing_id = f.id and v.status = 'ACCEPTED')
 group by g.name, rp.period_end
having count(distinct coalesce(nullif(btrim(f.reporting_currency), ''), '?')) > 1
 order by 1, 2;

-- 0f. PERIOD LABELS THAT COVER MORE THAN ONE END DATE among a group's members. The latest end date is
--     used and the run carries a warning.
select g.name as group_name, rp.period_label, array_agg(distinct rp.period_end order by rp.period_end) as end_dates
  from public.financial_group_members m
  join public.financial_groups g on g.id = m.group_id
  join public.return_filings f on f.entity_id = m.licensee_id and f.status <> 'WITHDRAWN'
  join public.reporting_periods rp on rp.id = f.reporting_period_id
 group by g.name, rp.period_label
having count(distinct rp.period_end) > 1
 order by 1, 2;

-- 0g. MEMBERS THAT WILL BE SKIPPED: summed members with no reporting period ending on a date another
--     member of the same group reports for.
select g.name as group_name, d.period_end, l.name as member_without_that_period
  from public.financial_groups g
  join lateral (select distinct rp.period_end
                  from public.financial_group_members m2
                  join public.return_filings f on f.entity_id = m2.licensee_id and f.status <> 'WITHDRAWN'
                  join public.reporting_periods rp on rp.id = f.reporting_period_id
                 where m2.group_id = g.id) d on true
  join public.financial_group_members m on m.group_id = g.id and m.consolidation_treatment in ('full', 'proportional')
   and (m.end_date is null or m.end_date >= current_date)
  join public.licensees l on l.id = m.licensee_id
 where not exists (select 1 from public.return_filings f
                     join public.reporting_periods rp on rp.id = f.reporting_period_id
                    where f.entity_id = m.licensee_id and f.status <> 'WITHDRAWN' and rp.period_end = d.period_end)
 order by 1, 2, 3;

-- 0h. STAFF WHO CAN WRITE SNAPSHOTS AND GROUP SCORES DIRECTLY TODAY (they keep Recompute; the direct
--     write is what stops).
select p.full_name, p.email
  from public.profiles p
 where public.can_manage_financial_group(p.id)
 order by 1;

-- 0i. THE TWO ROUTINES THE GROUP PROFILE CALLS. No row here = the group profile cannot load in the app
--     today; migration 0111 creates them. A row here = the app already has its own version, which 0111
--     would REPLACE: compare before accepting.
select p.proname, pg_get_function_identity_arguments(p.oid) as arguments, pg_get_function_result(p.oid) as returns
  from pg_proc p
 where p.pronamespace = 'public'::regnamespace and p.proname in ('group_member_camels', 'group_member_breaches');

-- 0j. AFTER ACCEPTING: the runs table exists and is empty, no snapshot has a run yet, and the write
--     rules on snapshots and scores are gone.
-- select (select count(*) from public.group_consolidation_runs) as runs,
--        (select count(*) from public.group_consolidated_snapshots where latest_run_id is not null) as snapshots_with_a_run,
--        (select count(*) from pg_policy where polname in ('gcs_write','grs_write')) as old_write_rules;

-- ============================================================================================
-- SECTION 1 - behaviour checks. ISOLATED DRAFT DATABASE ONLY. One transaction, ROLLED BACK.
-- Uses the committed synthetic fixtures (QA-F1 Institutions A and B, QA-F4 Institution, QA personas).
-- The check groups, periods (ending 2027-03-31), returns, figures, exposures and methodology are created
-- inside the transaction; the committed Fix 10 browser fixtures are not touched.
-- ============================================================================================
\set ON_ERROR_STOP on
begin;
create temp table f10(n serial, step text, result text) on commit drop;
do $$
declare
  ea uuid := 'f1000000-0000-4000-8000-00000000000a';
  eb uuid := 'f1000000-0000-4000-8000-00000000000b';
  ef uuid := 'f4000000-0000-4000-8000-00000000000e';
  oa uuid := 'f1000000-0000-4000-8000-0000000000a1';
  ob uuid := 'f1000000-0000-4000-8000-0000000000b1';
  o_f uuid := 'f4000000-0000-4000-8000-0000000000a1';
  da uuid := 'f1000000-0000-4000-8000-0000000000d1';
  df uuid := 'f4000000-0000-4000-8000-0000000000d1';
  g uuid := 'fb000000-0000-4000-8000-000000000001';   -- three-member group
  g1 uuid := 'fb000000-0000-4000-8000-000000000002';  -- one-member group
  pa uuid := 'fb000000-0000-4000-8000-0000000000a2'; pb uuid := 'fb000000-0000-4000-8000-0000000000b2';
  pf uuid := 'fb000000-0000-4000-8000-0000000000f2'; pf2 uuid := 'fb000000-0000-4000-8000-0000000000f3';
  fa uuid := 'fb000000-0000-4000-8000-0000000000a4'; fb uuid := 'fb000000-0000-4000-8000-0000000000b4';
  ff uuid := 'fb000000-0000-4000-8000-0000000000f4'; ff2 uuid := 'fb000000-0000-4000-8000-0000000000f5';
  va1 uuid := 'fb000000-0000-4000-8000-0000000000a6'; va2 uuid := 'fb000000-0000-4000-8000-0000000000a7';
  va3 uuid := 'fb000000-0000-4000-8000-0000000000a8';
  vb1 uuid := 'fb000000-0000-4000-8000-0000000000b6'; vb2 uuid := 'fb000000-0000-4000-8000-0000000000b7';
  vf1 uuid := 'fb000000-0000-4000-8000-0000000000f6'; vf2 uuid := 'fb000000-0000-4000-8000-0000000000f7';
  u_edit uuid; u_wf uuid; u_view uuid;
  j jsonb; t text; n int; r record; v_own numeric; v_grp numeric;
begin
  select id into u_edit from auth.users where email='qa-f1-prudential@qa.olras.invalid';  -- edit + workflow action
  select id into u_wf   from auth.users where email='qa-f1-officer@qa.olras.invalid';     -- workflow action only
  select id into u_view from auth.users where email='qa-f1-viewonly@qa.olras.invalid';    -- neither

  ---------------- set-up (rolled back) ----------------
  insert into financial_groups(id, group_code, name) values (g,'QA-F10V-G','QA-F10 Check Group'),(g1,'QA-F10V-G1','QA-F10 Check Single Member Group');
  insert into financial_group_members(group_id, licensee_id, member_role, consolidation_treatment, ownership_percentage) values
    (g, ea, 'ultimate_holding', 'full', 100), (g, eb, 'subsidiary', 'proportional', 60), (g, ef, 'subsidiary', 'full', 100),
    (g1, ea, 'ultimate_holding', 'full', 100);
  -- A and B: period labelled "2027 Q1" ending 2027-03-31
  insert into reporting_periods(id, entity_reporting_obligation_id, period_label, period_start, period_end, due_date) values
    (pa, oa, '2027 Q1', '2027-01-01', '2027-03-31', '2027-04-30'), (pb, ob, '2027 Q1', '2027-01-01', '2027-03-31', '2027-04-30');
  insert into return_filings(id, filing_reference, entity_id, entity_reporting_obligation_id, reporting_period_id, return_definition_id, status, current_version_number, reporting_currency) values
    (fa,'QA-F10V-A-Q4', ea, oa, pa, da, 'ACCEPTED', 3, 'XCD'), (fb,'QA-F10V-B-Q4', eb, ob, pb, da, 'SUBMITTED', 1, 'XCD');
  -- A: v1 accepted (old), v2 accepted (latest accepted), v3 submitted (not accepted)
  insert into return_filing_versions(id, return_filing_id, version_number, status, is_immutable, accepted_at) values
    (va1, fa, 1, 'ACCEPTED', true, now() - interval '3 days'), (va2, fa, 2, 'ACCEPTED', true, now() - interval '1 day'),
    (va3, fa, 3, 'SUBMITTED', true, null), (vb1, fb, 1, 'SUBMITTED', true, null);
  perform cert_v2_put_metric(va1, ea, pa, 'TOTAL_CAPITAL', 90);
  perform cert_v2_put_metric(va1, ea, pa, 'RWA', 1000);
  perform cert_v2_put_metric(va2, ea, pa, 'TOTAL_CAPITAL', 100);
  perform cert_v2_put_metric(va2, ea, pa, 'RWA', 1000);
  perform cert_v2_put_metric(va2, ea, pa, 'GROSS_LOANS', 500);
  perform cert_v2_put_metric(va2, ea, pa, 'NON_PERFORMING_LOANS', 25);
  perform cert_v2_put_metric(va2, ea, pa, 'STAFF_COUNT', 10);
  perform cert_v2_put_metric(va3, ea, pa, 'TOTAL_CAPITAL', 999);
  perform cert_v2_put_metric(va3, ea, pa, 'RWA', 1000);
  perform cert_v2_put_metric(vb1, eb, pb, 'TOTAL_CAPITAL', 50);
  perform cert_v2_put_metric(vb1, eb, pb, 'RWA', 400);
  perform cert_v2_put_metric(vb1, eb, pb, 'GROSS_LOANS', 200);
  perform cert_v2_put_metric(vb1, eb, pb, 'NON_PERFORMING_LOANS', 20);
  perform cert_v2_put_metric(vb1, eb, pb, 'STAFF_COUNT', 5);
  perform returns_calculate_metrics(va2);   -- A's own ratios, by the single-return routine
  perform returns_calculate_metrics(vb1);
  insert into f10(step,result) values ('P0 personas',
    format('edit+workflow=%s/%s | workflow only=%s/%s | view only=%s/%s (edit/workflow_action)',
      has_permission(u_edit,'prudential_supervision','edit'), has_permission(u_edit,'prudential_supervision','workflow_action'),
      has_permission(u_wf,'prudential_supervision','edit'), has_permission(u_wf,'prudential_supervision','workflow_action'),
      has_permission(u_view,'prudential_supervision','edit'), has_permission(u_view,'prudential_supervision','workflow_action')));

  ---------------- A. accepted only, latest accepted version ----------------
  j := group_consolidation_compute(g, '2027 Q1');
  insert into f10(step,result) values ('A1 A has accepted v1 (capital 90), accepted v2 (100), submitted v3 (999); B only submitted (50); QA-F4 has no period ending 2027-03-31',
    format('period_end=%s | Total capital=%s from %s member(s) | data_state=%s | members: %s',
      j->>'period_end',
      (select a->>'value' from jsonb_array_elements(j->'amounts') a where a->>'code'='TOTAL_CAPITAL'),
      (select jsonb_array_length(a->'contributors') from jsonb_array_elements(j->'amounts') a where a->>'code'='TOTAL_CAPITAL'),
      j->>'data_state',
      (select string_agg((m->>'name')||'='||(m->>'status'), '; ' order by m->>'name') from jsonb_array_elements(j->'members') m)));
  insert into f10(step,result) values ('A2 warnings name the skipped members and the reason',
    (select string_agg((w->>'code')||' ['||coalesce(w->'members'->>0,'')||'] '||(w->>'message'), ' || ' order by w->>'code', w->'members'->>0) from jsonb_array_elements(j->'warnings') w));
  insert into f10(step,result) values ('A3 member ratios panel routine shows accepted figures only',
    (select coalesce(string_agg(l.name||' '||x.ratio_key||'='||round(x.value,4), '; ' order by l.name, x.ratio_key),'(none)')
       from group_member_ratios(g,'2027 Q1') x join licensees l on l.id=x.licensee_id));

  ---------------- B. one-member group reproduces the member's own ratios ----------------
  j := group_consolidation_compute(g1, '2027 Q1');
  for r in select x->>'ratio_key' as code, (x->>'value')::numeric as v, x->>'status' as s from jsonb_array_elements(j->'ratios') x order by 1 loop
    select mv.value_numeric into v_own from return_metric_values mv join regulatory_metrics m on m.id=mv.regulatory_metric_id
     where mv.return_filing_version_id = va2 and m.code = r.code and mv.source_kind='CALCULATED';
    insert into f10(step,result) values ('B1 single full member: group '||r.code||' against the member''s own stored ratio',
      format('group=%s (%s) | own=%s | identical=%s', r.v, r.s, v_own, r.v is not distinct from v_own));
  end loop;

  ---------------- C. sum with proportional share; ratios from consolidated amounts ----------------
  insert into return_filing_versions(id, return_filing_id, version_number, status, is_immutable, accepted_at) values (vb2, fb, 2, 'ACCEPTED', true, now());
  perform cert_v2_put_metric(vb2, eb, pb, 'TOTAL_CAPITAL', 50);
  perform cert_v2_put_metric(vb2, eb, pb, 'RWA', 400);
  perform cert_v2_put_metric(vb2, eb, pb, 'GROSS_LOANS', 200);
  perform cert_v2_put_metric(vb2, eb, pb, 'NON_PERFORMING_LOANS', 20);
  perform cert_v2_put_metric(vb2, eb, pb, 'STAFF_COUNT', 5);
  delete from financial_group_members where group_id = g and licensee_id = ef;   -- two members for this block
  j := group_consolidation_compute(g, '2027 Q1');
  insert into f10(step,result) values ('C1 A full + B proportional 60%: expected capital 100+30=130, RWA 1000+240=1240, loans 500+120=620, NPL 25+12=37, staff 10+3=13',
    (select string_agg((a->>'code')||'='||(a->>'value')::numeric::text, '; ' order by a->>'code') from jsonb_array_elements(j->'amounts') a));
  insert into f10(step,result) values ('C2 ratios recalculated from consolidated amounts: expected CAR 130/1240*100=10.4839, NPL 37/620*100=5.9677 (averages would be 11.0 and 7.5)',
    (select string_agg((x->>'ratio_key')||'='||round((x->>'value')::numeric,4)||' ['||(x->>'status')||'] '||(x->>'expression'), '; ' order by x->>'ratio_key') from jsonb_array_elements(j->'ratios') x));

  ---------------- D. eliminations: marked amounts only, by listed exposure types ----------------
  insert into group_consolidation_methods(group_id, version, ratio_rules, eliminate_exposure_types, large_exposure_pct, is_active) values
    (g, 1, '[{"ratio_key":"GROSS_LOANS","method":"sum","eliminate":true,"exposure_types":["loan"]},
             {"ratio_key":"TOTAL_CAPITAL","method":"sum","eliminate":true},
             {"ratio_key":"NPL_RATIO","method":"weighted_avg","eliminate":true,"exposure_types":["loan"]},
             {"ratio_key":"RWA","method":"sum","eliminate":false,"exposure_types":["loan"]}]'::jsonb,
     array['loan','deposit','capital'], 10, true);
  insert into intragroup_exposures(group_id, from_entity_id, to_entity_id, exposure_type, amount, currency, period_key) values
    (g, ea, eb, 'loan', 50, 'XCD', '2027 Q1'), (g, ea, eb, 'deposit', 70, 'XCD', '2027 Q1'), (g, eb, ea, 'loan', 40, 'JMD', '2027 Q1');
  j := group_consolidation_compute(g, '2027 Q1');
  insert into f10(step,result) values ('D1 loan 50 XCD A->B at B''s 60% = 30 off Gross loans only; deposit not listed; JMD loan not taken off; capital marked without types; RWA not marked',
    (select string_agg(format('%s gross=%s eliminated=%s value=%s', a->>'code', (a->>'gross')::numeric, (a->>'eliminated')::numeric, (a->>'value')::numeric), '; ' order by a->>'code')
       from jsonb_array_elements(j->'amounts') a where a->>'code' in ('GROSS_LOANS','TOTAL_CAPITAL','RWA')));
  insert into f10(step,result) values ('D2 NPL ratio uses the amount after elimination: expected 37/590*100=6.2712; CAR unchanged 10.4839',
    (select string_agg((x->>'ratio_key')||'='||round((x->>'value')::numeric,4), '; ' order by x->>'ratio_key') from jsonb_array_elements(j->'ratios') x));
  insert into f10(step,result) values ('D3 elimination warnings (no types listed; rule on a ratio ignored; exposure in another currency)',
    (select string_agg((w->>'code')||' ['||coalesce(w->>'measurement','')||']', '; ' order by w->>'code', w->>'measurement') from jsonb_array_elements(j->'warnings') w));
  begin
    insert into group_consolidation_methods(group_id, version, ratio_rules, is_active) values
      (g, 2, '[{"ratio_key":"GROSS_LOANS","eliminate":true,"exposure_types":["derivative"]}]'::jsonb, false);
    t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f10(step,result) values ('D4 methodology rule with an unknown exposure type', t);

  ---------------- E. period end date match; uneven inputs; equity ----------------
  insert into financial_group_members(group_id, licensee_id, member_role, consolidation_treatment, ownership_percentage) values (g, ef, 'subsidiary', 'full', 100);
  insert into reporting_periods(id, entity_reporting_obligation_id, period_label, period_start, period_end, due_date) values
    (pf, o_f, 'QA-F4 P4', '2027-01-01', '2027-03-31', '2027-04-30');
  insert into return_filings(id, filing_reference, entity_id, entity_reporting_obligation_id, reporting_period_id, return_definition_id, status, current_version_number, reporting_currency) values
    (ff,'QA-F10V-F4-P3', ef, o_f, pf, df, 'ACCEPTED', 1, 'XCD');
  insert into return_filing_versions(id, return_filing_id, version_number, status, is_immutable, accepted_at) values (vf1, ff, 1, 'ACCEPTED', true, now());
  perform cert_v2_put_metric(vf1, ef, pf, 'TOTAL_CAPITAL', 20);    -- no RWA reported
  j := group_consolidation_compute(g, '2027 Q1');
  insert into f10(step,result) values ('E1 QA-F4 period is labelled "QA-F4 P4" but ends 2027-03-31: counted by end date. Expected capital 130+20=150 from 3 members',
    (select format('Total capital=%s from %s members | data_state=%s', (a->>'value')::numeric, jsonb_array_length(a->'contributors'), j->>'data_state')
       from jsonb_array_elements(j->'amounts') a where a->>'code'='TOTAL_CAPITAL'));
  insert into f10(step,result) values ('E2 capital from three members, RWA from two: CAR withheld, members named',
    (select format('status=%s value=%s | %s | missing: %s', x->>'status', coalesce(x->>'value','(none)'), x->>'reason',
        (select string_agg((mi->>'input')||' <- '||(mi->'members')::text, '; ') from jsonb_array_elements(x->'missing') mi where jsonb_array_length(mi->'members') > 0))
       from jsonb_array_elements(j->'ratios') x where x->>'ratio_key'='CAPITAL_ADEQUACY_RATIO'));
  insert into f10(step,result) values ('E3 the NPL ratio (same two members for both inputs) is still published',
    (select format('status=%s value=%s', x->>'status', round((x->>'value')::numeric,4)) from jsonb_array_elements(j->'ratios') x where x->>'ratio_key'='NPL_RATIO'));

  update financial_group_members set consolidation_treatment = 'equity' where group_id = g and licensee_id = ef;
  j := group_consolidation_compute(g, '2027 Q1');
  insert into f10(step,result) values ('E4 QA-F4 switched to equity method: not summed, not counted as missing, CAR published again',
    format('QA-F4 status=%s | capital=%s | CAR=%s | data_state=%s | summed members=%s',
      (select m->>'status' from jsonb_array_elements(j->'members') m where m->>'licensee_id'=ef::text),
      (select (a->>'value')::numeric from jsonb_array_elements(j->'amounts') a where a->>'code'='TOTAL_CAPITAL'),
      (select round((x->>'value')::numeric,4) from jsonb_array_elements(j->'ratios') x where x->>'ratio_key'='CAPITAL_ADEQUACY_RATIO'),
      j->>'data_state', j->>'member_count'));
  update financial_group_members set consolidation_treatment = 'full' where group_id = g and licensee_id = ef;

  ---------------- F. currencies are never added together ----------------
  insert into reporting_periods(id, entity_reporting_obligation_id, period_label, period_start, period_end, due_date) values
    (pf2, o_f, 'QA-F4 P4b', '2027-02-01', '2027-03-31', '2027-04-30');
  insert into return_filings(id, filing_reference, entity_id, entity_reporting_obligation_id, reporting_period_id, return_definition_id, status, current_version_number, reporting_currency) values
    (ff2,'QA-F10V-F4-P3B', ef, o_f, pf2, df, 'ACCEPTED', 1, 'USD');
  insert into return_filing_versions(id, return_filing_id, version_number, status, is_immutable, accepted_at) values (vf2, ff2, 1, 'ACCEPTED', true, now());
  perform cert_v2_put_metric(vf2, ef, pf2, 'GROSS_LOANS', 300);
  perform cert_v2_put_metric(vf2, ef, pf2, 'NON_PERFORMING_LOANS', 9);
  perform cert_v2_put_metric(vf2, ef, pf2, 'STAFF_COUNT', 7);
  j := group_consolidation_compute(g, '2027 Q1');
  insert into f10(step,result) values ('F1 QA-F4 reports loans in USD, A and B in XCD: amount not summed, members named',
    (select format('%s status=%s value=%s | %s | %s', a->>'code', a->>'status', coalesce(a->>'value','(none)'), a->>'reason', (a->'reason_members')::text)
       from jsonb_array_elements(j->'amounts') a where a->>'code'='GROSS_LOANS'));
  insert into f10(step,result) values ('F2 every ratio using that amount carries the same reason; nothing eliminated from it',
    (select format('NPL ratio status=%s value=%s | %s | %s | elimination lines for loans=%s', x->>'status', coalesce(x->>'value','(none)'), x->>'reason', (x->'reason_members')::text,
        (select count(*) from jsonb_array_elements(j->'eliminations'->'by_amount') e where e->>'measurement'='GROSS_LOANS'))
       from jsonb_array_elements(j->'ratios') x where x->>'ratio_key'='NPL_RATIO'));
  insert into f10(step,result) values ('F3 counts are not currency amounts and are still summed: staff 10 + 3 + 7 = 20',
    (select format('%s=%s (%s)', a->>'code', (a->>'value')::numeric, a->>'status') from jsonb_array_elements(j->'amounts') a where a->>'code'='STAFF_COUNT'));

  ---------------- G. a percentage reported directly is not consolidated ----------------
  j := group_consolidation_compute(g1, '2026 Q2');   -- A's accepted Q2 return reports the capital ratio itself (6), no inputs
  insert into f10(step,result) values ('G1 member reported the ratio directly, with no inputs',
    (select format('%s status=%s value=%s | %s', x->>'ratio_key', x->>'status', coalesce(x->>'value','(none)'), x->>'reason') from jsonb_array_elements(j->'ratios') x));

  ---------------- H. runs are kept; the snapshot points to the latest ----------------
  -- an earlier-method snapshot for this period, and one for another period that must stay untouched
  insert into group_consolidated_snapshots(group_id, period_key, ratios, eliminations, member_count, methodology_version, computed_at)
  values (g, '2027 Q1', '[{"ratio_key":"CAPITAL_ADEQUACY_RATIO","method":"weighted_avg","value":11.0}]'::jsonb, '{"total":160}'::jsonb, 3, 1, now() - interval '10 days'),
         (g, '2026 Q3', '[{"ratio_key":"CAPITAL_ADEQUACY_RATIO","method":"weighted_avg","value":9.5}]'::jsonb, '{"total":0}'::jsonb, 3, 1, now() - interval '100 days');
  perform set_config('request.jwt.claims', json_build_object('sub',u_view,'role','authenticated')::text, true);
  begin perform group_consolidated_recompute(g, '2027 Q1'); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f10(step,result) values ('H1 recompute by a view-only officer', t);
  perform set_config('request.jwt.claims', json_build_object('sub',u_wf,'role','authenticated')::text, true);
  j := group_consolidated_recompute(g, '2027 Q1');
  insert into f10(step,result) values ('H2 recompute by an officer holding workflow action only', format('ok=%s run_number=%s', j->>'ok', j->>'run_number'));
  perform set_config('request.jwt.claims', json_build_object('sub',u_edit,'role','authenticated')::text, true);
  j := group_consolidated_recompute(g, '2027 Q1');
  insert into f10(step,result) values ('H3 second recompute by an officer holding edit', format('ok=%s run_number=%s', j->>'ok', j->>'run_number'));
  insert into f10(step,result) values ('H4 runs stored for the period (run 0 = the earlier-method snapshot, kept before it was replaced)',
    (select string_agg(format('run %s %s by %s ratios=%s', run_number, method_basis, coalesce((select email from auth.users u where u.id=computed_by),'(none)'), jsonb_array_length(ratios)), ' | ' order by run_number)
       from group_consolidation_runs where group_id=g and period_key='2027 Q1'));
  insert into f10(step,result) values ('H5 run 0 keeps the earlier figures exactly',
    (select ratios::text||' '||eliminations::text from group_consolidation_runs where group_id=g and period_key='2027 Q1' and run_number=0));
  insert into f10(step,result) values ('H6 snapshot points to the latest run',
    (select format('latest run number=%s | method_basis=%s | snapshot rows for the period=%s',
        (select run_number from group_consolidation_runs gr where gr.id=s.latest_run_id), s.method_basis,
        (select count(*) from group_consolidated_snapshots where group_id=g and period_key='2027 Q1'))
       from group_consolidated_snapshots s where group_id=g and period_key='2027 Q1'));
  insert into f10(step,result) values ('H7 the other period''s earlier snapshot is untouched',
    (select format('latest_run_id=%s method_basis=%s ratios=%s', coalesce(latest_run_id::text,'(none)'), coalesce(method_basis,'(none)'), ratios::text)
       from group_consolidated_snapshots where group_id=g and period_key='2026 Q3'));
  begin update group_consolidation_runs set score = 1 where group_id=g and run_number=1; t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f10(step,result) values ('H8 changing a stored run', t);
  insert into f10(step,result) values ('H9 the run records members, versions and currency',
    (select string_agg(format('%s %s weight=%s returns=%s', m->>'name', m->>'status', (m->>'weight')::numeric, (select string_agg('v'||(x->>'version_number')||' '||(x->>'currency'), ',') from jsonb_array_elements(m->'returns') x)), ' | ' order by m->>'name')
       from group_consolidation_runs rr, jsonb_array_elements(rr.members) m where rr.group_id=g and rr.period_key='2027 Q1' and rr.run_number=2));
  insert into f10(step,result) values ('H10 audit rows written by the recomputes',
    (select format('%s rows; latest carries run_number=%s', count(*), max((new_value->>'run_number')::int)) from audit_logs where action='GROUP_CONSOLIDATED_RECOMPUTED' and entity_id=g::text));
  insert into f10(step,result) values ('H11 group score still stored per period (one row, unchanged method)',
    (select format('rows=%s score=%s band=%s; run 2 carries score=%s', count(*), max(score), max(band), (select score from group_consolidation_runs where group_id=g and period_key='2027 Q1' and run_number=2)) from group_risk_scores where group_id=g and period_key='2027 Q1'));
  perform set_config('request.jwt.claims', json_build_object('sub',u_edit,'role','authenticated')::text, true);
  begin
    j := prudential_group_consolidated(g, '2027 Q1');
    t := format('run number=%s | runs listed=%s | first listed by=%s', j->'run'->>'run_number', jsonb_array_length(j->'runs'), j->'runs'->0->>'computed_by_name');
  exception when others then t := 'PAYLOAD FAILED: '||sqlstate||' '||sqlerrm; end;
  insert into f10(step,result) values ('H12 the group profile payload carries the latest run and the run list', t);

  ---------------- J. the two read-only routines the group profile calls (0111) ----------------
  perform set_config('request.jwt.claims', json_build_object('sub',u_edit,'role','authenticated')::text, true);
  insert into f10(step,result) values ('J1 member ratings come from the current risk of record only (A has an approved rating in this draft or none)',
    (select string_agg(format('%s overall=%s components=%s', name, coalesce(overall_rating,'(none)'), coalesce(ratings::text,'(none)')), ' | ' order by name) from group_member_camels(g)));
  insert into f10(step,result) values ('J2 member breaches for the period (none stored for these example returns)',
    (select count(*)::text||' row(s)' from group_member_breaches(g, '2027 Q1')));
  perform set_config('request.jwt.claims', json_build_object('sub',u_view,'role','authenticated')::text, true);
  insert into f10(step,result) values ('J3 a signed-in person with no prudential rights gets no ratings from the routine',
    (select string_agg(format('%s overall=%s', name, coalesce(overall_rating,'(none)')), ' | ' order by name) from group_member_camels(g)));

  ---------------- I. grants ----------------
  insert into f10(step,result) values ('I1 internal routines not executable by signed-in users',
    (select string_agg(p.proname||'='||has_function_privilege('authenticated', p.oid, 'execute'), '; ' order by p.proname)
       from pg_proc p where p.pronamespace='public'::regnamespace and p.proname in ('group_consolidation_compute','group_member_accepted_values','group_period_end','group_member_currency_fallback','group_member_camels','group_member_breaches')));
  insert into f10(step,result) values ('I2 signed-in users: table rights and write rules on results',
    (select string_agg(format('%s insert=%s update=%s delete=%s write-rules=%s', c.relname,
              has_table_privilege('authenticated', c.oid, 'insert'), has_table_privilege('authenticated', c.oid, 'update'),
              has_table_privilege('authenticated', c.oid, 'delete'),
              (select count(*) from pg_policy p where p.polrelid=c.oid and p.polcmd <> 'r')), ' | ' order by c.relname)
       from pg_class c where c.relnamespace='public'::regnamespace and c.relname in ('group_consolidation_runs','group_consolidated_snapshots','group_risk_scores')));
end $$;
select n, step, result from f10 order by n;
rollback;
