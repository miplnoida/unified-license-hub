-- Fix 2 of 12: synthetic fixtures for an ISOLATED DRAFT DATABASE ONLY. Never run against the app.
-- Builds on fix-01-fixtures.sql (QA-F1 institutions A/B, draft versions ...a7 / ...b7, period end 2026-09-30).
-- Adds one synthetic returns form with two fields bound to TOTAL_CAPITAL and RWA, pinned on both draft versions.
\set ON_ERROR_STOP on
begin;
select set_config('app.form_publish_context','trusted',true);
insert into form_templates(id, name, form_type, status) values
 ('f2000000-0000-4000-8000-000000000001','QA-F2 Capital Return Form','returns','published');
insert into form_versions(id, template_id, version, status, schema_snapshot) values
 ('f2000000-0000-4000-8000-000000000002','f2000000-0000-4000-8000-000000000001',1,'published',
  '[{"id":"capital","title":"Capital","fields":[{"field_name":"qa_f2_total_capital","label":"Total capital","field_type":"number"},{"field_name":"qa_f2_rwa","label":"Risk-weighted assets","field_type":"number"}]}]');
insert into form_field_definitions(id, template_id, field_key, label_hint, is_published, regulatory_metric_id)
select 'f2000000-0000-4000-8000-000000000011','f2000000-0000-4000-8000-000000000001','qa_f2_total_capital','Total capital',true, id from regulatory_metrics where code='TOTAL_CAPITAL';
insert into form_field_definitions(id, template_id, field_key, label_hint, is_published, regulatory_metric_id)
select 'f2000000-0000-4000-8000-000000000012','f2000000-0000-4000-8000-000000000001','qa_f2_rwa','Risk-weighted assets',true, id from regulatory_metrics where code='RWA';
-- first field linked by definition id, second left to the template + field key match
insert into form_fields(version_id, section_id, section_title, field_type, label, field_name, sort_order, form_field_definition_id) values
 ('f2000000-0000-4000-8000-000000000002','capital','Capital','number','Total capital','qa_f2_total_capital',1,'f2000000-0000-4000-8000-000000000011'),
 ('f2000000-0000-4000-8000-000000000002','capital','Capital','number','Risk-weighted assets','qa_f2_rwa',2,null);
insert into return_filing_form_requirements(id, return_filing_version_id, form_template_id, form_version_id, is_required, sequence, tab_name) values
 ('f2000000-0000-4000-8000-0000000000a8','f1000000-0000-4000-8000-0000000000a7','f2000000-0000-4000-8000-000000000001','f2000000-0000-4000-8000-000000000002',true,1,'Capital'),
 ('f2000000-0000-4000-8000-0000000000b8','f1000000-0000-4000-8000-0000000000b7','f2000000-0000-4000-8000-000000000001','f2000000-0000-4000-8000-000000000002',true,1,'Capital');
commit;
