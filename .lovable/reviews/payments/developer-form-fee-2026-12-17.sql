-- Owner confirmed XCD 100 application fee for DEVELOPER FORM.
-- Configuration only: no application, payment, assessment, receipt or notification writes.
INSERT INTO public.fee_configurations
(id, name, fee_type, amount, currency, calculation_type, min_amount, max_amount,
 sector_id, sub_sector_id, category_id, form_id, service_id, regulator_id, is_active)
SELECT 'fb6fb57e-6d56-4a18-bc5c-c2d9264f2e17'::uuid,
       'DEVELOPER FORM Application Fee', 'Application Fee', 100, 'XCD', 'fixed', 0, NULL,
       t.sector_id, t.sub_sector_id, NULL, t.id, NULL, t.regulator_id, true
FROM public.form_templates t
WHERE t.id = '20cd4c5f-6cd0-4510-ae51-8253fcb70bef'::uuid
  AND t.name = 'DEVELOPER FORM'
  AND t.sector_id = '7cdfbbba-ee15-4da1-a88a-41845255dcc2'::uuid
  AND t.sub_sector_id = 'c1595a5b-83ab-4342-b844-ba505732f8d5'::uuid
  AND t.category_id = '0446439e-daae-4034-99ea-4b4a89acdece'::uuid
  AND NOT EXISTS (
    SELECT 1 FROM public.fee_configurations f
    WHERE f.form_id = t.id AND lower(btrim(f.fee_type)) = 'application fee'
  )
RETURNING id, name, amount, currency, form_id, is_active;
