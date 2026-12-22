-- Read-only regression cases; execute with the Lovable Cloud read-query tool.
WITH cases(name,input,kind,expected) AS (VALUES
 ('registered address','"12 Harbour Road, Castries"'::jsonb,'TEXT','{"value_text":"12 Harbour Road, Castries"}'::jsonb),
 ('appointment row','{"person_party_id":"00000000-0000-4000-8000-000000000001","role_type_key":"DIRECTOR"}'::jsonb,'TEXT','{"value_json":{"person_party_id":"00000000-0000-4000-8000-000000000001","role_type_key":"DIRECTOR"}}'::jsonb),
 ('number','"40.50"'::jsonb,'DECIMAL','{"value_number":40.50}'::jsonb),
 ('date','"2026-12-22"'::jsonb,'DATE','{"value_date":"2026-12-22"}'::jsonb),
 ('boolean','false'::jsonb,'BOOLEAN','{"value_boolean":false}'::jsonb),
 ('null','null'::jsonb,'TEXT','{}'::jsonb)
)
SELECT name, public.post_license_answer_payload(input,kind) IS NOT DISTINCT FROM expected AS passed FROM cases;
