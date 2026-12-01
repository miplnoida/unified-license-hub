-- Rollback DEF-E3-10: removes only the added grant; expected result = the 30 baseline permissions in functional-tracker.md.
DELETE FROM public.sec_role_permissions
WHERE role_id='b5c0d563-3923-4164-88d3-4b93bdb45509' AND permission_id='43e472f2-fc5d-4d0f-8678-9cc659c76d6d';
