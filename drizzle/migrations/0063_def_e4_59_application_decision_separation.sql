-- DEF-E4-59: maker-checker separation on application decisions (separation rule only).
-- Bulk intake remains disabled; no permission or role is granted.

-- 1. Record of the filing officer (assisted / bulk filing). Empty for all existing rows.
ALTER TABLE public.applications ADD COLUMN IF NOT EXISTS filed_by uuid;
COMMENT ON COLUMN public.applications.filed_by IS
  'Officer who filed this application on behalf of the applicant. Set only by trusted backend code at creation; immutable. Used by the decision separation rule.';

CREATE OR REPLACE FUNCTION public.tg_application_filed_by_guard()
RETURNS trigger LANGUAGE plpgsql SET search_path TO 'public' AS $$
DECLARE
  v_claims text := nullif(current_setting('request.jwt.claims', true), '');
  v_role text := CASE WHEN v_claims IS NULL THEN NULL ELSE (v_claims::jsonb ->> 'role') END;
BEGIN
  IF TG_OP = 'INSERT' THEN
    -- Only a trusted backend caller (service role) or a direct maintenance session may name a filer.
    IF NEW.filed_by IS NOT NULL AND v_claims IS NOT NULL AND coalesce(v_role, '') <> 'service_role' THEN
      RAISE EXCEPTION 'FILED_BY_NOT_ALLOWED: the filing officer can only be recorded by the server'
        USING ERRCODE = '42501';
    END IF;
  ELSIF NEW.filed_by IS DISTINCT FROM OLD.filed_by THEN
    RAISE EXCEPTION 'FILED_BY_IMMUTABLE: the filing officer of an application cannot be changed'
      USING ERRCODE = '42501';
  END IF;
  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS trg_application_filed_by_guard ON public.applications;
CREATE TRIGGER trg_application_filed_by_guard
  BEFORE INSERT OR UPDATE ON public.applications
  FOR EACH ROW EXECUTE FUNCTION public.tg_application_filed_by_guard();

