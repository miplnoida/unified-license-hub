-- Fix 6 of 12 - synthetic fixtures for the browser check. ISOLATED DRAFT DATABASE ONLY.
-- Not part of the migration; never run against the app. Builds on the Fix 1 fixtures
-- (QA-F1 Institution A, submitted filing QA-F1-A-Q2). Repeat-safe.
--  * one synthetic threshold: capital adequacy ratio must be >= 8 (warn below 10)
--  * the submitted version reports a capital adequacy ratio of 6 (below the threshold)
insert into public.prudential_thresholds(id, metric_key, label, comparator, warn_value, breach_value, effective_from)
values ('f6000000-0000-4000-8000-0000000000c1', 'CAPITAL_ADEQUACY_RATIO', 'QA-F6 capital adequacy minimum', '>=', 10, 8, '2020-01-01')
on conflict (id) do nothing;

insert into public.return_metric_values(id, return_filing_version_id, entity_id, regulatory_metric_id, reporting_period_id, value_numeric)
select 'f6000000-0000-4000-8000-0000000000d1', 'f1000000-0000-4000-8000-0000000000a6',
       'f1000000-0000-4000-8000-00000000000a', m.id, 'f1000000-0000-4000-8000-0000000000a2', 6
  from public.regulatory_metrics m where m.code = 'CAPITAL_ADEQUACY_RATIO'
on conflict (id) do nothing;

--  * one synthetic critical early-warning alert (inactive synthetic rule) for the announcement check
insert into public.prudential_ewi_rules(id, code, name, rule_type, params, severity, version, is_active)
values ('f6000000-0000-4000-8000-0000000000e1', 'QA-F6-EWI', 'QA-F6 critical alert rule', 'canonical_repeated_breach', '{}', 'critical', 1, false)
on conflict (id) do nothing;
insert into public.prudential_ewi_alerts(id, entity_id, rule_id, rule_code, period_end, metric_key, severity, evidence)
values ('f6000000-0000-4000-8000-0000000000e2', 'f1000000-0000-4000-8000-00000000000a', 'f6000000-0000-4000-8000-0000000000e1',
        'QA-F6-EWI', '2026-06-30', 'CAPITAL_ADEQUACY_RATIO', 'critical', '{"breach_periods": 2, "value": 6, "breach_value": 8}')
on conflict (id) do nothing;
