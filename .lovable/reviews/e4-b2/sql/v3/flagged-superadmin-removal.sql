-- Flagged test account agent-test+ffde361b@example.com (id 9231f773-da9e-40ae-aef2-af50312faf36).
-- Removes its Super Administrator authority ONLY. NOT EXECUTED - needs separate approval.
-- The account row, its blocked status, its applicant role, its profile and all audit history are kept.
-- The only source of its Super Administrator authority is this one legacy role row (snapshot below).
DELETE FROM public.user_roles
 WHERE id      = 'c99423c8-c72f-46ef-939a-e87d5603fb30'
   AND user_id = '9231f773-da9e-40ae-aef2-af50312faf36'
   AND role    = 'super_admin'::public.app_role;
-- Expected: exactly 1 row removed.
