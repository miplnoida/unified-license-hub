-- Not run. Retire-only: nothing is deleted, so any filing made meanwhile is kept.
update public.reporting_obligation_rules set is_active = false, effective_to = current_date, updated_at = now()
 where id = '8c4d2a6e-91b7-4f35-8e0a-2b6c5d7f1a44';
update public.entity_reporting_obligations o set status = 'CLOSED', closed_reason = 'Return set-up of 2026-12-17 withdrawn', effective_to = current_date
 where o.source_rule_id = '8c4d2a6e-91b7-4f35-8e0a-2b6c5d7f1a44' and o.status = 'ACTIVE'
   and not exists (select 1 from public.return_filings f where f.entity_reporting_obligation_id = o.id);
update public.reporting_periods p set status = 'WAIVED'
 where p.entity_reporting_obligation_id in (select id from public.entity_reporting_obligations where source_rule_id = '8c4d2a6e-91b7-4f35-8e0a-2b6c5d7f1a44')
   and not exists (select 1 from public.return_filings f where f.reporting_period_id = p.id);
update public.return_definitions set status = 'SUSPENDED', is_active = false, updated_at = now()
 where id = '5b0e7c1a-3f2d-4c8e-9a61-7d2f4e9b1c30';
update public.form_templates set status = 'archived' where id = '2d26dbbf-bd0b-42c1-b0da-9b3fbf3d33be';
