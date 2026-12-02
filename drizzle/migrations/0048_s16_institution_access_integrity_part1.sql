-- S16 (DEF-E4-22) PROPOSED, NOT APPLIED. One shared rule per store, used by every access routine below.
CREATE OR REPLACE FUNCTION public.entity_link_current(_is_active boolean, _start timestamptz, _end timestamptz)
RETURNS boolean LANGUAGE sql STABLE SET search_path TO 'public' AS $fn$
  SELECT COALESCE(_is_active, false) AND (_start IS NULL OR _start <= now()) AND (_end IS NULL OR _end > now());
$fn$;
CREATE OR REPLACE FUNCTION public.entity_membership_current(_status text, _from timestamptz, _to timestamptz)
RETURNS boolean LANGUAGE sql STABLE SET search_path TO 'public' AS $fn$
  SELECT upper(COALESCE(_status, '')) = 'APPROVED' AND (_from IS NULL OR _from <= now()) AND (_to IS NULL OR _to > now());
$fn$;
REVOKE ALL ON FUNCTION public.entity_link_current(boolean, timestamptz, timestamptz) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.entity_membership_current(text, timestamptz, timestamptz) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.entity_link_current(boolean, timestamptz, timestamptz) TO authenticated, anon, service_role;
GRANT EXECUTE ON FUNCTION public.entity_membership_current(text, timestamptz, timestamptz) TO authenticated, anon, service_role;

