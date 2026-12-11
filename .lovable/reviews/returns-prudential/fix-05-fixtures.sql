-- Fix 5 of 12 - synthetic fixture for the browser check. ISOLATED DRAFT DATABASE ONLY.
-- Not part of the migration; never run against the app. One synthetic return form of
-- Saint Lucia FSRA with a published version that has number fields and one text field,
-- so "Add form check" has a form to pick. Repeat-safe.
insert into public.form_templates(id, name, form_type, regulator_id, status)
select 'f5000000-0000-4000-8000-00000000aa01', 'QA-F5 Statement of Financial Position', 'returns', r.id, 'published'
  from public.regulators r where r.code = 'FSRA'
on conflict (id) do nothing;

insert into public.form_versions(id, template_id, version, schema_snapshot, status, published_at)
values ('f5000000-0000-4000-8000-00000000aa02', 'f5000000-0000-4000-8000-00000000aa01', 1,
  '[{"id":"qa_f5_position","title":"Statement of financial position","sortOrder":0,"isRepeatable":false,"fields":[
     {"id":"qa_f5_f1","fieldName":"qa_f5_total_assets","type":"number","label":"Total assets","required":true},
     {"id":"qa_f5_f2","fieldName":"qa_f5_total_liabilities","type":"decimal","label":"Total liabilities","required":true},
     {"id":"qa_f5_f3","fieldName":"qa_f5_total_capital","type":"number","label":"Total capital accounts","required":true},
     {"id":"qa_f5_f4","fieldName":"qa_f5_auditor_name","type":"text","label":"Auditor name","required":false}]}]'::jsonb,
  'published', now())
on conflict (id) do nothing;
