-- APP-2026-002022 repair. Statements 1 and 2 APPLIED 4 Dec 2026 (owner-approved plan). Statement 3 NOT applied.
-- Read-back: requirement 08ff0c8e SUBMITTED -> response a4399028; forms_data[75f8e526] = 82 answers, identical to the
-- submitted response; retired_forms_data = {}; checksums of the other 59 applications, their requirements and all
-- form responses unchanged (3c23fdfe... / fcbc3a29... / b160b86e...).
-- Before-state (4 Dec 2026 05:20 UTC): requirement 08ff0c8e PENDING / unlinked;
-- data.forms_data = {}; answers for form 75f8e526 sit in data.retired_forms_data and are
-- byte-identical to submitted response a4399028; stray draft response 9852e342 (unrelated
-- Merchant Bank form, created after submission); data.form_version_ids carries eb86a8a0.
-- Run each statement separately; every statement names the exact row and its expected before-state.

-- 1. Link the pinned requirement to the response the applicant actually submitted.
UPDATE public.application_form_requirements
   SET response_id = 'a4399028-147f-4bdb-92db-d1b9e0f7e70d', status = 'SUBMITTED', updated_at = now()
 WHERE id = '08ff0c8e-da54-4b70-a50b-e7ee3b892921'
   AND application_id = '79f29da9-4220-4f36-a978-eaf750bf9529'
   AND status = 'PENDING' AND response_id IS NULL;

-- 2. Put the archived answers back where the submitted application held them and
--    drop the form-version entry added after submission.
UPDATE public.applications
   SET data = jsonb_set(
                jsonb_set(data, '{forms_data}',
                          COALESCE(data->'forms_data','{}'::jsonb)
                          || jsonb_build_object('75f8e526-951c-47be-b74a-2cddca8a5a70',
                                                data->'retired_forms_data'->'75f8e526-951c-47be-b74a-2cddca8a5a70')),
                '{retired_forms_data}',
                (data->'retired_forms_data') - '75f8e526-951c-47be-b74a-2cddca8a5a70')
              #- '{form_version_ids,eb86a8a0-a913-40ff-bb6c-e26e9b1fe590}'
 WHERE id = '79f29da9-4220-4f36-a978-eaf750bf9529'
   AND data->'forms_data' = '{}'::jsonb
   AND (data->'retired_forms_data') ? '75f8e526-951c-47be-b74a-2cddca8a5a70';

-- 3. Detach (not delete) the stray post-submission draft so no data is lost.
UPDATE public.form_responses
   SET entity_type = 'application_detached'
 WHERE id = '9852e342-1a7e-451e-823b-db42efb28252'
   AND entity_id = '79f29da9-4220-4f36-a978-eaf750bf9529'
   AND entity_type = 'application' AND status = 'draft';

-- Not included: the licence type label still reads "QA-B1 Sector - QA-B1 Sub-Sector - QA-B1
-- Category Edited" although the classification is Credit Union. It was already stale at
-- submission, so changing it is a business decision, not a repair of post-submission damage.
-- Expected result: forms and documents gate = PASS; final approval can proceed.
