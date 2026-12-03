-- DEF-E4-59 rollback (migration 0063). Safe by design: no step grants anything to
-- signed-in or signed-out roles, and the separation guards are NOT dropped.
-- If a guard refuses a legitimate decision, correct the rule in a new migration.
--
-- Optional step (only if publishing the actor causes a problem): restore the previous
-- resolver body. The action-level guard still identifies the actor from the recorded action.
CREATE OR REPLACE FUNCTION public.workflow_resolve_actor(_claimed uuid)
 RETURNS uuid LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_service boolean := coalesce(
    nullif(current_setting('request.jwt.claim.role', true), ''),
    (nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role'),
    current_user
  ) = 'service_role';
BEGIN
  IF v_service THEN
    IF _claimed IS NULL THEN RAISE EXCEPTION 'ACTOR_REQUIRED' USING ERRCODE = '42501'; END IF;
    RETURN _claimed;
  END IF;
  IF v_uid IS NULL THEN RAISE EXCEPTION 'UNAUTHORIZED' USING ERRCODE = '42501'; END IF;
  IF _claimed IS NOT NULL AND _claimed <> v_uid THEN RAISE EXCEPTION 'ACTOR_MISMATCH' USING ERRCODE = '42501'; END IF;
  RETURN v_uid;
END;
$function$;
-- applications.filed_by stays (empty, unused if bulk intake remains off).
