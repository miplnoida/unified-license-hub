-- Security closure for selected scan findings (2026-12-04). No business rows are changed.
-- Rollback: restore the previous bodies of supervisory_finding_can_read, address_projection_queue and
-- get_public_complaint_tracking; drop the two guard triggers; restore the two storage rules and the
-- template read rule. Never re-grant the four routines below to PUBLIC / anon / authenticated.

-- 1) Supervisory findings: readable only with the view permission of the finding's own domain.
CREATE OR REPLACE FUNCTION public.supervisory_finding_can_read(_f public.supervisory_finding)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT public.is_super_admin(auth.uid())
      OR (
        public.has_any_permission(auth.uid(), ARRAY[
          'supervisory_spine.view','prudential_supervision.view',
          'market_conduct.view','aml_supervision.view','inspection_management.view'])
        AND CASE upper(coalesce(_f.domain_code, 'PRUDENTIAL'))
              WHEN 'AML_CFT' THEN public.has_permission(auth.uid(), 'aml_supervision', 'view')
              WHEN 'MARKET_CONDUCT' THEN public.has_permission(auth.uid(), 'market_conduct', 'view')
              WHEN 'CONDUCT' THEN public.has_permission(auth.uid(), 'market_conduct', 'view')
              ELSE public.has_any_permission(auth.uid(), ARRAY[
                     'prudential_supervision.view','inspection_management.view','supervisory_spine.view'])
            END
        AND (_f.confidentiality <> 'CONFIDENTIAL'
             OR public.has_any_permission(auth.uid(), ARRAY[
                  'aml_supervision.view_confidential','supervisory_spine.view_confidential']))
      );
$function$;

-- 2) Legacy AML assessments: approval by direct table write needs approve authority.
CREATE OR REPLACE FUNCTION public.trg_aml_assessments_approval_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_may boolean;
  v_open text[] := ARRAY['draft','in_progress','submitted','pending_review','under_review','in_review','returned','returned_for_revision'];
BEGIN
  -- The trusted backend and owner-rights routines are not restricted here.
  IF current_user NOT IN ('authenticated', 'anon') THEN
    RETURN NEW;
  END IF;
  v_may := public.is_super_admin(v_uid) OR public.has_permission(v_uid, 'aml_supervision', 'approve');
  IF v_may THEN
    RETURN NEW;
  END IF;
  IF TG_OP = 'INSERT' THEN
    IF NOT (lower(coalesce(NEW.status, 'draft')) = ANY (v_open))
       OR NEW.approved_by IS NOT NULL OR NEW.approved_at IS NOT NULL THEN
      RAISE EXCEPTION 'aml_assessment_approval_requires_approve_permission' USING ERRCODE = '42501';
    END IF;
  ELSE
    IF NOT (lower(coalesce(OLD.status, 'draft')) = ANY (v_open))
       OR NOT (lower(coalesce(NEW.status, 'draft')) = ANY (v_open))
       OR NEW.approved_by IS DISTINCT FROM OLD.approved_by
       OR NEW.approved_at IS DISTINCT FROM OLD.approved_at THEN
      RAISE EXCEPTION 'aml_assessment_approval_requires_approve_permission' USING ERRCODE = '42501';
    END IF;
  END IF;
  RETURN NEW;
END $function$;

DROP TRIGGER IF EXISTS trg_aml_assessments_approval_guard ON public.aml_assessments;
CREATE TRIGGER trg_aml_assessments_approval_guard
  BEFORE INSERT OR UPDATE ON public.aml_assessments
  FOR EACH ROW EXECUTE FUNCTION public.trg_aml_assessments_approval_guard();

-- 3) Prudential assessments: status and sign-off details change only through the governed routines
--    (prudential_assessment_create / _save_draft / _transition run with owner rights and are unaffected).
CREATE OR REPLACE FUNCTION public.trg_prudential_assessments_direct_write_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
BEGIN
  IF current_user NOT IN ('authenticated', 'anon') THEN
    RETURN NEW;
  END IF;
  IF TG_OP = 'INSERT' THEN
    IF coalesce(NEW.status, 'draft') <> 'draft'
       OR NEW.submitted_at IS NOT NULL OR NEW.reviewed_by IS NOT NULL OR NEW.reviewed_at IS NOT NULL
       OR NEW.approved_by IS NOT NULL OR NEW.approved_at IS NOT NULL THEN
      RAISE EXCEPTION 'prudential_assessment_status_via_transition_only' USING ERRCODE = '42501';
    END IF;
  ELSE
    IF NEW.status IS DISTINCT FROM OLD.status
       OR NEW.submitted_at IS DISTINCT FROM OLD.submitted_at
       OR NEW.reviewed_by IS DISTINCT FROM OLD.reviewed_by
       OR NEW.reviewed_at IS DISTINCT FROM OLD.reviewed_at
       OR NEW.approved_by IS DISTINCT FROM OLD.approved_by
       OR NEW.approved_at IS DISTINCT FROM OLD.approved_at THEN
      RAISE EXCEPTION 'prudential_assessment_status_via_transition_only' USING ERRCODE = '42501';
    END IF;
  END IF;
  RETURN NEW;
END $function$;

DROP TRIGGER IF EXISTS trg_prudential_assessments_direct_write_guard ON public.prudential_assessments;
CREATE TRIGGER trg_prudential_assessments_direct_write_guard
  BEFORE INSERT OR UPDATE ON public.prudential_assessments
  FOR EACH ROW EXECUTE FUNCTION public.trg_prudential_assessments_direct_write_guard();

