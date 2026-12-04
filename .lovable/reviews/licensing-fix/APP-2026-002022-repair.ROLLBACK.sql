-- Undo of APP-2026-002022-repair. NOT APPLIED.
UPDATE public.form_responses
   SET entity_type = 'application'
 WHERE id = '9852e342-1a7e-451e-823b-db42efb28252' AND entity_type = 'application_detached';

UPDATE public.applications
   SET data = jsonb_set(
                jsonb_set(
                  jsonb_set(data, '{retired_forms_data}',
                            COALESCE(data->'retired_forms_data','{}'::jsonb)
                            || jsonb_build_object('75f8e526-951c-47be-b74a-2cddca8a5a70',
                                                  data->'forms_data'->'75f8e526-951c-47be-b74a-2cddca8a5a70')),
                  '{forms_data}', '{}'::jsonb),
                '{form_version_ids,eb86a8a0-a913-40ff-bb6c-e26e9b1fe590}',
                '"d98f338f-52f7-42f6-aeb3-35d552c98ec4"'::jsonb)
 WHERE id = '79f29da9-4220-4f36-a978-eaf750bf9529';

UPDATE public.application_form_requirements
   SET response_id = NULL, status = 'PENDING'
 WHERE id = '08ff0c8e-da54-4b70-a50b-e7ee3b892921';
-- Note: while the application is under review these statements must be run by the
-- database owner (the new form-response lock does not apply to owner maintenance).
