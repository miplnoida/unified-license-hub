-- Records whose author, time or outcome could be written directly by a signed-in user now take
-- those values from the server. Commands that own each step keep working: they run with their
-- own rights, so the checks below apply only to direct writes from a signed-in session.

-- 1. A new organisation always starts unverified; the requester never chooses its standing.
CREATE OR REPLACE FUNCTION public.wb_onboarding_provision_entity(_payload jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  uid uuid := auth.uid();
  v_name text := btrim(COALESCE(_payload->>'legal_name',''));
  v_entity uuid;
BEGIN
  IF uid IS NULL THEN RAISE EXCEPTION 'Authentication required' USING ERRCODE='42501'; END IF;
  IF v_name = '' THEN RAISE EXCEPTION 'legal_name is required' USING ERRCODE='22023'; END IF;

  v_entity := public.entity_create_local(
    v_name,
    COALESCE(_payload->'identifiers','[]'::jsonb),
    NULLIF(_payload->>'sector_id','')::uuid,
    'prospect',
    'provisional',
    NULLIF(_payload->>'case_id','')::uuid
  );

  PERFORM public.create_audit_log(uid, 'entity.onboarding.provisioned', 'licensee', v_entity::text,
    NULL, jsonb_build_object('legal_name', v_name, 'origin','public_onboarding'), '{}'::jsonb);

  RETURN jsonb_build_object('entity_id', v_entity, 'outcome', 'PROVISIONED');
END $function$;

-- 2. A closed or cancelled information request keeps its recorded reason.
CREATE OR REPLACE FUNCTION public.complaint_rfi_close(p_rfi_id uuid, p_notes text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_complaint uuid; v_status text;
BEGIN
  PERFORM public.complaint_scope_require(public.complaint_id_for('rfi', p_rfi_id));
  IF NOT (public.is_super_admin(auth.uid()) OR public.has_complaint_perm(auth.uid(), 'edit')) THEN
    RAISE EXCEPTION 'not_authorised';
  END IF;

  SELECT complaint_id, status INTO v_complaint, v_status FROM public.complaint_rfis WHERE id = p_rfi_id FOR UPDATE;
  IF v_complaint IS NULL THEN RAISE EXCEPTION 'rfi_not_found'; END IF;
  IF v_status IN ('closed','cancelled') THEN
    RAISE EXCEPTION 'This information request is already closed.' USING ERRCODE = '22023';
  END IF;

  UPDATE public.complaint_rfis
  SET status = 'closed', closure_notes = NULLIF(btrim(coalesce(p_notes,'')), ''),
      closed_by = auth.uid(), closed_at = now()
  WHERE id = p_rfi_id;

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value)
  VALUES (auth.uid(), 'complaint.rfi_closed', 'complaint', v_complaint,
          jsonb_build_object('rfi_id', p_rfi_id, 'notes', p_notes));
END;
$function$;

-- 3. Complaint tracking.
CREATE OR REPLACE FUNCTION public.get_public_complaint_tracking_v2(p_reference text, p_access_code text DEFAULT NULL::text, p_email text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_c record;
  v_cred record;
  v_hash text;
  v_ok boolean := false;
  v_uid uuid := auth.uid();
BEGIN
  IF p_reference IS NULL OR length(btrim(p_reference)) < 4 THEN
    RETURN jsonb_build_object('found', false);
  END IF;

  SELECT id, email, complainant_id INTO v_c
    FROM public.complaints WHERE complaint_number = btrim(p_reference) LIMIT 1;

  -- Uniform response: never disclose whether the reference exists.
  IF NOT FOUND THEN
    RETURN jsonb_build_object('found', false);
  END IF;

  -- Signed-in complainant: only the account that filed it. Signing up with the address on a
  -- complaint proves nothing about who owns that address, so everyone else uses the access code.
  IF v_uid IS NOT NULL AND v_c.complainant_id = v_uid THEN
    v_ok := true;
  END IF;

  IF NOT v_ok AND NULLIF(btrim(coalesce(p_access_code,'')),'') IS NOT NULL THEN
    SELECT * INTO v_cred FROM public.complaint_tracking_credentials
     WHERE complaint_id = v_c.id AND revoked_at IS NULL
       AND (expires_at IS NULL OR expires_at > now())
     FOR UPDATE;
    IF FOUND AND (v_cred.locked_until IS NULL OR v_cred.locked_until <= now()) THEN
      v_hash := encode(extensions.digest(upper(btrim(p_access_code)) || ':' || v_c.id::text, 'sha256'),'hex');
      IF v_hash = v_cred.code_hash THEN
        v_ok := true;
        UPDATE public.complaint_tracking_credentials
           SET last_used_at = now(), use_count = use_count + 1, failed_attempts = 0, locked_until = NULL
         WHERE id = v_cred.id;
      ELSIF v_cred.pending_code_hash IS NOT NULL AND v_hash = v_cred.pending_code_hash
            AND v_cred.pending_issued_at > now() - interval '24 hours' THEN
        -- First use of a replacement code promotes it; the earlier code stops working.
        v_ok := true;
        UPDATE public.complaint_tracking_credentials
           SET code_hash = pending_code_hash, code_hint = pending_code_hint, issued_at = pending_issued_at,
               pending_code_hash = NULL, pending_code_hint = NULL, pending_issued_at = NULL,
               last_used_at = now(), use_count = use_count + 1, failed_attempts = 0, locked_until = NULL
         WHERE id = v_cred.id;
      ELSE
        UPDATE public.complaint_tracking_credentials
           SET failed_attempts = CASE WHEN failed_attempts + 1 >= 5 THEN 0 ELSE failed_attempts + 1 END,
               locked_until = CASE WHEN failed_attempts + 1 >= 5 THEN now() + interval '30 minutes' ELSE locked_until END
         WHERE id = v_cred.id;
      END IF;
    END IF;
  END IF;

  -- An email address alone is not a tracking credential (p_email is ignored).

  IF NOT v_ok THEN
    RETURN jsonb_build_object('found', false);
  END IF;

  RETURN public.get_public_complaint_tracking_raw(btrim(p_reference), v_c.email);
END;
$function$;

-- 4. A recorded resolution is not overwritten.
CREATE OR REPLACE FUNCTION public.resolve_complaint(_id uuid, _resolution text)
 RETURNS complaints
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  actor uuid := auth.uid();
  before_row public.complaints%ROWTYPE;
  after_row public.complaints%ROWTYPE;
BEGIN
  PERFORM public.complaint_scope_require(_id);
  IF actor IS NULL THEN RAISE EXCEPTION 'not authenticated' USING ERRCODE='28000'; END IF;
  IF NOT public.has_complaint_perm(actor, 'resolve') THEN
    RAISE EXCEPTION 'permission denied: complaint_management.resolve' USING ERRCODE='42501';
  END IF;
  IF _resolution IS NULL OR length(btrim(_resolution)) < 5 THEN
    RAISE EXCEPTION 'resolution notes required (min 5 chars)' USING ERRCODE='22023';
  END IF;
  SELECT * INTO before_row FROM public.complaints WHERE id = _id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'complaint not found' USING ERRCODE='P0002'; END IF;
  IF before_row.status = 'resolved' THEN
    RAISE EXCEPTION 'This complaint is already resolved, so its resolution cannot be replaced.' USING ERRCODE='22023';
  END IF;
  IF before_row.status NOT IN ('submitted','under_investigation') THEN
    RAISE EXCEPTION 'invalid transition from % to resolved', before_row.status USING ERRCODE='22023';
  END IF;

  UPDATE public.complaints
     SET status = 'resolved',
         resolution = btrim(_resolution),
         resolved_at = COALESCE(resolved_at, now()),
         updated_at = now()
   WHERE id = _id
  RETURNING * INTO after_row;

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, old_value, new_value)
  VALUES (actor, 'complaint.resolved', 'complaint', _id,
          jsonb_build_object('status', before_row.status),
          jsonb_build_object('status', after_row.status, 'resolution', after_row.resolution));
  RETURN after_row;
END;
$function$;

CREATE OR REPLACE FUNCTION public.resolve_complaint(_id uuid, _resolution text, _expected_updated_at timestamp with time zone)
 RETURNS complaints
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  actor uuid := auth.uid();
  before_row public.complaints%ROWTYPE;
  after_row  public.complaints%ROWTYPE;
BEGIN
  PERFORM public.complaint_scope_require(_id);
  IF actor IS NULL THEN RAISE EXCEPTION 'not authenticated' USING ERRCODE='28000'; END IF;
  IF NOT public.has_complaint_perm(actor, 'resolve') THEN
    RAISE EXCEPTION 'permission denied: complaint_management.resolve' USING ERRCODE='42501';
  END IF;
  IF _resolution IS NULL OR length(btrim(_resolution)) < 5 THEN
    RAISE EXCEPTION 'resolution notes required (min 5 chars)' USING ERRCODE='22023';
  END IF;
  PERFORM public._assert_complaint_fresh(_id, _expected_updated_at);
  SELECT * INTO before_row FROM public.complaints WHERE id = _id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'complaint not found' USING ERRCODE='P0002'; END IF;
  IF before_row.status = 'resolved' THEN
    RAISE EXCEPTION 'This complaint is already resolved, so its resolution cannot be replaced.' USING ERRCODE='22023';
  END IF;
  IF before_row.status NOT IN ('submitted','under_investigation') THEN
    RAISE EXCEPTION 'invalid transition from % to resolved', before_row.status USING ERRCODE='22023';
  END IF;

  UPDATE public.complaints
     SET status = 'resolved',
         resolution = btrim(_resolution),
         resolved_at = COALESCE(resolved_at, now()),
         updated_at = now()
   WHERE id = _id
  RETURNING * INTO after_row;

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, old_value, new_value)
  VALUES (actor, 'complaint.resolved', 'complaint', _id,
          jsonb_build_object('status', before_row.status),
          jsonb_build_object('status', after_row.status, 'resolution', after_row.resolution));
  RETURN after_row;
