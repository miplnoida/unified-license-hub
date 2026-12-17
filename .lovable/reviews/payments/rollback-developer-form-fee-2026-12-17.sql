-- Optional rollback only; not executed. Retire instead of deleting financial provenance.
UPDATE public.fee_configurations
SET is_active = false, updated_at = now()
WHERE id = 'fb6fb57e-6d56-4a18-bc5c-c2d9264f2e17'::uuid
  AND name = 'DEVELOPER FORM Application Fee'
  AND form_id = '20cd4c5f-6cd0-4510-ae51-8253fcb70bef'::uuid
  AND amount = 100 AND currency = 'XCD';
