-- Findings of the deep security scan of 2026-12-26.

-- 1. A deactivated account holds no role, even while an earlier session lasts.
CREATE OR REPLACE FUNCTION public.has_role(_user_id uuid, _role app_role)
 RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
  SELECT EXISTS (SELECT 1 FROM public.user_roles WHERE user_id = _user_id AND role = _role)
     AND NOT EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = _user_id AND p.status = 'inactive')
$function$;

-- 2. Who created an API key is decided by the server and never changes.
CREATE OR REPLACE FUNCTION public.trg_api_keys_creator() RETURNS trigger LANGUAGE plpgsql SET search_path TO 'public'
AS $function$
BEGIN
  IF current_user NOT IN ('authenticated','anon') THEN RETURN NEW; END IF;
  IF TG_OP = 'INSERT' THEN NEW.created_by := auth.uid(); NEW.created_at := now();
  ELSE NEW.created_by := OLD.created_by; NEW.created_at := OLD.created_at; END IF;
  RETURN NEW;
END $function$;
DROP TRIGGER IF EXISTS trg_api_keys_creator ON public.api_keys;
CREATE TRIGGER trg_api_keys_creator BEFORE INSERT OR UPDATE ON public.api_keys FOR EACH ROW EXECUTE FUNCTION public.trg_api_keys_creator();

-- 3. A workflow is retired only by the retirement command, which records the reason and the audit entry.
CREATE OR REPLACE FUNCTION public.approval_workflow_direct_write_guard() RETURNS trigger LANGUAGE plpgsql SET search_path TO 'public'
AS $function$
BEGIN
  IF current_user NOT IN ('authenticated','anon') THEN RETURN NEW; END IF;
  IF TG_OP = 'INSERT' THEN
    NEW.current_published_version_id := NULL;
    NEW.retired_at := NULL; NEW.retired_by := NULL; NEW.retirement_reason := NULL;
  ELSE
    IF NEW.current_published_version_id IS DISTINCT FROM OLD.current_published_version_id THEN
      RAISE EXCEPTION 'The published version changes only when a workflow is published.' USING ERRCODE = '42501';
    END IF;
    IF (NEW.retired_at, NEW.retired_by, NEW.retirement_reason) IS DISTINCT FROM (OLD.retired_at, OLD.retired_by, OLD.retirement_reason) THEN
      RAISE EXCEPTION 'A workflow is retired only through the Retire action.' USING ERRCODE = '42501';
    END IF;
    IF OLD.retired_at IS NOT NULL AND NEW.is_active AND NOT OLD.is_active THEN
      RAISE EXCEPTION 'A retired workflow cannot be switched on again.' USING ERRCODE = '42501';
    END IF;
  END IF;
  RETURN NEW;
END $function$;
DROP TRIGGER IF EXISTS trg_approval_workflow_direct_write_guard ON public.approval_workflows;
CREATE TRIGGER trg_approval_workflow_direct_write_guard
  BEFORE INSERT OR UPDATE OF current_published_version_id, retired_at, retired_by, retirement_reason, is_active
  ON public.approval_workflows FOR EACH ROW EXECUTE FUNCTION public.approval_workflow_direct_write_guard();

-- 4. An information request stays with its application, and a question with its request; both need reach of that application.
CREATE OR REPLACE FUNCTION public.trg_application_rfi_parent_fixed() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE _app uuid;
BEGIN
  IF auth.uid() IS NULL THEN RETURN NEW; END IF;
  IF TG_TABLE_NAME = 'application_rfis' THEN
    IF TG_OP = 'UPDATE' AND NEW.application_id IS DISTINCT FROM OLD.application_id THEN
      RAISE EXCEPTION 'An information request cannot be moved to another application.' USING ERRCODE = '42501';
    END IF;
    _app := NEW.application_id;
  ELSE
    IF TG_OP = 'UPDATE' AND NEW.rfi_id IS DISTINCT FROM OLD.rfi_id THEN
      RAISE EXCEPTION 'A question cannot be moved to another information request.' USING ERRCODE = '42501';
    END IF;
    SELECT r.application_id INTO _app FROM public.application_rfis r WHERE r.id = NEW.rfi_id;
  END IF;
  IF _app IS NULL OR NOT public.can_read_application(auth.uid(), _app) THEN
    RAISE EXCEPTION 'Application is outside your responsibility.' USING ERRCODE = '42501';
  END IF;
  RETURN NEW;
