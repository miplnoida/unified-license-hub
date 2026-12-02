-- S5 - seed_external_portal_defaults is called only by backend functions (register-pre-licensee,
-- approve-pre-licensee); signed-in users no longer need to run it (DEF-E4-09). NOT APPLIED.
REVOKE EXECUTE ON FUNCTION public.seed_external_portal_defaults(uuid, uuid, public.app_role, uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.seed_external_portal_defaults(uuid, uuid, public.app_role, uuid) TO service_role;
