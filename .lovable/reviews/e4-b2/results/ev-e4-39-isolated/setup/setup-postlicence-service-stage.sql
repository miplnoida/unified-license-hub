-- EV-E4-39 isolated run. A service created on Master Configuration > Services has no lifecycle stage and no
-- screen sets one (defect D-ISO-13): the post-licence request page offers the service, the server refuses it
-- ("The selected service is not a post-licence or renewal service"). To verify the review declaration on
-- post-licence forms, the QA service is marked as a post-licence service directly. QA service only.
BEGIN;
UPDATE public.services SET lifecycle_stage = 'post_license'
 WHERE id = 'a3ba983b-e0b5-456e-ae4c-929a2c90aa34' AND name = 'Change of Registered Office' AND lifecycle_stage IS NULL;
COMMIT;
