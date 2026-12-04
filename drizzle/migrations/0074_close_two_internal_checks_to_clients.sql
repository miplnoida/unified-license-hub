-- 0074: internal checks are reachable only through their permission-checked callers.
-- Rollback (keeps containment): none needed; re-granting to client roles would reopen the findings.
REVOKE EXECUTE ON FUNCTION public._assert_review_action(uuid, text, uuid, uuid, uuid, text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public._assert_review_action(uuid, text, uuid, uuid, uuid, text) TO service_role;

REVOKE EXECUTE ON FUNCTION public.application_licensing_readiness(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.application_licensing_readiness(uuid) TO service_role;

DO $$
BEGIN
  IF has_function_privilege('authenticated', 'public._assert_review_action(uuid, text, uuid, uuid, uuid, text)', 'execute')
     OR has_function_privilege('authenticated', 'public.application_licensing_readiness(uuid)', 'execute')
     OR has_function_privilege('anon', 'public.application_licensing_readiness(uuid)', 'execute') THEN
    RAISE EXCEPTION 'client execute still present';
  END IF;
  IF NOT has_function_privilege('authenticated', 'public.application_licensing_readiness_view(uuid)', 'execute') THEN
    RAISE EXCEPTION 'staff readiness view must stay callable';
  END IF;
END $$;