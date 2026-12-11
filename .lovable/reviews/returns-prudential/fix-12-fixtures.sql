-- Fix 12 of 12 - synthetic fixtures for the browser check. ISOLATED DRAFT DATABASE ONLY.
-- Not part of the migration; never run against the app. Builds on the Fix 1, Fix 4 and Fix 10 fixtures
-- (QA-F4 Institution with its regulator and sector, QA-F1 personas). Repeat-safe. Apply in one transaction:
--   psql -X -1 -f .lovable/reviews/returns-prudential/fix-12-fixtures.sql
--  * QA-F4 Institution, three return types with an accepted filing each, period ending 2027-03-31:
--      QA-F4 Quarterly Return : capital 120, RWA 1000, loans 500, NPL 25, liquid assets 300, short-term liabilities 200
--      QA-F12 Capital Return  : capital 85, RWA 1000
--      QA-F12 Staffing Return : staff count only (reports nothing a capital or loan scenario shocks)
--  * calculated ratios stored on those versions by the existing calculator (used for the baseline comparison)
--  * Returns Officer role (qa-f1-officer) also holds prudential manage_config, so a second person can approve
insert into return_definitions(id,code,name,frequency,status,requires_declaration,due_days_after_period_end) values
  ('fc000000-0000-4000-8000-0000000000d2','QA-F12-CAP','QA-F12 Capital Return','QUARTERLY','ACTIVE',false,30),
  ('fc000000-0000-4000-8000-0000000000d3','QA-F12-STAFF','QA-F12 Staffing Return','QUARTERLY','ACTIVE',false,30)
on conflict do nothing;
insert into entity_reporting_obligations(id,entity_id,return_definition_id,origin,frequency,effective_from) values
  ('fc000000-0000-4000-8000-0000000000a2','f4000000-0000-4000-8000-00000000000e','fc000000-0000-4000-8000-0000000000d2','AD_HOC','QUARTERLY','2025-01-01'),
  ('fc000000-0000-4000-8000-0000000000a3','f4000000-0000-4000-8000-00000000000e','fc000000-0000-4000-8000-0000000000d3','AD_HOC','QUARTERLY','2025-01-01')
on conflict do nothing;
insert into reporting_periods(id, entity_reporting_obligation_id, period_label, period_start, period_end, due_date) values
  ('fc000000-0000-4000-8000-0000000000b1','f4000000-0000-4000-8000-0000000000a1','QA-F12 2027 Q1','2027-01-01','2027-03-31','2027-04-30'),
  ('fc000000-0000-4000-8000-0000000000b2','fc000000-0000-4000-8000-0000000000a2','QA-F12 2027 Q1','2027-01-01','2027-03-31','2027-04-30'),
  ('fc000000-0000-4000-8000-0000000000b3','fc000000-0000-4000-8000-0000000000a3','QA-F12 2027 Q1','2027-01-01','2027-03-31','2027-04-30')
on conflict do nothing;
insert into return_filings(id, filing_reference, entity_id, entity_reporting_obligation_id, reporting_period_id, return_definition_id, status, current_version_number, reporting_currency) values
  ('fc000000-0000-4000-8000-0000000000f1','QA-F12-Q-2027Q1','f4000000-0000-4000-8000-00000000000e','f4000000-0000-4000-8000-0000000000a1','fc000000-0000-4000-8000-0000000000b1','f4000000-0000-4000-8000-0000000000d1','ACCEPTED',1,'XCD'),
  ('fc000000-0000-4000-8000-0000000000f2','QA-F12-CAP-2027Q1','f4000000-0000-4000-8000-00000000000e','fc000000-0000-4000-8000-0000000000a2','fc000000-0000-4000-8000-0000000000b2','fc000000-0000-4000-8000-0000000000d2','ACCEPTED',1,'XCD'),
  ('fc000000-0000-4000-8000-0000000000f3','QA-F12-STAFF-2027Q1','f4000000-0000-4000-8000-00000000000e','fc000000-0000-4000-8000-0000000000a3','fc000000-0000-4000-8000-0000000000b3','fc000000-0000-4000-8000-0000000000d3','ACCEPTED',1,'XCD')
on conflict do nothing;
insert into return_filing_versions(id, return_filing_id, version_number, status, is_immutable, accepted_at) values
  ('fc000000-0000-4000-8000-0000000000e1','fc000000-0000-4000-8000-0000000000f1',1,'ACCEPTED',true, now() - interval '1 day'),
  ('fc000000-0000-4000-8000-0000000000e2','fc000000-0000-4000-8000-0000000000f2',1,'ACCEPTED',true, now() - interval '1 day'),
  ('fc000000-0000-4000-8000-0000000000e3','fc000000-0000-4000-8000-0000000000f3',1,'ACCEPTED',true, now() - interval '1 day')
on conflict do nothing;
insert into return_metric_values(return_filing_version_id, entity_id, regulatory_metric_id, reporting_period_id, value_numeric, availability, source_kind)
select x.v::uuid, 'f4000000-0000-4000-8000-00000000000e'::uuid, m.id, x.p::uuid, x.val, 'AVAILABLE', 'REPORTED'
  from (values
    ('fc000000-0000-4000-8000-0000000000e1','fc000000-0000-4000-8000-0000000000b1','TOTAL_CAPITAL',120),
    ('fc000000-0000-4000-8000-0000000000e1','fc000000-0000-4000-8000-0000000000b1','RWA',1000),
    ('fc000000-0000-4000-8000-0000000000e1','fc000000-0000-4000-8000-0000000000b1','GROSS_LOANS',500),
    ('fc000000-0000-4000-8000-0000000000e1','fc000000-0000-4000-8000-0000000000b1','NON_PERFORMING_LOANS',25),
    ('fc000000-0000-4000-8000-0000000000e1','fc000000-0000-4000-8000-0000000000b1','LIQUID_ASSETS',300),
    ('fc000000-0000-4000-8000-0000000000e1','fc000000-0000-4000-8000-0000000000b1','SHORT_TERM_LIABILITIES',200),
    ('fc000000-0000-4000-8000-0000000000e2','fc000000-0000-4000-8000-0000000000b2','TOTAL_CAPITAL',85),
    ('fc000000-0000-4000-8000-0000000000e2','fc000000-0000-4000-8000-0000000000b2','RWA',1000),
    ('fc000000-0000-4000-8000-0000000000e3','fc000000-0000-4000-8000-0000000000b3','STAFF_COUNT',12)
  ) as x(v, p, code, val)
  join regulatory_metrics m on m.code = x.code
on conflict (return_filing_version_id, regulatory_metric_id) do nothing;
select public.returns_calculate_metrics('fc000000-0000-4000-8000-0000000000e1');
select public.returns_calculate_metrics('fc000000-0000-4000-8000-0000000000e2');

insert into public.sec_role_permissions(role_id, permission_id)
select r.id, p.id from public.sec_roles r, public.sec_permissions p
  join public.sec_modules m on m.id = p.module_id
 where m.key = 'prudential_supervision' and r.name = 'Returns Officer' and p.key = 'manage_config'
on conflict do nothing;
