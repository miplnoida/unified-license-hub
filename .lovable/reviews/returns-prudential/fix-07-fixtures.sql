-- Fix 7 of 12 - synthetic fixtures for the browser check. ISOLATED DRAFT DATABASE ONLY.
-- Not part of the migration; never run against the app. Builds on the Fix 1 fixtures
-- (QA-F1 Institution A, QA-F1 personas). Repeat-safe.
--  * one inactive synthetic stress indicator and two stress events for QA-F1 Institution A:
--    a new one (never marked) and one carrying the old automatic flag
insert into public.prudential_stress_indicators(id, metric_key, label, threshold_value, direction, severity, is_active)
values ('f7000000-0000-4000-8000-0000000000a1', 'CAPITAL_ADEQUACY_RATIO', 'QA-F7 capital stress indicator', 8, 'lt', 'high', false)
on conflict (id) do nothing;
insert into public.prudential_stress_indicators(id, metric_key, label, threshold_value, direction, severity, is_active)
values ('f7000000-0000-4000-8000-0000000000a2', 'LIQUIDITY_RATIO', 'QA-F7 liquidity stress indicator', 20, 'lt', 'medium', false)
on conflict (id) do nothing;
insert into public.prudential_stress_events(id, indicator_id, entity_id, observed_value, notified)
values ('f7000000-0000-4000-8000-0000000000b1', 'f7000000-0000-4000-8000-0000000000a1', 'f1000000-0000-4000-8000-00000000000a', 6, false)
on conflict (id) do nothing;
insert into public.prudential_stress_events(id, indicator_id, entity_id, observed_value, notified)
values ('f7000000-0000-4000-8000-0000000000b2', 'f7000000-0000-4000-8000-0000000000a2', 'f1000000-0000-4000-8000-00000000000a', 12, true)
on conflict (id) do nothing;

--  * one open supervisory action that requires evidence, issued by the QA-F1 prudential supervisor
insert into public.prudential_actions(id, entity_id, source_type, action_type, title, description, severity, due_date, evidence_required, status, created_by)
select 'f7000000-0000-4000-8000-0000000000c1', 'f1000000-0000-4000-8000-00000000000a', 'manual', 'remediation_plan',
       'QA-F7 evidence action', 'QA-F7 synthetic action that requires evidence before completion', 'high',
       current_date + 30, true, 'open', u.id
  from auth.users u where u.email = 'qa-f1-prudential@qa.olras.invalid'
on conflict (id) do nothing;