CREATE OR REPLACE FUNCTION public.application_draft_save(_application_id uuid, _data jsonb, _license_type text DEFAULT NULL::text, _regulator_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_app public.applications;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'AUTH_REQUIRED: You must be signed in to save an application.'
      USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_app FROM public.applications WHERE id = _application_id;
  IF v_app.id IS NULL THEN
    RAISE EXCEPTION 'APPLICATION_NOT_FOUND: Application % does not exist.', _application_id
      USING ERRCODE = 'P0002';
  END IF;

  IF NOT (
    public.is_super_admin(v_uid)
    OR v_app.applicant_id = v_uid
    OR public.has_permission(v_uid, 'application_management', 'edit')
    OR EXISTS (
      SELECT 1 FROM public.entity_user_memberships m
       WHERE (m.user_id = v_uid AND m.status = 'APPROVED'
         AND m.entity_id = v_app.entity_id) AND public.entity_membership_current(m.status, m.effective_from, m.effective_to)
    )
  ) THEN
    RAISE EXCEPTION 'APPLICATION_EDIT_FORBIDDEN: You do not have permission to edit this application.'
      USING ERRCODE = '42501';
  END IF;

  IF COALESCE(v_app.status, 'draft') NOT IN (
    'draft', 'in_progress', 'returned', 'returned_for_correction', 'info_requested', 'query_raised',
    'resubmission_required', 'resubmission_requested', 'pending_payment'
  ) AND NOT public.is_super_admin(v_uid)
    AND NOT public.has_permission(v_uid, 'application_management', 'edit') THEN
    RAISE EXCEPTION 'APPLICATION_NOT_EDITABLE: This application is not currently open for editing.'
      USING ERRCODE = '42501';
  END IF;

  IF v_app.status IN ('in_progress','submitted') AND v_app.submitted_at IS NOT NULL
     AND NOT public.is_super_admin(v_uid)
     AND NOT public.has_permission(v_uid, 'application_management', 'edit') THEN
    RAISE EXCEPTION 'APPLICATION_UNDER_REVIEW: This application is under regulator review and cannot be edited.'
      USING ERRCODE = '42501';
  END IF;

  UPDATE public.applications
     SET data = COALESCE(_data, data),
         license_type = COALESCE(NULLIF(trim(COALESCE(_license_type, '')), ''), license_type),
         regulator_id = COALESCE(_regulator_id, regulator_id),
         updated_at = now()
   WHERE id = _application_id;

  RETURN jsonb_build_object('success', true, 'application_id', _application_id);
END;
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
        AND (r.created_by = _user_id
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

CREATE OR REPLACE FUNCTION public.can_read_fp_licensee(_user uuid, _licensee_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT public.is_super_admin(_user)
      OR public.has_permission(_user,'fit_and_proper','view_all_entities')
      OR (
        public.has_permission(_user,'fit_and_proper','view')
        AND (
          _licensee_id IS NULL
          OR public.user_has_entity_assignment(_user, _licensee_id,
               public.regulatory_function_for_module('fit_and_proper'))
          OR EXISTS (SELECT 1 FROM public.entity_user_access eua
                      WHERE (eua.entity_id=_licensee_id AND eua.user_id=_user) AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date))
        )
      );
$function$;

CREATE OR REPLACE FUNCTION public.can_read_license(_user uuid, _license_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  h_id uuid;
  s_id uuid;
  app_id uuid;
  lic_entity uuid;
BEGIN
  IF _user IS NULL OR _license_id IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_user) THEN RETURN true; END IF;

  SELECT holder_id, sector_id, application_id
    INTO h_id, s_id, app_id
  FROM public.licenses WHERE id = _license_id;

  -- Supervisory / internal scoped access (unchanged)
  IF public.has_scoped_permission(_user, 'license_management', 'view', h_id, s_id, NULL) THEN RETURN true; END IF;

  -- Holder side: the licence holder account itself
  IF h_id IS NOT NULL AND h_id = _user THEN RETURN true; END IF;

  -- Holder side: applicant on the originating application
  IF app_id IS NOT NULL AND EXISTS (
    SELECT 1 FROM public.applications a
    WHERE a.id = app_id AND a.applicant_id = _user
  ) THEN RETURN true; END IF;

  -- Entity linked to this licence
  SELECT id INTO lic_entity FROM public.licensees WHERE license_id = _license_id LIMIT 1;

  IF lic_entity IS NOT NULL THEN
    IF public.can_read_licensee(_user, lic_entity) THEN RETURN true; END IF;
    IF EXISTS (
      SELECT 1 FROM public.entity_user_access ea
      WHERE (ea.user_id = _user
        AND ea.entity_id = lic_entity
        AND ea.is_active = true
        AND (ea.end_date IS NULL OR ea.end_date >= CURRENT_DATE)) AND public.entity_link_current(ea.is_active, ea.start_date, ea.end_date)
    ) THEN RETURN true; END IF;
  END IF;

  -- Legacy path: holder_id treated as a licensee id (older data)
  IF h_id IS NOT NULL AND public.can_read_licensee(_user, h_id) THEN RETURN true; END IF;

  RETURN false;
END;
$function$;

CREATE OR REPLACE FUNCTION public.can_read_prudential_entity(_user uuid, _entity_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT public.is_super_admin(_user)
      OR public.has_permission(_user,'prudential_supervision','view_all_entities')
      OR (
        public.has_permission(_user,'prudential_supervision','view')
        AND (
          _entity_id IS NULL
          OR public.user_has_entity_assignment(_user, _entity_id,
               public.regulatory_function_for_module('prudential_supervision'))
          OR EXISTS (SELECT 1 FROM public.entity_user_access eua
                      WHERE (eua.entity_id=_entity_id AND eua.user_id=_user) AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date))
        )
      );
$function$;

CREATE OR REPLACE FUNCTION public.can_read_return_filed_row(_user_id uuid, _entity_id uuid, _on_behalf_of_licensee_id uuid, _created_by uuid, _return_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE s_id uuid; lic uuid := COALESCE(_entity_id, _on_behalf_of_licensee_id);
BEGIN
  IF _user_id IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_user_id) THEN RETURN true; END IF;
  IF public.has_permission(_user_id, 'returns_management', 'view_all_entities') THEN RETURN true; END IF;
  IF _created_by = _user_id THEN RETURN true; END IF;
  IF lic IS NOT NULL THEN
    SELECT sector_id INTO s_id FROM public.licensees WHERE id = lic;
    IF public.has_scoped_permission(_user_id, 'returns_management', 'view', lic, s_id, _created_by) THEN RETURN true; END IF;
  END IF;
  IF public.user_has_entity_assignment(_user_id, _entity_id)
     OR public.user_has_entity_assignment(_user_id, _on_behalf_of_licensee_id) THEN RETURN true; END IF;
  IF EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = _user_id AND p.licensee_id IS NOT NULL
             AND (p.licensee_id = _entity_id OR p.licensee_id = _on_behalf_of_licensee_id)) THEN RETURN true; END IF;
  IF EXISTS (SELECT 1 FROM public.entity_user_access eua
             WHERE (eua.user_id = _user_id AND eua.is_active = true
               AND (eua.end_date IS NULL OR eua.end_date > now())
               AND eua.entity_id = ANY (ARRAY[_entity_id, _on_behalf_of_licensee_id])) AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date)) THEN RETURN true; END IF;
  IF EXISTS (SELECT 1 FROM public.ppoc_mapped_licensee_ids(_user_id) AS m(licensee_id)
             WHERE m.licensee_id = _entity_id OR m.licensee_id = _on_behalf_of_licensee_id) THEN RETURN true; END IF;
  IF _return_id IS NOT NULL AND (
       public.external_can_access_return_filed(_user_id, _return_id, 'can_view_status')
    OR public.external_can_access_return_filed(_user_id, _return_id, 'can_submit_returns')
  ) THEN RETURN true; END IF;
  RETURN false;
END;
$function$;

CREATE OR REPLACE FUNCTION public.compliance_return_can_file(_user_id uuid, _license_id uuid, _on_behalf_of uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT
    _user_id IS NOT NULL
    AND (
      public.has_permission(_user_id, 'returns_management', 'edit')
      OR public.is_super_admin(_user_id)
      OR (
        _on_behalf_of IS NULL
        AND (
          EXISTS (SELECT 1 FROM public.entity_user_access a WHERE (a.user_id = _user_id) AND public.entity_link_current(a.is_active, a.start_date, a.end_date))
          OR EXISTS (SELECT 1 FROM public.entity_user_memberships m WHERE (m.user_id = _user_id) AND public.entity_membership_current(m.status, m.effective_from, m.effective_to))
        )
      )
      OR (
        _on_behalf_of IS NOT NULL
        AND (
          EXISTS (
            SELECT 1 FROM public.entity_user_access a
            WHERE (a.user_id = _user_id AND a.entity_id = _on_behalf_of) AND public.entity_link_current(a.is_active, a.start_date, a.end_date)
          )
          OR EXISTS (
            SELECT 1 FROM public.entity_user_memberships m
            WHERE (m.user_id = _user_id AND m.entity_id = _on_behalf_of) AND public.entity_membership_current(m.status, m.effective_from, m.effective_to)
          )
        )
      )
    );
$function$;