END;
$function$;


-- 5. A finished review action cannot be waived.
CREATE OR REPLACE FUNCTION public.thematic_review_action_waive(_action_id uuid, _override_id uuid, _reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid; _before jsonb; _after jsonb;
BEGIN
  _uid := public.thematic_require('initiate_thematic_review');
  IF _override_id IS NULL THEN
    RAISE EXCEPTION 'A recorded override is required to waive an action' USING ERRCODE='22023';
  END IF;
  SELECT to_jsonb(a) INTO _before FROM public.thematic_review_actions a WHERE a.id=_action_id FOR UPDATE;
  IF _before IS NULL THEN RAISE EXCEPTION 'Action not found' USING ERRCODE='P0002'; END IF;
  IF _before->>'status' IN ('completed','waived','cancelled') THEN
    RAISE EXCEPTION 'This action is already %, so it cannot be waived.', _before->>'status' USING ERRCODE='22023';
  END IF;
  UPDATE public.thematic_review_actions SET status='waived', waiver_override_id=_override_id, updated_at=now()
  WHERE id=_action_id RETURNING to_jsonb(thematic_review_actions) INTO _after;
  PERFORM public.log_compliance_audit('OVERRIDE'::compliance_audit_action,'thematic_review_action',_action_id::text,_before,_after,_reason);
  RETURN _after;
END; $function$;

-- 6. A deactivated account opens nothing, even while an earlier session lasts.
CREATE OR REPLACE FUNCTION public.can_user_access_licensee(_user_id uuid, _target_licensee_id uuid, _target_sector_id uuid DEFAULT NULL::uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT
    _user_id IS NOT NULL
    AND _target_licensee_id IS NOT NULL
    AND NOT EXISTS (SELECT 1 FROM public.profiles ps WHERE ps.id = _user_id AND ps.status = 'inactive')
    AND (
      -- Primary User: profile directly linked to the licensee
      EXISTS (
        SELECT 1 FROM public.profiles p
        WHERE p.id = _user_id
          AND p.licensee_id = _target_licensee_id
      )
      OR
      -- Original license holder: the licensee row links to a license whose
      -- holder_id is the current user (covers pre_license_users-created
      -- accounts whose profile.licensee_id was never backfilled).
      EXISTS (
        SELECT 1
        FROM public.licensees l
        JOIN public.licenses lic ON lic.id = l.license_id
        WHERE l.id = _target_licensee_id
          AND lic.holder_id = _user_id
          AND (
            _target_sector_id IS NULL
            OR lic.sector_id IS NULL
            OR lic.sector_id = _target_sector_id
          )
      )
      OR
      -- PPOC: active mapping, sector match when target sector is provided
      EXISTS (
        SELECT 1
        FROM public.ppoc_entity_mappings m
        JOIN public.licensees l ON l.id = m.licensee_id
        WHERE m.ppoc_user_id = _user_id
          AND m.is_active = true
          AND m.licensee_id = _target_licensee_id
          AND (
            _target_sector_id IS NULL
            OR EXISTS (
              SELECT 1 FROM public.ppoc_mapping_sectors s
              WHERE s.mapping_id = m.id
                AND s.sector_id = _target_sector_id
            )
          )
          AND (
            l.sector_id IS NULL
            OR EXISTS (
              SELECT 1 FROM public.ppoc_mapping_sectors s
              WHERE s.mapping_id = m.id
                AND s.sector_id = l.sector_id
            )
          )
      )
    )
$function$;

CREATE OR REPLACE FUNCTION public.can_access_review_entity(_user_id uuid, _entity_type text, _entity_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  _step uuid;
  _ok boolean;
BEGIN
  IF _user_id IS NULL OR _entity_id IS NULL THEN
    RETURN false;
  END IF;
  IF EXISTS (SELECT 1 FROM public.profiles ps WHERE ps.id = _user_id AND ps.status = 'inactive') THEN
    RETURN false;
  END IF;

  IF _entity_type = 'application' AND NOT public.application_within_responsibility(_user_id,_entity_id) THEN
    RETURN false;
  END IF;

  IF public.is_collab_admin(_user_id) THEN
    RETURN true;
  END IF;

  IF _entity_type = 'application' THEN
    SELECT true INTO _ok FROM public.applications WHERE id = _entity_id AND applicant_id = _user_id;
    IF _ok THEN RETURN true; END IF;
  ELSIF _entity_type = 'registration' THEN
    SELECT true INTO _ok FROM public.registrations WHERE id = _entity_id AND user_id = _user_id;
    IF _ok THEN RETURN true; END IF;
  ELSIF _entity_type = 'complaint' THEN
    SELECT true INTO _ok FROM public.complaints WHERE id = _entity_id AND complainant_id = _user_id;
    IF _ok THEN RETURN true; END IF;
  ELSIF _entity_type = 'return' THEN
    SELECT true INTO _ok FROM public.returns_filed r
      WHERE r.id = _entity_id
        AND ((r.created_by = _user_id AND NOT public.has_external_role(_user_id))
             OR EXISTS (SELECT 1 FROM public.entity_user_access eua
                         WHERE (eua.entity_id = r.entity_id AND eua.user_id = _user_id) AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date)));
    IF _ok THEN RETURN true; END IF;
  END IF;

  SELECT ctx.step_id INTO _step
    FROM public.current_workflow_step_for(_entity_type, _entity_id) ctx
   LIMIT 1;

  IF _step IS NULL THEN
    RETURN false;
  END IF;

  SELECT true INTO _ok
    FROM public.review_step_permissions rsp
    JOIN public.user_dynamic_roles udr ON udr.role_id = rsp.role_id
   WHERE rsp.step_id = _step
     AND udr.user_id = _user_id
     AND rsp.enabled = true
     AND rsp.can_view = true
   LIMIT 1;

  RETURN COALESCE(_ok, false);
END;
$function$;

-- 7. Legal referrals carry the real return time and officer.
CREATE OR REPLACE FUNCTION public.tg_legal_referral_transition()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
DECLARE
  v_allowed boolean := false;
  v_opinions int := 0;
BEGIN
  IF NEW.status IS DISTINCT FROM OLD.status THEN
    v_allowed := (OLD.status, NEW.status) IN (
      ('referred','in_review'),
      ('referred','cancelled'),
      ('in_review','returned'),
      ('in_review','cancelled'),
      ('returned','completed'),
      ('returned','in_review')
    );
    IF NOT v_allowed THEN
      RAISE EXCEPTION 'LEGAL_REFERRAL_INVALID_TRANSITION: % -> %', OLD.status, NEW.status
        USING ERRCODE = 'check_violation';
    END IF;

    IF NEW.status = 'returned' THEN
      SELECT count(*) INTO v_opinions
      FROM public.application_legal_notes n
      WHERE n.referral_id = NEW.id;
      IF v_opinions = 0 THEN
        RAISE EXCEPTION 'LEGAL_REFERRAL_OPINION_REQUIRED: record a legal opinion before returning the referral to the case'
          USING ERRCODE = 'check_violation';
      END IF;
      NEW.returned_at := CASE WHEN auth.uid() IS NULL THEN coalesce(NEW.returned_at, now()) ELSE now() END;
      NEW.returned_by := coalesce(auth.uid(), NEW.returned_by);
    END IF;
  END IF;

  -- The return is stamped only by the return step.
  IF NEW.status IS NOT DISTINCT FROM OLD.status OR NEW.status <> 'returned' THEN
    NEW.returned_at := OLD.returned_at;
    NEW.returned_by := OLD.returned_by;
  END IF;

  -- Provenance columns are immutable.
  IF NEW.application_id IS DISTINCT FROM OLD.application_id
     OR NEW.referred_by IS DISTINCT FROM OLD.referred_by
     OR NEW.requested_at IS DISTINCT FROM OLD.requested_at
     OR NEW.referral_reason IS DISTINCT FROM OLD.referral_reason
  THEN
    RAISE EXCEPTION 'LEGAL_REFERRAL_IMMUTABLE: referral provenance cannot be changed'
      USING ERRCODE = 'insufficient_privilege';
  END IF;

  NEW.updated_at := now();
  RETURN NEW;
END;
$function$;


-- Published workflow versions are written only by the publish step.
DROP POLICY IF EXISTS workflow_versions_write ON public.approval_workflow_versions;

CREATE OR REPLACE FUNCTION public.approval_workflow_direct_write_guard() RETURNS trigger
LANGUAGE plpgsql SET search_path = public AS $$
BEGIN
  IF current_user NOT IN ('authenticated','anon') THEN RETURN NEW; END IF;
  IF TG_OP = 'INSERT' THEN
    NEW.current_published_version_id := NULL;
  ELSIF NEW.current_published_version_id IS DISTINCT FROM OLD.current_published_version_id THEN
    RAISE EXCEPTION 'The published version changes only when a workflow is published.' USING ERRCODE = '42501';
  END IF;
  RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS trg_approval_workflow_direct_write_guard ON public.approval_workflows;
CREATE TRIGGER trg_approval_workflow_direct_write_guard BEFORE INSERT OR UPDATE OF current_published_version_id
  ON public.approval_workflows FOR EACH ROW EXECUTE FUNCTION public.approval_workflow_direct_write_guard();

-- Escalation decisions, bulk-import totals, AI review actions, assigned form versions and AI
-- assessments are recorded only by the commands that own them.
DROP POLICY IF EXISTS esc_cases_write ON public.complaint_escalation_cases;
DROP POLICY IF EXISTS cib_write ON public.complaint_import_batches;
DROP POLICY IF EXISTS cib_update ON public.complaint_import_batches;
DROP POLICY IF EXISTS cir_write ON public.complaint_import_rows;
DROP POLICY IF EXISTS aia_insert ON public.ai_insight_actions;
DROP POLICY IF EXISTS application_form_versions_write ON public.application_form_versions;
DROP POLICY IF EXISTS application_ai_assessments_write ON public.application_ai_assessments;
CREATE POLICY application_ai_assessments_decide ON public.application_ai_assessments FOR UPDATE TO authenticated
  USING ((SELECT public.is_super_admin((SELECT auth.uid())))
      OR (SELECT public.has_permission((SELECT auth.uid()), 'application_management', 'edit'))
      OR (SELECT public.has_permission((SELECT auth.uid()), 'application_management', 'workflow_action')))
  WITH CHECK ((SELECT public.is_super_admin((SELECT auth.uid())))
      OR (SELECT public.has_permission((SELECT auth.uid()), 'application_management', 'edit'))
      OR (SELECT public.has_permission((SELECT auth.uid()), 'application_management', 'workflow_action')));

-- AI insights: authorship is the signed-in user; the review outcome comes only from the review command.
CREATE OR REPLACE FUNCTION public.ai_insights_direct_write_guard() RETURNS trigger
LANGUAGE plpgsql SET search_path = public AS $$
BEGIN
  IF current_user NOT IN ('authenticated','anon') THEN RETURN NEW; END IF;
  IF TG_OP = 'INSERT' THEN
    NEW.generated_by := auth.uid();
    NEW.generated_at := now();
    NEW.created_at := now();
    NEW.feedback := NULL; NEW.feedback_by := NULL; NEW.feedback_at := NULL;
    RETURN NEW;
  END IF;
  IF (to_jsonb(NEW) - ARRAY['feedback','feedback_by','feedback_at','updated_at'])
     IS DISTINCT FROM (to_jsonb(OLD) - ARRAY['feedback','feedback_by','feedback_at','updated_at']) THEN
    RAISE EXCEPTION 'Only feedback can be added to an AI insight here. Use the review step to record a decision.' USING ERRCODE = '42501';
  END IF;
  NEW.feedback_by := auth.uid();
  NEW.feedback_at := now();
  RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS trg_ai_insights_direct_write_guard ON public.ai_insights;
CREATE TRIGGER trg_ai_insights_direct_write_guard BEFORE INSERT OR UPDATE ON public.ai_insights
  FOR EACH ROW EXECUTE FUNCTION public.ai_insights_direct_write_guard();

-- Legal opinions and export records carry the server's time.
CREATE OR REPLACE FUNCTION public.stamp_created_at_on_direct_insert() RETURNS trigger
LANGUAGE plpgsql SET search_path = public AS $$
BEGIN
  IF current_user IN ('authenticated','anon') THEN NEW.created_at := now(); END IF;
  RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS trg_legal_notes_server_time ON public.application_legal_notes;
CREATE TRIGGER trg_legal_notes_server_time BEFORE INSERT ON public.application_legal_notes
  FOR EACH ROW EXECUTE FUNCTION public.stamp_created_at_on_direct_insert();
DROP TRIGGER IF EXISTS trg_audit_export_jobs_server_time ON public.audit_export_jobs;
CREATE TRIGGER trg_audit_export_jobs_server_time BEFORE INSERT ON public.audit_export_jobs
  FOR EACH ROW EXECUTE FUNCTION public.stamp_created_at_on_direct_insert();

-- Draft form versions are for regulator staff. Published and earlier versions stay readable, so
-- existing applications keep showing the version they were filled on.
DROP POLICY IF EXISTS "Anyone reads form versions" ON public.form_versions;
CREATE POLICY "Anyone reads form versions" ON public.form_versions FOR SELECT TO authenticated
  USING (status IS DISTINCT FROM 'draft' OR (SELECT public.is_internal_staff((SELECT auth.uid()))));

-- The unused direct route to create an organisation is closed; registration uses its own step.
REVOKE EXECUTE ON FUNCTION public.wb_onboarding_provision_entity(jsonb) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.wb_onboarding_provision_entity(jsonb) TO service_role;
