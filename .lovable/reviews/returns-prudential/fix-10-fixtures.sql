-- Fix 10 of 12 - synthetic fixtures for the browser check. ISOLATED DRAFT DATABASE ONLY.
-- Not part of the migration; never run against the app. Builds on the Fix 1 and Fix 4 fixtures
-- (QA-F1 Institutions A and B, QA-F4 Institution, QA-F1 personas). Repeat-safe. Apply in one transaction:
--   psql -X -1 -f .lovable/reviews/returns-prudential/fix-10-fixtures.sql
--  * QA-F10 Group: A (full), B (proportional 60%), QA-F4 (full)
--  * period ending 2026-12-31: A and B labelled "2026 Q4", QA-F4 labelled "QA-F4 P3" (same end date)
--  * A: accepted v1 (older), accepted v2 (latest accepted), submitted v3 (must not be used)
--  * B: accepted v1; QA-F4: accepted, capital only in XCD (no risk-weighted assets) and loans in USD
--  * methodology: Gross loans marked for elimination (loans), Total capital marked with no types
--  * one earlier-method snapshot for "2026 Q3" (no run behind it)
insert into financial_groups(id, group_code, name) values ('fa000000-0000-4000-8000-000000000001','QA-F10-G','QA-F10 Group') on conflict do nothing;
insert into financial_group_members(group_id, licensee_id, member_role, consolidation_treatment, ownership_percentage) values
  ('fa000000-0000-4000-8000-000000000001','f1000000-0000-4000-8000-00000000000a','ultimate_holding','full',100),
  ('fa000000-0000-4000-8000-000000000001','f1000000-0000-4000-8000-00000000000b','subsidiary','proportional',60),
  ('fa000000-0000-4000-8000-000000000001','f4000000-0000-4000-8000-00000000000e','subsidiary','full',100)
on conflict do nothing;
insert into reporting_periods(id, entity_reporting_obligation_id, period_label, period_start, period_end, due_date) values
  ('fa000000-0000-4000-8000-0000000000a2','f1000000-0000-4000-8000-0000000000a1','2026 Q4','2026-10-01','2026-12-31','2027-01-30'),
  ('fa000000-0000-4000-8000-0000000000b2','f1000000-0000-4000-8000-0000000000b1','2026 Q4','2026-10-01','2026-12-31','2027-01-30'),
  ('fa000000-0000-4000-8000-0000000000f2','f4000000-0000-4000-8000-0000000000a1','QA-F4 P3','2026-10-01','2026-12-31','2027-01-30'),
  ('fa000000-0000-4000-8000-0000000000f3','f4000000-0000-4000-8000-0000000000a1','QA-F4 P3b','2026-11-01','2026-12-31','2027-01-30')
on conflict do nothing;
insert into return_filings(id, filing_reference, entity_id, entity_reporting_obligation_id, reporting_period_id, return_definition_id, status, current_version_number, reporting_currency) values
  ('fa000000-0000-4000-8000-0000000000a4','QA-F10-A-Q4','f1000000-0000-4000-8000-00000000000a','f1000000-0000-4000-8000-0000000000a1','fa000000-0000-4000-8000-0000000000a2','f1000000-0000-4000-8000-0000000000d1','ACCEPTED',3,'XCD'),
  ('fa000000-0000-4000-8000-0000000000b4','QA-F10-B-Q4','f1000000-0000-4000-8000-00000000000b','f1000000-0000-4000-8000-0000000000b1','fa000000-0000-4000-8000-0000000000b2','f1000000-0000-4000-8000-0000000000d1','ACCEPTED',1,'XCD'),
  ('fa000000-0000-4000-8000-0000000000f4','QA-F10-F4-P3','f4000000-0000-4000-8000-00000000000e','f4000000-0000-4000-8000-0000000000a1','fa000000-0000-4000-8000-0000000000f2','f4000000-0000-4000-8000-0000000000d1','ACCEPTED',1,'XCD'),
  ('fa000000-0000-4000-8000-0000000000f5','QA-F10-F4-P3B','f4000000-0000-4000-8000-00000000000e','f4000000-0000-4000-8000-0000000000a1','fa000000-0000-4000-8000-0000000000f3','f4000000-0000-4000-8000-0000000000d1','ACCEPTED',1,'USD')
on conflict do nothing;
insert into return_filing_versions(id, return_filing_id, version_number, status, is_immutable, accepted_at) values
  ('fa000000-0000-4000-8000-0000000000a6','fa000000-0000-4000-8000-0000000000a4',1,'ACCEPTED',true, now() - interval '3 days'),
  ('fa000000-0000-4000-8000-0000000000a7','fa000000-0000-4000-8000-0000000000a4',2,'ACCEPTED',true, now() - interval '1 day'),
  ('fa000000-0000-4000-8000-0000000000a8','fa000000-0000-4000-8000-0000000000a4',3,'SUBMITTED',true, null),
  ('fa000000-0000-4000-8000-0000000000b6','fa000000-0000-4000-8000-0000000000b4',1,'ACCEPTED',true, now() - interval '1 day'),
  ('fa000000-0000-4000-8000-0000000000f6','fa000000-0000-4000-8000-0000000000f4',1,'ACCEPTED',true, now() - interval '1 day'),
  ('fa000000-0000-4000-8000-0000000000f7','fa000000-0000-4000-8000-0000000000f5',1,'ACCEPTED',true, now() - interval '1 day')
