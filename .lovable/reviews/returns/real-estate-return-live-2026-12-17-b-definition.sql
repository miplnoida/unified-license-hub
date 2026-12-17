with d as (
  insert into public.return_definitions (id, code, name, description, regulator_id, frequency, filing_basis, due_days_after_period_end, requires_declaration, status, is_active, effective_from)
  values ('5b0e7c1a-3f2d-4c8e-9a61-7d2f4e9b1c30', 'REAL_ESTATE_DEVELOPER_QTR', 'Real Estate Developer - Quarterly Return',
          'Quarterly return for residential property developers: project progress, sales, buyer funds and financial position.',
          '074dbd46-12dd-43da-9076-8a335d88b9cf', 'QUARTERLY', 'SOLO', 30, true, 'ACTIVE', true, date '2026-12-17')
  returning id
),
f as (
  insert into public.return_definition_forms (return_definition_id, form_template_id, sequence, is_required, tab_name, effective_from)
  select d.id, '2d26dbbf-bd0b-42c1-b0da-9b3fbf3d33be', 1, true, 'Quarterly Return', date '2026-12-17' from d
  returning id
)
insert into public.reporting_obligation_rules (id, return_definition_id, code, name, description, regulator_id, sector_id, sub_sector_id, requires_active_license, priority, effective_from, is_active)
select '8c4d2a6e-91b7-4f35-8e0a-2b6c5d7f1a44', d.id, 'REAL_ESTATE_DEVELOPER_QTR_RULE', 'Real Estate Developer - Quarterly Return applicability',
       'Applies to institutions holding an active Real Estate licence under Property Developers.',
       '074dbd46-12dd-43da-9076-8a335d88b9cf', '7cdfbbba-ee15-4da1-a88a-41845255dcc2', 'c1595a5b-83ab-4342-b844-ba505732f8d5', true, 100, date '2026-12-17', true
from d;
