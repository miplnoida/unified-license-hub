-- Not run. Removes the draft return form only while it is still an unused draft.
DELETE FROM public.form_fields WHERE version_id = '03eeac24-1fee-410d-b897-480b727553e0';
DELETE FROM public.form_versions WHERE id = '03eeac24-1fee-410d-b897-480b727553e0' AND status = 'draft';
DELETE FROM public.form_templates WHERE id = '2d26dbbf-bd0b-42c1-b0da-9b3fbf3d33be' AND status = 'draft';