on conflict do nothing;
insert into return_metric_values(return_filing_version_id, entity_id, regulatory_metric_id, reporting_period_id, value_numeric, availability, source_kind)
select x.v::uuid, x.e::uuid, m.id, x.p::uuid, x.val, 'AVAILABLE', 'REPORTED'
  from (values
    ('fa000000-0000-4000-8000-0000000000a6','f1000000-0000-4000-8000-00000000000a','fa000000-0000-4000-8000-0000000000a2','TOTAL_CAPITAL',90),
    ('fa000000-0000-4000-8000-0000000000a6','f1000000-0000-4000-8000-00000000000a','fa000000-0000-4000-8000-0000000000a2','RWA',1000),
    ('fa000000-0000-4000-8000-0000000000a7','f1000000-0000-4000-8000-00000000000a','fa000000-0000-4000-8000-0000000000a2','TOTAL_CAPITAL',100),
    ('fa000000-0000-4000-8000-0000000000a7','f1000000-0000-4000-8000-00000000000a','fa000000-0000-4000-8000-0000000000a2','RWA',1000),
    ('fa000000-0000-4000-8000-0000000000a7','f1000000-0000-4000-8000-00000000000a','fa000000-0000-4000-8000-0000000000a2','GROSS_LOANS',500),
    ('fa000000-0000-4000-8000-0000000000a7','f1000000-0000-4000-8000-00000000000a','fa000000-0000-4000-8000-0000000000a2','NON_PERFORMING_LOANS',25),
    ('fa000000-0000-4000-8000-0000000000a7','f1000000-0000-4000-8000-00000000000a','fa000000-0000-4000-8000-0000000000a2','STAFF_COUNT',10),
    ('fa000000-0000-4000-8000-0000000000a8','f1000000-0000-4000-8000-00000000000a','fa000000-0000-4000-8000-0000000000a2','TOTAL_CAPITAL',999),
    ('fa000000-0000-4000-8000-0000000000a8','f1000000-0000-4000-8000-00000000000a','fa000000-0000-4000-8000-0000000000a2','RWA',1000),
    ('fa000000-0000-4000-8000-0000000000b6','f1000000-0000-4000-8000-00000000000b','fa000000-0000-4000-8000-0000000000b2','TOTAL_CAPITAL',50),
    ('fa000000-0000-4000-8000-0000000000b6','f1000000-0000-4000-8000-00000000000b','fa000000-0000-4000-8000-0000000000b2','RWA',400),
    ('fa000000-0000-4000-8000-0000000000b6','f1000000-0000-4000-8000-00000000000b','fa000000-0000-4000-8000-0000000000b2','GROSS_LOANS',200),
    ('fa000000-0000-4000-8000-0000000000b6','f1000000-0000-4000-8000-00000000000b','fa000000-0000-4000-8000-0000000000b2','NON_PERFORMING_LOANS',20),
    ('fa000000-0000-4000-8000-0000000000b6','f1000000-0000-4000-8000-00000000000b','fa000000-0000-4000-8000-0000000000b2','STAFF_COUNT',5),
    ('fa000000-0000-4000-8000-0000000000f6','f4000000-0000-4000-8000-00000000000e','fa000000-0000-4000-8000-0000000000f2','TOTAL_CAPITAL',20),
    ('fa000000-0000-4000-8000-0000000000f7','f4000000-0000-4000-8000-00000000000e','fa000000-0000-4000-8000-0000000000f3','GROSS_LOANS',300),
    ('fa000000-0000-4000-8000-0000000000f7','f4000000-0000-4000-8000-00000000000e','fa000000-0000-4000-8000-0000000000f3','NON_PERFORMING_LOANS',9),
    ('fa000000-0000-4000-8000-0000000000f7','f4000000-0000-4000-8000-00000000000e','fa000000-0000-4000-8000-0000000000f3','STAFF_COUNT',7)
  ) as x(v, e, p, code, val)
  join regulatory_metrics m on m.code = x.code
on conflict (return_filing_version_id, regulatory_metric_id) do nothing;
-- the members' own ratios, by the single-return routine (only where none are stored yet)
select returns_calculate_metrics(v.id)
  from return_filing_versions v
 where v.id in ('fa000000-0000-4000-8000-0000000000a7','fa000000-0000-4000-8000-0000000000b6')
   and not exists (select 1 from return_metric_values mv where mv.return_filing_version_id = v.id and mv.source_kind = 'CALCULATED');
insert into group_consolidation_methods(group_id, version, ratio_rules, eliminate_exposure_types, large_exposure_pct, is_active)
select 'fa000000-0000-4000-8000-000000000001', 1,
       '[{"ratio_key":"GROSS_LOANS","method":"sum","eliminate":true,"exposure_types":["loan"]},{"ratio_key":"TOTAL_CAPITAL","method":"sum","eliminate":true}]'::jsonb,
       array['loan','deposit','capital'], 10, true
 where not exists (select 1 from group_consolidation_methods where group_id = 'fa000000-0000-4000-8000-000000000001');
insert into intragroup_exposures(id, group_id, from_entity_id, to_entity_id, exposure_type, amount, currency, period_key) values
  ('fa000000-0000-4000-8000-0000000000e1','fa000000-0000-4000-8000-000000000001','f1000000-0000-4000-8000-00000000000a','f1000000-0000-4000-8000-00000000000b','loan',50,'XCD','2026 Q4')
on conflict do nothing;
insert into group_consolidated_snapshots(group_id, period_key, ratios, eliminations, member_count, methodology_version, computed_at)
values ('fa000000-0000-4000-8000-000000000001','2026 Q3','[{"ratio_key":"CAPITAL_ADEQUACY_RATIO","label":"Capital adequacy ratio","display_format":"percent","method":"weighted_avg","contributors":2,"gross_value":9.5,"eliminated":0,"value":9.5}]'::jsonb,'{"total":0}'::jsonb,2,1, now() - interval '90 days')
on conflict do nothing;