-- 2. Actor resolver now publishes the resolved actor for the transaction, so backend
--    (service-role) decision calls are attributable in the status guard below.
CREATE OR REPLACE FUNCTION public.workflow_resolve_actor(_claimed uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 VOLATILE SECURITY DEFINER
 SET search_path TO 'public'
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
    IF _claimed IS NULL THEN
      RAISE EXCEPTION 'ACTOR_REQUIRED' USING ERRCODE = '42501';
    END IF;
    PERFORM set_config('app.workflow_actor_id', _claimed::text, true);
    RETURN _claimed;
  END IF;

  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'UNAUTHORIZED' USING ERRCODE = '42501';
  END IF;
  IF _claimed IS NOT NULL AND _claimed <> v_uid THEN
    RAISE EXCEPTION 'ACTOR_MISMATCH' USING ERRCODE = '42501';
  END IF;
  PERFORM set_config('app.workflow_actor_id', v_uid::text, true);
  RETURN v_uid;
END;
$function$;

-- 3. The rule itself.
CREATE OR REPLACE FUNCTION public.application_decision_separation(_app uuid, _actor uuid)
RETURNS void LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE v_filer uuid; v_applicant uuid;
BEGIN
  SELECT a.applicant_id, a.filed_by INTO v_applicant, v_filer
    FROM public.applications a WHERE a.id = _app;
  IF NOT FOUND THEN RETURN; END IF;
  IF v_filer IS NOT NULL AND _actor IS NULL THEN
    RAISE EXCEPTION 'DECISION_ACTOR_UNKNOWN: an application filed on behalf of an applicant cannot be decided without an identified officer'
      USING ERRCODE = '42501';
  END IF;
  IF _actor IS NOT NULL AND (_actor = v_applicant OR _actor = v_filer) THEN
    RAISE EXCEPTION 'MAKER_CANNOT_DECIDE: you cannot approve or reject an application that you filed or that is filed in your name'
      USING ERRCODE = '42501';
  END IF;
END $$;
REVOKE ALL ON FUNCTION public.application_decision_separation(uuid, uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.application_decision_separation(uuid, uuid) TO service_role;

-- 3a. Every recorded approve / reject action on an application.
CREATE OR REPLACE FUNCTION public.tg_application_action_separation()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
BEGIN
  IF NEW.application_id IS NOT NULL AND lower(coalesce(NEW.action_type, '')) IN ('approve', 'reject') THEN
    PERFORM public.application_decision_separation(NEW.application_id, NEW.actor_id);
  END IF;
  RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.tg_application_action_separation() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_application_action_separation ON public.approval_actions;
CREATE TRIGGER trg_application_action_separation
  BEFORE INSERT ON public.approval_actions
  FOR EACH ROW EXECUTE FUNCTION public.tg_application_action_separation();

-- 3b. Every move of an application into a decided state, whatever routine performs it.
CREATE OR REPLACE FUNCTION public.tg_application_status_separation()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
BEGIN
  IF NEW.status IN ('approved', 'rejected') AND NEW.status IS DISTINCT FROM OLD.status THEN
    PERFORM public.application_decision_separation(NEW.id, public.workflow_effect_actor());
  END IF;
  RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.tg_application_status_separation() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_application_status_separation ON public.applications;
CREATE TRIGGER trg_application_status_separation
  BEFORE UPDATE OF status ON public.applications
  FOR EACH ROW EXECUTE FUNCTION public.tg_application_status_separation();

-- 4. Self-verification. Nothing here persists: refused writes never land, and each probe
--    runs in its own sub-transaction. Any failed assertion aborts the whole migration.
DO $$
DECLARE v_app uuid; v_applicant uuid; v_status text; v_other uuid := gen_random_uuid(); v_hit boolean;
BEGIN
  SELECT id, applicant_id, status INTO v_app, v_applicant, v_status
    FROM public.applications WHERE status NOT IN ('approved', 'rejected') ORDER BY created_at LIMIT 1;
  IF v_app IS NULL THEN RAISE EXCEPTION 'SELFTEST: no application available'; END IF;

  -- T1: an unrelated officer passes the rule.
  PERFORM public.application_decision_separation(v_app, v_other);
  -- T2: unknown actor passes when no filer is recorded (system paths unchanged).
  PERFORM public.application_decision_separation(v_app, NULL);

  -- T3: applicant refused by the rule.
  v_hit := false;
  BEGIN PERFORM public.application_decision_separation(v_app, v_applicant);
  EXCEPTION WHEN insufficient_privilege THEN v_hit := SQLERRM LIKE 'MAKER_CANNOT_DECIDE%'; END;
  IF NOT v_hit THEN RAISE EXCEPTION 'SELFTEST T3 failed'; END IF;

  -- T4 / T5: applicant refused when recording approve / reject.
  v_hit := false;
  BEGIN
    INSERT INTO public.approval_actions (application_id, actor_id, action, action_type, entity_type)
    VALUES (v_app, v_applicant, 'approve', 'approve', 'application');
  EXCEPTION WHEN insufficient_privilege THEN v_hit := SQLERRM LIKE 'MAKER_CANNOT_DECIDE%'; END;
  IF NOT v_hit THEN RAISE EXCEPTION 'SELFTEST T4 failed'; END IF;

  v_hit := false;
  BEGIN
    INSERT INTO public.approval_actions (application_id, actor_id, action, action_type, entity_type)
    VALUES (v_app, v_applicant, 'reject', 'reject', 'application');
  EXCEPTION WHEN insufficient_privilege THEN v_hit := SQLERRM LIKE 'MAKER_CANNOT_DECIDE%'; END;
  IF NOT v_hit THEN RAISE EXCEPTION 'SELFTEST T5 failed'; END IF;

  -- T6: applicant refused on the status change itself, via the published backend actor.
  v_hit := false;
  BEGIN
    PERFORM set_config('app.workflow_mutation_context', 'trusted', true);
    PERFORM set_config('app.workflow_actor_id', v_applicant::text, true);
    UPDATE public.applications SET status = 'rejected' WHERE id = v_app;
    RAISE EXCEPTION 'SELFTEST_ROLLBACK';
  EXCEPTION
    WHEN insufficient_privilege THEN v_hit := SQLERRM LIKE 'MAKER_CANNOT_DECIDE%';
    WHEN OTHERS THEN v_hit := false;
  END;
  PERFORM set_config('app.workflow_mutation_context', '', true);
  PERFORM set_config('app.workflow_actor_id', '', true);
  IF NOT v_hit THEN RAISE EXCEPTION 'SELFTEST T6 failed'; END IF;

  -- T7: the filing officer field cannot be changed after creation.
  v_hit := false;
  BEGIN
    UPDATE public.applications SET filed_by = v_other WHERE id = v_app;
    RAISE EXCEPTION 'SELFTEST_ROLLBACK';
  EXCEPTION
    WHEN insufficient_privilege THEN v_hit := SQLERRM LIKE 'FILED_BY_IMMUTABLE%';
    WHEN OTHERS THEN v_hit := false;
  END;
  IF NOT v_hit THEN RAISE EXCEPTION 'SELFTEST T7 failed'; END IF;

  -- The probed application is unchanged.
  IF (SELECT status FROM public.applications WHERE id = v_app) IS DISTINCT FROM v_status THEN
    RAISE EXCEPTION 'SELFTEST: probe application changed';
  END IF;
END $$;