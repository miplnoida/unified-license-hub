-- Fix 11 of 12 - synthetic fixtures for the browser check. ISOLATED DRAFT DATABASE ONLY.
-- Not part of the migration; never run against the app. Builds on the Fix 1 / Fix 8 fixtures
-- (QA-F1 Institution A and the QA-F1 personas). Repeat-safe.
--  * the PFMI principles list (the draft starts with none) and a short applicable set for
--    money service businesses, so a browser journey rates four principles;
--  * one operator linked to QA-F1 Institution A (the unlinked operator is created in the browser);
--  * the QA-F1 returns officer (second officer) gets prudential "manage payment oversight" so a
--    person other than the assessor can approve or return.
insert into public.pfmi_principles(principle_number, title, category) values
 (1,'Legal basis','General organisation'),
 (2,'Governance','General organisation'),
 (3,'Framework for the comprehensive management of risks','General organisation'),
 (4,'Credit risk','Credit and liquidity risk management'),
 (5,'Collateral','Credit and liquidity risk management'),
 (6,'Margin','Credit and liquidity risk management'),
 (7,'Liquidity risk','Credit and liquidity risk management'),
 (8,'Settlement finality','Settlement'),
 (9,'Money settlements','Settlement'),
 (10,'Physical deliveries','Settlement'),
 (11,'Central securities depositories','Central securities depositories and exchange-of-value settlement systems'),
 (12,'Exchange-of-value settlement systems','Central securities depositories and exchange-of-value settlement systems'),
 (13,'Participant-default rules and procedures','Default management'),
 (14,'Segregation and portability','Default management'),
 (15,'General business risk','General business and operational risk management'),
 (16,'Custody and investment risks','General business and operational risk management'),
 (17,'Operational risk','General business and operational risk management'),
 (18,'Access and participation requirements','Access'),
 (19,'Tiered participation arrangements','Access'),
 (20,'FMI links','Access'),
 (21,'Efficiency and effectiveness','Efficiency'),
 (22,'Communication procedures and standards','Efficiency'),
 (23,'Disclosure of rules, key procedures, and market data','Transparency'),
 (24,'Disclosure of market data by trade repositories','Transparency')
on conflict (principle_number) do nothing;

insert into public.pfmi_principle_applicability(operator_type, principle_number)
select 'msb', n from unnest(array[1,2,3,17]) n
on conflict (operator_type, principle_number) do nothing;

insert into public.payment_system_operators(id, reference, operator_name, operator_type, entity_id, license_status, aml_compliance_status)
values ('fb000000-0000-4000-8000-000000000001', 'PSO-2026-9101', 'QA-F11 Remittance Services', 'msb',
        'f1000000-0000-4000-8000-00000000000a', 'active', 'compliant')
on conflict (id) do nothing;

insert into public.sec_role_permissions(role_id, permission_id)
select r.id, p.id from public.sec_roles r, public.sec_permissions p
  join public.sec_modules m on m.id = p.module_id
 where m.key = 'prudential_supervision' and r.name = 'Returns Officer' and p.key = 'manage_payment_oversight'
on conflict do nothing;