END $function$;
DROP TRIGGER IF EXISTS ab_application_rfi_parent_fixed ON public.application_rfis;
CREATE TRIGGER ab_application_rfi_parent_fixed BEFORE INSERT OR UPDATE ON public.application_rfis FOR EACH ROW EXECUTE FUNCTION public.trg_application_rfi_parent_fixed();
DROP TRIGGER IF EXISTS ab_application_rfi_parent_fixed ON public.application_rfi_items;
CREATE TRIGGER ab_application_rfi_parent_fixed BEFORE INSERT OR UPDATE ON public.application_rfi_items FOR EACH ROW EXECUTE FUNCTION public.trg_application_rfi_parent_fixed();

-- 5. The time an application was last changed, and the time a legal referral was raised, come from the server.
CREATE OR REPLACE FUNCTION public.trg_server_times() RETURNS trigger LANGUAGE plpgsql SET search_path TO 'public'
AS $function$
BEGIN
  IF current_user NOT IN ('authenticated','anon') THEN RETURN NEW; END IF;
  IF TG_TABLE_NAME = 'applications' THEN NEW.updated_at := now();
  ELSE NEW.requested_at := now(); END IF;
  RETURN NEW;
END $function$;
DROP TRIGGER IF EXISTS trg_applications_server_time ON public.applications;
CREATE TRIGGER trg_applications_server_time BEFORE INSERT OR UPDATE ON public.applications FOR EACH ROW EXECUTE FUNCTION public.trg_server_times();
DROP TRIGGER IF EXISTS trg_legal_referral_server_time ON public.application_legal_referrals;
CREATE TRIGGER trg_legal_referral_server_time BEFORE INSERT ON public.application_legal_referrals FOR EACH ROW EXECUTE FUNCTION public.trg_server_times();

-- 6. Review notes of an AI insight follow the insight: whoever cannot read it cannot read them.
CREATE POLICY ai_insight_actions_follow_insight ON public.ai_insight_actions AS RESTRICTIVE FOR SELECT TO authenticated
  USING (EXISTS (SELECT 1 FROM public.ai_insights i WHERE i.id = ai_insight_actions.insight_id));

-- 7. Governed settings: who changed a record is always the signed-in person.
DO $do$
DECLARE d text; n text;
BEGIN
  SELECT pg_get_functiondef('public.config_save(text,jsonb,uuid,text)'::regprocedure) INTO d;
  n := replace(d, E'  -- restrict payload to real, mutable columns of the target table\n',
    E'  -- the person recorded as author or editor is the caller, whatever the request says\n'
    || E'  IF v_payload ? ''updated_by'' AND v_uid IS NOT NULL THEN v_payload := jsonb_set(v_payload, ''{updated_by}'', to_jsonb(v_uid::text)); END IF;\n'
    || E'  IF v_payload ? ''created_by'' THEN\n'
    || E'    IF v_action = ''CREATE'' AND v_uid IS NOT NULL THEN v_payload := jsonb_set(v_payload, ''{created_by}'', to_jsonb(v_uid::text)); ELSE v_payload := v_payload - ''created_by''; END IF;\n'
    || E'  END IF;\n\n'
    || E'  -- restrict payload to real, mutable columns of the target table\n');
  IF n = d THEN RAISE EXCEPTION 'config_save: expected text not found'; END IF;
  EXECUTE n;
END $do$;

-- 8. Working out an application's workflow is an internal step.
REVOKE EXECUTE ON FUNCTION public._resolve_application_workflow(text,uuid,uuid,uuid),
  public._resolve_application_workflow(text,uuid,uuid,uuid,boolean),
  public._resolve_application_workflow(text,uuid,uuid,uuid,boolean,uuid,uuid) FROM PUBLIC, anon, authenticated;
