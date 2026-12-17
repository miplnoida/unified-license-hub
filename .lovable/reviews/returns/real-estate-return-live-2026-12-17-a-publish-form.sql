with v as (
  insert into public.form_versions (template_id, version, schema_snapshot, status, published_at, change_notes, semantic_version, effective_from, effective_until, notified_for_upcoming)
  select template_id, 2, schema_snapshot, 'published', now(), 'Initial publish', '1.0', now(), null, false
  from public.form_versions where id = '03eeac24-1fee-410d-b897-480b727553e0' and status = 'draft'
  returning id
),
t as (
  update public.form_templates set status = 'published' where id = '2d26dbbf-bd0b-42c1-b0da-9b3fbf3d33be' and exists (select 1 from v) returning id
),
df as (
  delete from public.form_fields where version_id = '03eeac24-1fee-410d-b897-480b727553e0' and exists (select 1 from v) returning id
)
delete from public.form_versions where id = '03eeac24-1fee-410d-b897-480b727553e0' and status = 'draft' and exists (select 1 from v) and exists (select 1 from t);