-- 4) Internal routines: no direct client execution (server and owner-rights callers keep working).
REVOKE EXECUTE ON FUNCTION public.application_reconcile_form_requirements(uuid) FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.portal_application_entity_ids(uuid) FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.portal_license_entity_ids(uuid) FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.record_return_breach(uuid, text, text, numeric, numeric, text, text) FROM PUBLIC, anon, authenticated;

-- 5) Unassigned-address queue: narrowed to the caller's regulators.
CREATE OR REPLACE FUNCTION public.address_projection_queue()
 RETURNS TABLE(source_kind text, source_id uuid, subject_label text, reason text, address_preview text)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid; _all boolean; _regs uuid[];
BEGIN
  _uid := public.address_require('view');
  _all := public.is_super_admin(_uid);
  _regs := coalesce(public.sec_user_regulators(_uid), ARRAY[]::uuid[]);

  RETURN QUERY
  -- fit & proper declarations whose person is not yet linked to a canonical party (B3 queue)
  SELECT 'FP_DECLARATION'::text, f.id, f.full_name::text,
         'UNRESOLVED_PERSON_IDENTITY'::text, left(f.address, 120)::text
    FROM public.fp_individuals f
   WHERE coalesce(btrim(f.address), '') <> ''
     AND NOT EXISTS (SELECT 1 FROM public.fp_individual_party_links l WHERE l.fp_individual_id = f.id)
     AND (_all OR f.regulator_id = ANY (_regs))
  UNION ALL
  -- registrations holding an address but not yet bound to an entity
  SELECT 'REGISTRATION'::text, r.id, coalesce(r.applicant_name, r.registration_reference)::text,
         'UNBOUND_REGISTRATION'::text, left(r.physical_address ->> 'street', 120)::text
    FROM public.registrations r
   WHERE jsonb_typeof(r.physical_address) = 'object'
     AND coalesce(btrim(r.physical_address ->> 'street'), '') <> ''
     AND NOT EXISTS (SELECT 1 FROM public.registration_entity_bindings b WHERE b.registration_id = r.id)
     AND (_all OR EXISTS (SELECT 1 FROM public.sectors s
                           WHERE s.id = r.sector_id AND s.regulator_id = ANY (_regs)))
  ORDER BY 1, 3;
END $function$;

-- 6) Older signed-in complaint tracking route: an account email is never a tracking credential.
DO $patch$
DECLARE v_def text; v_new text;
BEGIN
  SELECT pg_get_functiondef(p.oid) INTO v_def
    FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
   WHERE n.nspname = 'public' AND p.proname = 'get_public_complaint_tracking'
     AND pg_get_function_identity_arguments(p.oid) = 'p_reference text, p_email text';
  IF v_def IS NULL THEN
    RAISE EXCEPTION 'get_public_complaint_tracking(text, text) not found';
  END IF;
  v_new := regexp_replace(v_def,
    'OR \(v_caller_email IS NOT NULL.*?= v_caller_email\)',
    '-- an account email is never a tracking credential (use an access code)');
  IF v_new = v_def THEN
    IF position('never a tracking credential' in v_def) = 0 THEN
      RAISE EXCEPTION 'get_public_complaint_tracking: email admission clause not found';
    END IF;
  ELSE
    EXECUTE v_new;
  END IF;
END $patch$;

-- 7) Return notification templates: staff of the returns or settings areas only.
DROP POLICY IF EXISTS "return_notification_templates_read" ON public.return_notification_templates;
CREATE POLICY "return_notification_templates_read" ON public.return_notification_templates
  FOR SELECT TO authenticated
  USING ((SELECT public.is_super_admin((SELECT auth.uid())))
      OR (SELECT public.has_permission((SELECT auth.uid()), 'returns_management', 'view'))
      OR (SELECT public.has_permission((SELECT auth.uid()), 'settings', 'view')));

-- 8) Registration uploads: only inside the folder of a live upload permission.
CREATE OR REPLACE FUNCTION public.sec_registration_upload_allowed(_name text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM public.registration_upload_capabilities c
     WHERE c.id::text = (string_to_array(_name, '/'))[2]
       AND c.revoked_at IS NULL
       AND c.status = 'BOUND_JOURNEY'
       AND c.expires_at > now());
$function$;
REVOKE ALL ON FUNCTION public.sec_registration_upload_allowed(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.sec_registration_upload_allowed(text) TO anon, authenticated, service_role;

ALTER POLICY "Allow anon registration uploads" ON storage.objects
  WITH CHECK (bucket_id = 'secure-documents'
              AND (storage.foldername(name))[1] = 'registrations'
              AND public.sec_registration_upload_allowed(name));
ALTER POLICY "Authenticated registration uploads" ON storage.objects
  WITH CHECK (bucket_id = 'secure-documents'
              AND (storage.foldername(name))[1] = 'registrations'
              AND public.sec_registration_upload_allowed(name));

-- Read-back: the four internal routines are closed to signed-in and signed-out callers.
DO $check$
BEGIN
  IF has_function_privilege('authenticated', 'public.application_reconcile_form_requirements(uuid)', 'EXECUTE')
     OR has_function_privilege('authenticated', 'public.portal_application_entity_ids(uuid)', 'EXECUTE')
     OR has_function_privilege('authenticated', 'public.portal_license_entity_ids(uuid)', 'EXECUTE')
     OR has_function_privilege('authenticated', 'public.record_return_breach(uuid, text, text, numeric, numeric, text, text)', 'EXECUTE')
     OR has_function_privilege('anon', 'public.record_return_breach(uuid, text, text, numeric, numeric, text, text)', 'EXECUTE') THEN
    RAISE EXCEPTION 'internal routines are still executable by clients';
  END IF;
END $check$;