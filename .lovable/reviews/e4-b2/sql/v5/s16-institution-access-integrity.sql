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

CREATE OR REPLACE FUNCTION public.create_application_draft(_license_type text, _data jsonb DEFAULT '{}'::jsonb, _regulator_id uuid DEFAULT NULL::uuid)
 RETURNS applications
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_application public.applications;
  v_entity_id uuid;
  v_is_post boolean;
  v_is_staff boolean;
  v_license_id uuid := NULLIF(_data->>'license_id','')::uuid;
  v_claimed_entity uuid := NULLIF(_data->>'licensee_id','')::uuid;
  v_license_holder uuid;
  v_service_id text := NULLIF(_data->>'service_id','');
  v_applicability text;
  v_existing uuid;
  v_reg_id uuid := NULLIF(_data->>'registration_id','')::uuid;
  v_handoff record;
  v_ctx record;
  v_data jsonb := COALESCE(_data, '{}'::jsonb);
  v_regulator uuid := _regulator_id;
  v_trusted boolean := COALESCE(current_setting('app.workflow_mutation_context', true), '') = 'trusted';
  v_open_statuses text[] := ARRAY[
    'draft','in_progress','resubmission_requested','resubmission_required',
    'query_raised','returned_for_correction','info_requested'
  ];
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'AUTH_REQUIRED: You must be signed in to create an application draft.'
      USING ERRCODE = '42501';
  END IF;

  v_is_staff := public.is_super_admin(v_uid)
                OR public.has_permission(v_uid, 'application_management', 'create');

  IF NOT (
    v_is_staff
    OR public.has_role(v_uid, 'applicant'::public.app_role)
    OR public.has_role(v_uid, 'pre_licensee'::public.app_role)
    OR public.has_role(v_uid, 'licensee_primary'::public.app_role)
    OR public.has_role(v_uid, 'licensee_secondary'::public.app_role)
  ) THEN
    RAISE EXCEPTION 'APPLICATION_CREATE_FORBIDDEN: You do not have permission to create an application draft.'
      USING ERRCODE = '42501';
  END IF;

  SELECT m.entity_id INTO v_entity_id
    FROM public.entity_user_memberships m
    JOIN public.licensees l ON l.id = m.entity_id
   WHERE (m.user_id = v_uid AND m.status = 'APPROVED' AND l.merged_into_entity_id IS NULL) AND public.entity_membership_current(m.status, m.effective_from, m.effective_to)
   ORDER BY m.approved_at DESC NULLS LAST
   LIMIT 1;

  IF v_entity_id IS NULL THEN
    SELECT p.licensee_id INTO v_entity_id
      FROM public.profiles p JOIN public.licensees l ON l.id = p.licensee_id
     WHERE p.id = v_uid AND l.merged_into_entity_id IS NULL;
  END IF;

  IF v_entity_id IS NULL THEN
    SELECT l.id INTO v_entity_id
      FROM public.licensees l
     WHERE l.applicant_id = v_uid AND l.merged_into_entity_id IS NULL
     ORDER BY l.created_at
     LIMIT 1;
  END IF;

  v_is_post := (v_service_id IS NOT NULL)
               OR lower(COALESCE(_data->>'type','')) = 'post_license'
               OR v_license_id IS NOT NULL;

  IF v_is_post THEN
    v_applicability := public.post_license_service_applicability(
      NULLIF(v_service_id,'')::uuid, v_license_id
    );

    IF v_applicability <> 'OK' THEN
      RAISE EXCEPTION '%: %',
        v_applicability, public.post_license_applicability_message(v_applicability)
        USING ERRCODE = CASE
          WHEN v_applicability IN ('LICENSE_REQUIRED','LICENSE_NOT_FOUND',
                                   'POST_LICENSE_SERVICE_REQUIRED',
                                   'POST_LICENSE_SERVICE_NOT_FOUND') THEN '22023'
          ELSE '42501'
        END;
    END IF;

    SELECT * INTO v_ctx
      FROM public.resolve_post_license_intake_context(v_license_id, v_service_id::uuid);
    IF v_ctx.entity_id IS NULL THEN
      RAISE EXCEPTION 'LICENSE_NOT_FOUND: The selected licence could not be found.'
        USING ERRCODE = '22023';
    END IF;
    v_license_holder := v_ctx.entity_id;

    IF v_claimed_entity IS NOT NULL AND v_claimed_entity IS DISTINCT FROM v_license_holder THEN
      RAISE EXCEPTION 'LICENSE_ENTITY_MISMATCH: The selected licence does not belong to the selected entity.'
        USING ERRCODE = '42501';
    END IF;
    v_entity_id := v_license_holder;

    v_data := v_data || jsonb_build_object(
      'type', 'post_license',
      'license_id', v_license_id,
      'service_id', v_service_id,
      'licensee_id', v_entity_id,
      'sector_id', v_ctx.sector_id,
      'sub_sector_id', v_ctx.sub_sector_id,
      'category_id', v_ctx.category_id
    );
    v_regulator := COALESCE(v_regulator, v_ctx.regulator_id);

    IF NOT v_is_staff THEN
      IF NOT public.can_act_on_specific_license(v_license_id, v_license_holder, NULL, NULL, NULL)
         AND NOT COALESCE((
           v_data->>'is_renewal' = 'true'
           AND v_data->>'renewal_of_license_id' = v_license_id::text
           AND public.post_license_service_applicability(v_service_id::uuid, v_license_id) = 'OK'
           AND EXISTS (SELECT 1 FROM public.services s WHERE s.id = v_service_id::uuid AND s.name = 'Renew')
           AND EXISTS (
             SELECT 1 FROM public.licensees e
             WHERE e.id = v_license_holder AND e.merged_into_entity_id IS NULL
               AND (e.applicant_id = v_uid
                    OR EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = v_uid AND p.licensee_id = e.id)
                    OR EXISTS (SELECT 1 FROM public.entity_user_memberships m WHERE (m.user_id = v_uid AND m.entity_id = e.id AND m.status = 'APPROVED') AND public.entity_membership_current(m.status, m.effective_from, m.effective_to))
                    OR public.can_current_user_access_licensee(e.id, v_ctx.sector_id))
           )
           AND EXISTS (
             SELECT 1 FROM public.licenses l WHERE l.id = v_license_id
               AND lower(trim(l.status)) IN ('active','approved','issued','valid','in_good_standing','expired')
               AND l.valid_until IS NOT NULL
               AND CURRENT_DATE > l.valid_until::date + public.license_grace_days(l.sector_id,l.sub_sector_id,l.category_id)
           )
         ), false) THEN
        RAISE EXCEPTION 'LICENSE_ENTITLEMENT_REQUIRED: Post-licence services are only available for a licence that is approved, issued and in good standing for this sector.'
          USING ERRCODE = '42501';
      END IF;
    END IF;

    PERFORM pg_advisory_xact_lock(
      hashtextextended('post_license_request:' || v_license_id::text || ':' || v_service_id, 0)
    );

    SELECT a.id INTO v_existing
      FROM public.applications a
     WHERE COALESCE(a.data->>'license_id','') = v_license_id::text
       AND COALESCE(a.data->>'service_id','') = v_service_id
       AND a.status = ANY (public.post_license_open_statuses())
     ORDER BY a.created_at
     LIMIT 1;

    IF v_existing IS NOT NULL THEN
      RAISE EXCEPTION 'DUPLICATE_POST_LICENSE_REQUEST: %', v_existing
        USING ERRCODE = 'unique_violation',
              HINT = v_existing::text;
    END IF;
  ELSE
    IF NOT v_trusted THEN
      IF v_reg_id IS NULL THEN
        SELECT h.registration_id INTO v_reg_id
          FROM public.registration_licensing_handoffs h
          JOIN public.registrations r ON r.id = h.registration_id
         WHERE r.user_id = v_uid AND lower(r.status) = 'approved'
         ORDER BY h.created_at DESC
         LIMIT 1;
      END IF;

      IF v_reg_id IS NULL THEN
        RAISE EXCEPTION 'REGISTRATION_HANDOFF_REQUIRED: A new licence application requires an approved registration handoff.'
          USING ERRCODE = '42501';
      END IF;

      SELECT h.*, r.status AS reg_status, r.user_id AS reg_user
        INTO v_handoff
        FROM public.registration_licensing_handoffs h
        JOIN public.registrations r ON r.id = h.registration_id
       WHERE h.registration_id = v_reg_id
       ORDER BY h.created_at DESC
       LIMIT 1;

      IF NOT FOUND OR lower(COALESCE(v_handoff.reg_status,'')) <> 'approved' THEN
        RAISE EXCEPTION 'REGISTRATION_HANDOFF_REQUIRED: A new licence application requires an approved registration handoff.'
          USING ERRCODE = '42501';
      END IF;

      IF NOT v_is_staff AND v_handoff.reg_user IS DISTINCT FROM v_uid THEN
        RAISE EXCEPTION 'REGISTRATION_HANDOFF_FORBIDDEN: This registration handoff does not belong to you.'
          USING ERRCODE = '42501';
      END IF;

      -- Resume ONLY an application that is still open for editing. A withdrawn,
      -- rejected, cancelled, approved or already-submitted attempt is left
      -- untouched and a new attempt is created and linked below.
      SELECT a.* INTO v_application
        FROM public.registration_licensing_handoffs h
        JOIN public.applications a ON a.id = h.application_id
       WHERE h.registration_id = v_reg_id
         AND lower(COALESCE(a.status,'draft')) = ANY (v_open_statuses)
       ORDER BY a.updated_at DESC NULLS LAST, a.created_at DESC
       LIMIT 1;

      IF FOUND THEN
        RETURN v_application;
      END IF;
    END IF;
  END IF;

  INSERT INTO public.applications (
    applicant_id, license_type, status, data, regulator_id, entity_id
  )
  VALUES (
    v_uid,
    COALESCE(NULLIF(trim(_license_type), ''), 'Application'),
    'draft',
    v_data || CASE WHEN v_reg_id IS NOT NULL
      THEN jsonb_build_object('registration_id', v_reg_id) ELSE '{}'::jsonb END,
    v_regulator,
    v_entity_id
  )
  RETURNING * INTO v_application;

  IF NOT v_is_post AND v_reg_id IS NOT NULL THEN
    INSERT INTO public.registration_licensing_handoffs
      (registration_id, application_id, registration_reference, detail)
    SELECT v_reg_id, v_application.id, r.registration_reference,
           jsonb_build_object('license_type', v_application.license_type,
                              'source', 'create_application_draft')
      FROM public.registrations r
     WHERE r.id = v_reg_id
    ON CONFLICT (registration_id, application_id) DO NOTHING;
  END IF;

  RETURN v_application;
END $function$;

CREATE OR REPLACE FUNCTION public.entity_access_is_member(_uid uuid, _entity uuid, _primary_only boolean DEFAULT false)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (SELECT 1 FROM entity_user_memberships m JOIN entity_membership_roles r ON r.id = m.membership_role_id
    WHERE (m.user_id = _uid AND m.entity_id = _entity AND m.status = 'APPROVED'
      AND (m.effective_to IS NULL OR m.effective_to > now())
      AND (NOT _primary_only OR r.is_primary_representative)) AND public.entity_membership_current(m.status, m.effective_from, m.effective_to));
$function$;

CREATE OR REPLACE FUNCTION public.entity_external_read_access(_user_id uuid, _entity_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT _user_id IS NOT NULL AND _entity_id IS NOT NULL AND (
    EXISTS (
      SELECT 1 FROM public.entity_user_access ea
      WHERE (ea.user_id = _user_id
        AND ea.entity_id = _entity_id
        AND ea.is_active = true
        AND (ea.end_date IS NULL OR ea.end_date >= CURRENT_DATE)) AND public.entity_link_current(ea.is_active, ea.start_date, ea.end_date)
    )
    OR public.entity_membership_capability(_user_id, _entity_id, 'returns.view')
  );
$function$;

CREATE OR REPLACE FUNCTION public.entity_license_entitlements(target_licensee_id uuid DEFAULT NULL::uuid)
 RETURNS TABLE(license_id uuid, licensee_id uuid, licensee_name text, license_number text, license_type text, status text, effective_status text, regulator_id uuid, sector_id uuid, sector_name text, sub_sector_id uuid, sub_sector_name text, category_id uuid, category_name text, issued_at timestamp with time zone, valid_until timestamp with time zone, grace_period_days integer, grace_ends_on date, in_grace_period boolean, is_eligible_for_new_activity boolean)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
BEGIN
  IF v_uid IS NULL THEN
    RETURN;
  END IF;

  IF target_licensee_id IS NOT NULL
     AND NOT public.can_current_user_access_licensee(target_licensee_id, NULL)
     AND NOT public.is_super_admin(v_uid)
     AND NOT public.has_permission(v_uid, 'license_management', 'view') THEN
    RETURN;
  END IF;

  RETURN QUERY
  WITH scoped_entities AS (
    SELECT target_licensee_id AS id WHERE target_licensee_id IS NOT NULL
    UNION
    SELECT p.licensee_id FROM public.profiles p
     WHERE target_licensee_id IS NULL AND p.id = v_uid AND p.licensee_id IS NOT NULL
    UNION
    SELECT m.entity_id FROM public.entity_user_memberships m
     WHERE (target_licensee_id IS NULL AND m.user_id = v_uid AND m.status = 'APPROVED') AND public.entity_membership_current(m.status, m.effective_from, m.effective_to)
    UNION
    SELECT l.id FROM public.licensees l
     WHERE target_licensee_id IS NULL AND l.applicant_id = v_uid
  ),
  candidate AS (
    -- licences linked to one of the caller's entities
    SELECT lic.*, e.id AS ent_id
      FROM public.licenses lic
      JOIN scoped_entities e ON e.id = lic.holder_id
    UNION
    SELECT lic.*, lse.id AS ent_id
      FROM public.licenses lic
      JOIN public.licensees lse ON lse.license_id = lic.id
      JOIN scoped_entities e ON e.id = lse.id
    UNION
    SELECT lic.*, el.entity_id AS ent_id
      FROM public.licenses lic
      JOIN public.entity_licenses el ON el.license_id = lic.id
      JOIN scoped_entities e ON e.id = el.entity_id
    UNION
    -- licences held personally by the caller (applicant that later got licensed)
    SELECT lic.*, NULL::uuid AS ent_id
      FROM public.licenses lic
     WHERE target_licensee_id IS NULL AND lic.holder_id = v_uid
    UNION
    SELECT lic.*, NULL::uuid AS ent_id
      FROM public.licenses lic
      JOIN public.applications a ON a.id = lic.application_id
     WHERE target_licensee_id IS NULL AND a.applicant_id = v_uid
  ),
  dedup AS (
    SELECT DISTINCT ON (c.id) c.*
      FROM candidate c
     ORDER BY c.id, c.ent_id NULLS LAST
  ),
  computed AS (
    SELECT d.*,
           lower(trim(COALESCE(d.status, ''))) AS norm_status,
           public.license_grace_days(d.sector_id, d.sub_sector_id, d.category_id) AS gdays
      FROM dedup d
  )
  SELECT
    c.id,
    c.ent_id,
    lse.name,
    c.license_number,
    c.license_type,
    c.status,
    CASE
      WHEN c.norm_status IN ('suspended','revoked','cancelled','canceled','inactive','expired') THEN c.norm_status
      WHEN c.valid_until IS NOT NULL
           AND CURRENT_DATE > (c.valid_until::date + c.gdays) THEN 'expired'
      WHEN c.valid_until IS NOT NULL AND CURRENT_DATE > c.valid_until::date THEN 'active_grace'
      WHEN c.norm_status IN ('active','approved','issued','valid','in_good_standing') THEN 'active'
      ELSE COALESCE(NULLIF(c.norm_status,''), 'pending')
    END::text,
    c.regulator_id,
    c.sector_id, s.name,
    c.sub_sector_id, ss.name,
    c.category_id, cat.name,
    c.issued_at,
    c.valid_until,
    c.gdays,
    CASE WHEN c.valid_until IS NOT NULL THEN (c.valid_until::date + c.gdays) ELSE NULL END,
    (c.valid_until IS NOT NULL
      AND CURRENT_DATE > c.valid_until::date
      AND CURRENT_DATE <= (c.valid_until::date + c.gdays)),
    (
      c.norm_status IN ('active','approved','issued','valid','in_good_standing')
      AND (c.valid_until IS NULL OR CURRENT_DATE <= (c.valid_until::date + c.gdays))
    )
    FROM computed c
    LEFT JOIN public.licensees lse ON lse.id = c.ent_id
    LEFT JOIN public.sectors s ON s.id = c.sector_id
    LEFT JOIN public.sub_sectors ss ON ss.id = c.sub_sector_id
    LEFT JOIN public.categories cat ON cat.id = c.category_id
   ORDER BY 20 DESC, c.issued_at DESC NULLS LAST;
END $function$;

CREATE OR REPLACE FUNCTION public.entity_membership_capability(_user_id uuid, _entity_id uuid, _capability text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  WITH normalized AS (
    SELECT CASE _capability
             WHEN 'returns.view' THEN 'view_status'
             WHEN 'returns.submit' THEN 'submit'
             WHEN 'returns.respond' THEN 'respond_rfi'
             ELSE _capability
           END AS cap
  )
  SELECT EXISTS (
    SELECT 1 FROM public.entity_user_memberships m
      JOIN public.entity_membership_roles r ON r.id = m.membership_role_id
      LEFT JOIN public.entity_membership_role_permissions p ON p.membership_role_id = r.id
      CROSS JOIN normalized n
     WHERE (m.user_id = _user_id
       AND m.entity_id = _entity_id
       AND m.status = 'APPROVED'
       AND (m.effective_to IS NULL OR m.effective_to > now())
       AND (p.capability = n.cap OR r.is_primary_representative)) AND public.entity_membership_current(m.status, m.effective_from, m.effective_to)
  );
$function$;

CREATE OR REPLACE FUNCTION public.entity_self_profile(_entity_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v jsonb;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING ERRCODE = '42501';
  END IF;
  -- Only an approved, in-force member of this entity (or a super admin) may read it.
  IF NOT public.is_super_admin(auth.uid()) AND NOT EXISTS (
    SELECT 1 FROM public.entity_user_memberships m
     WHERE (m.user_id = auth.uid() AND m.entity_id = _entity_id AND m.status = 'APPROVED'
       AND (m.effective_to IS NULL OR m.effective_to > now())) AND public.entity_membership_current(m.status, m.effective_from, m.effective_to)
  ) THEN
    RAISE EXCEPTION 'Not a member of this entity' USING ERRCODE = '42501';
  END IF;

  SELECT jsonb_build_object(
    'entity', (SELECT jsonb_build_object(
        'id', l.id, 'name', l.name, 'status', l.status, 'created_at', l.created_at,
        'sector', s.name, 'sub_sector', ss.name, 'lead_regulator', r.name)
      FROM public.licensees l
      LEFT JOIN public.sectors s ON s.id = l.sector_id
      LEFT JOIN public.sub_sectors ss ON ss.id = l.sub_sector_id
      LEFT JOIN public.regulators r ON r.id = l.lead_regulator_id
      WHERE l.id = _entity_id),
    'licences', COALESCE((SELECT jsonb_agg(jsonb_build_object(
        'id', li.id, 'license_number', li.license_number, 'license_type', li.license_type,
        'status', li.status, 'issued_at', li.issued_at, 'valid_from', li.valid_from,
        'valid_until', li.valid_until) ORDER BY li.issued_at DESC NULLS LAST)
      FROM public.licenses li
      WHERE li.id = (SELECT license_id FROM public.licensees WHERE id = _entity_id)
         OR li.holder_id = _entity_id), '[]'::jsonb),
    'appointments', COALESCE((SELECT jsonb_agg(jsonb_build_object(
        'id', a.id, 'person', p.display_name, 'role', rt.label,
        'is_executive', a.is_executive, 'status', a.status,
        'approval_status', a.regulatory_approval_status,
        'effective_from', a.effective_from) ORDER BY rt.sort_order, p.display_name)
      FROM public.entity_appointments a
      JOIN public.parties p ON p.id = a.person_party_id
      LEFT JOIN public.role_types rt ON rt.id = a.role_type_id
      WHERE a.entity_id = _entity_id AND a.superseded_at IS NULL
        AND (a.effective_to IS NULL OR a.effective_to > now())), '[]'::jsonb),
    'members', COALESCE((SELECT jsonb_agg(jsonb_build_object(
        'id', m.id, 'full_name', pr.full_name, 'email', pr.email,
        'role', mr.label, 'is_primary', mr.is_primary_representative,
        'status', m.status, 'approved_at', m.approved_at) ORDER BY mr.is_primary_representative DESC, pr.full_name)
      FROM public.entity_user_memberships m
      LEFT JOIN public.profiles pr ON pr.id = m.user_id
      LEFT JOIN public.entity_membership_roles mr ON mr.id = m.membership_role_id
      WHERE m.entity_id = _entity_id AND m.status IN ('APPROVED','PENDING','VERIFIED')
        AND (m.effective_to IS NULL OR m.effective_to > now())), '[]'::jsonb)
  ) INTO v;
  RETURN v;
END $function$;

CREATE OR REPLACE FUNCTION public.entity_structure_can_view(_entity_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_uid uuid := auth.uid();
BEGIN
  IF v_uid IS NULL THEN RETURN false; END IF;
  RETURN public.has_permission(v_uid,'entity_membership','view')
      OR public.has_permission(v_uid,'license_management','view')
      OR EXISTS (SELECT 1 FROM public.entity_user_memberships m
                  WHERE (m.user_id = v_uid AND m.entity_id = _entity_id AND m.status = 'APPROVED') AND public.entity_membership_current(m.status, m.effective_from, m.effective_to));
END $function$;

CREATE OR REPLACE FUNCTION public.entity_structure_overview(_entity_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_uid uuid := auth.uid(); v_out jsonb;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
  IF NOT (
    public.has_permission(v_uid, 'entity_membership', 'view')
    OR public.has_permission(v_uid, 'license_management', 'view')
    OR EXISTS (SELECT 1 FROM public.entity_user_memberships m
                WHERE (m.user_id = v_uid AND m.entity_id = _entity_id AND m.status = 'APPROVED') AND public.entity_membership_current(m.status, m.effective_from, m.effective_to))
  ) THEN
    RAISE EXCEPTION 'Not permitted' USING ERRCODE = '42501';
  END IF;

  SELECT jsonb_build_object(
    'entity_id', l.id,
    'name', l.name,
    'party_id', l.party_id,
    'sector_id', l.sector_id,
    'sub_sector_id', l.sub_sector_id,
    'category_id', l.category_id,
    'status', l.status,
    'lifecycle_stage_id', l.lifecycle_stage_id,
    'identity_status_id', l.identity_status_id,
    'merged_into_entity_id', l.merged_into_entity_id,
    'structure_version', l.structure_version,
    'publication_policy_id', l.publication_policy_id,
    'publication_policy', (SELECT p.key FROM public.registry_publication_policies p WHERE p.id = l.publication_policy_id),
    'publication_policy_label', (SELECT p.label FROM public.registry_publication_policies p WHERE p.id = l.publication_policy_id),
    'licences', COALESCE((
      SELECT jsonb_agg(jsonb_build_object('license_id', el.license_id, 'is_primary', el.is_primary,
                                          'effective_from', el.effective_from, 'effective_to', el.effective_to)
             ORDER BY el.effective_from DESC)
      FROM public.entity_licenses el WHERE el.entity_id = l.id), '[]'::jsonb),
    'ownership_count', (SELECT count(*) FROM public.ownership_interests o WHERE o.owned_entity_id = l.id AND o.effective_to IS NULL),
    'controller_count', (SELECT count(*) FROM public.ownership_interests o WHERE o.owned_entity_id = l.id AND o.effective_to IS NULL AND o.is_controller),
    'ubo_count', (SELECT count(*) FROM public.ownership_interests o WHERE o.owned_entity_id = l.id AND o.effective_to IS NULL AND o.is_ubo),
    'relationship_count', (SELECT count(*) FROM public.party_relationships r WHERE r.entity_id = l.id AND r.effective_to IS NULL),
    'board_count', (SELECT count(*) FROM public.entity_appointments a JOIN public.role_types rt ON rt.id = a.role_type_id
                     WHERE a.entity_id = l.id AND a.effective_to IS NULL AND rt.is_governance),
    'key_function_count', (SELECT count(*) FROM public.entity_appointments a JOIN public.role_types rt ON rt.id = a.role_type_id
                     WHERE a.entity_id = l.id AND a.effective_to IS NULL AND NOT rt.is_governance),
    'open_requests', (SELECT count(*) FROM public.regulatory_requests r WHERE r.entity_id = l.id AND r.status NOT IN ('CLOSED','REJECTED','WITHDRAWN')),
    'pending_change_sets', (SELECT count(*) FROM public.entity_change_sets cs WHERE cs.entity_id = l.id AND cs.status NOT IN ('APPLIED','REJECTED','WITHDRAWN')),
    'names', COALESCE((
      SELECT jsonb_agg(jsonb_build_object('name', n.name, 'name_type', n.name_type, 'is_current', n.is_current,
                                          'effective_from', n.effective_from, 'effective_to', n.effective_to)
             ORDER BY n.effective_from DESC)
      FROM public.organization_names n WHERE n.party_id = l.party_id), '[]'::jsonb)
  ) INTO v_out
  FROM public.licensees l
  WHERE l.id = _entity_id;

  IF v_out IS NULL THEN RAISE EXCEPTION 'Entity not found'; END IF;
  RETURN v_out;
END $function$;

CREATE OR REPLACE FUNCTION public.external_user_entity_ids(_user_id uuid)
 RETURNS SETOF uuid
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT entity_id FROM public.entity_user_access
    WHERE (user_id = _user_id AND is_active = true AND entity_id IS NOT NULL) AND public.entity_link_current(is_active, start_date, end_date)
  UNION
  SELECT licensee_id FROM public.profiles
    WHERE id = _user_id AND licensee_id IS NOT NULL;
$function$;

CREATE OR REPLACE FUNCTION public.finalize_complaint_with_attachments(p_complaint_id uuid, p_file_upload_ids uuid[])
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_role text := coalesce(nullif(current_setting('request.jwt.claims', true),'')::jsonb->>'role','');
  v_trusted boolean := (v_uid IS NULL AND v_role IN ('service_role',''));
  v_complaint record;
  v_file record;
  v_results jsonb := '[]'::jsonb;
  v_linked int := 0;
  v_failed int := 0;
  v_id uuid;
BEGIN
  IF v_uid IS NULL AND NOT v_trusted THEN
    RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'AUTH_REQUIRED';
  END IF;

  SELECT id, regulator_id, complainant_id, licensee_id, intake_source
    INTO v_complaint
    FROM public.complaints
   WHERE id = p_complaint_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION USING ERRCODE = 'P0002', MESSAGE = 'COMPLAINT_NOT_FOUND';
  END IF;

  -- Trusted server-side public intake may only finalise public complaints.
  IF v_trusted THEN
    IF coalesce(v_complaint.intake_source,'') NOT IN ('public','consumer_portal') THEN
      RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'NOT_AUTHORIZED_FOR_COMPLAINT';
    END IF;
  ELSIF NOT (
    v_complaint.complainant_id = v_uid
    OR public.has_role(v_uid, 'admin'::app_role)
    OR public.has_role(v_uid, 'staff'::app_role)
    OR EXISTS (
      SELECT 1 FROM public.entity_user_access eua
       WHERE (eua.user_id = v_uid AND eua.entity_id = v_complaint.licensee_id) AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date)
    )
  ) THEN
    RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'NOT_AUTHORIZED_FOR_COMPLAINT';
  END IF;

  IF p_file_upload_ids IS NULL OR array_length(p_file_upload_ids, 1) IS NULL THEN
    RETURN jsonb_build_object('linked', 0, 'failed', 0, 'results', '[]'::jsonb);
  END IF;

  FOREACH v_id IN ARRAY p_file_upload_ids LOOP
    BEGIN
      SELECT id, uploaded_by, file_name, entity_type, entity_id, is_quarantined
        INTO v_file
        FROM public.file_uploads
       WHERE id = v_id
       FOR UPDATE;

      IF NOT FOUND THEN
        v_failed := v_failed + 1;
        v_results := v_results || jsonb_build_object('file_upload_id', v_id, 'ok', false, 'error', 'FILE_NOT_FOUND');
        CONTINUE;
      END IF;

      IF NOT v_trusted AND v_file.uploaded_by IS DISTINCT FROM v_uid THEN
        v_failed := v_failed + 1;
        v_results := v_results || jsonb_build_object('file_upload_id', v_id, 'ok', false, 'error', 'NOT_FILE_OWNER');
        CONTINUE;
      END IF;

      IF v_file.is_quarantined THEN
        v_failed := v_failed + 1;
        v_results := v_results || jsonb_build_object('file_upload_id', v_id, 'ok', false, 'error', 'FILE_QUARANTINED');
        CONTINUE;
      END IF;

      IF v_file.entity_type IS NOT NULL AND v_file.entity_type NOT IN ('complaint','general','staging')
         OR (v_file.entity_type = 'complaint' AND v_file.entity_id IS NOT NULL AND v_file.entity_id <> p_complaint_id::text)
      THEN
        v_failed := v_failed + 1;
        v_results := v_results || jsonb_build_object('file_upload_id', v_id, 'ok', false, 'error', 'FILE_ALREADY_LINKED');
        CONTINUE;
      END IF;

      IF EXISTS (
        SELECT 1 FROM public.complaint_evidence
         WHERE complaint_id = p_complaint_id AND file_upload_id = v_id
      ) THEN
        v_linked := v_linked + 1;
        v_results := v_results || jsonb_build_object('file_upload_id', v_id, 'ok', true, 'idempotent', true);
        CONTINUE;
      END IF;

      INSERT INTO public.complaint_evidence (complaint_id, file_upload_id, label, uploaded_by, finalized_at)
      VALUES (p_complaint_id, v_id, v_file.file_name, v_uid, now());

      UPDATE public.file_uploads
         SET entity_type = 'complaint',
             entity_id = p_complaint_id::text,
             updated_at = now()
       WHERE id = v_id;

      v_linked := v_linked + 1;
      v_results := v_results || jsonb_build_object('file_upload_id', v_id, 'ok', true);
    EXCEPTION WHEN OTHERS THEN
      v_failed := v_failed + 1;
      v_results := v_results || jsonb_build_object('file_upload_id', v_id, 'ok', false, 'error', SQLERRM);
    END;
  END LOOP;

  RETURN jsonb_build_object('linked', v_linked, 'failed', v_failed, 'results', v_results);
END;
$function$;

CREATE OR REPLACE FUNCTION public.is_primary_user_of(_entity_id uuid, _user_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM public.entity_user_access
    WHERE (entity_id = _entity_id AND user_id = _user_id
      AND access_type = 'primary_user' AND is_active = true) AND public.entity_link_current(is_active, start_date, end_date)
  );
$function$;

CREATE OR REPLACE FUNCTION public.is_prudential_action_entity_user(_user uuid, _action_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM public.prudential_actions a
     WHERE a.id = _action_id
       AND (
         a.entity_owner_user_id = _user
         OR EXISTS (SELECT 1 FROM public.entity_user_access eua
                     WHERE (eua.entity_id = a.entity_id AND eua.user_id = _user) AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date))
         OR EXISTS (SELECT 1 FROM public.profiles p
                     WHERE p.id = _user AND p.licensee_id = a.entity_id)
       )
  );
$function$;

CREATE OR REPLACE FUNCTION public.post_license_fp_overview(_application_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_app public.applications;
  v_uid uuid := auth.uid();
  v_res jsonb;
  v_staff boolean;
  v_member boolean;
  v_links jsonb;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = '42501';
  END IF;
  SELECT * INTO v_app FROM public.applications WHERE id = _application_id;
  IF v_app.id IS NULL THEN
    RETURN jsonb_build_object('found', false);
  END IF;

  v_staff := public.is_fp_staff(v_uid)
             OR public.has_permission(v_uid,'application_management','view');
  v_member := v_app.applicant_id = v_uid
              OR EXISTS (SELECT 1 FROM public.entity_user_memberships m
                          WHERE (m.entity_id = v_app.entity_id AND m.user_id = v_uid
                            AND m.status = 'APPROVED') AND public.entity_membership_current(m.status, m.effective_from, m.effective_to));
  IF NOT (v_staff OR v_member) THEN
    RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = '42501';
  END IF;

  v_res := public.post_license_fp_subjects(_application_id);

  IF NOT COALESCE((v_res->>'fp_required')::boolean, false) THEN
    RETURN jsonb_build_object('found', true, 'fp_required', false,
                              'state', v_res->>'state', 'audience',
                              CASE WHEN v_staff THEN 'regulator' ELSE 'entity' END);
  END IF;

  IF NOT v_staff THEN
    RETURN jsonb_build_object('found', true, 'fp_required', true, 'audience','entity',
      'state', v_res->>'state',
      'safe_status', CASE WHEN public.post_license_fp_satisfied(_application_id)
                          THEN 'Fit & Proper assessment complete'
                          ELSE 'Fit & Proper assessment pending' END,
      'subject_count', v_res->>'required_count');
  END IF;

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
           'link_id', l.id,
           'assessment_id', a.id,
           'assessment_status', a.status,
           'assessment_type', a.assessment_type,
           'individual_id', a.individual_id,
           'subject_name', i.full_name,
           'proposed_role', COALESCE(sl.proposed_role, l.role_note),
           'provenance', sl.provenance,
           'reuse_basis', sl.reuse_basis,
           'is_required', COALESCE(l.is_required, true),
           'determination', d.outcome,
           'determined_at', d.determined_at,
           'effective_from', d.effective_from,
           'effective_to', d.effective_to,
           'is_current', d.is_current,
           'href', '/fpa/assessments/' || a.id
         ) ORDER BY i.full_name), '[]'::jsonb)
    INTO v_links
    FROM public.application_fp_links l
    JOIN public.fp_assessments a ON a.id = l.assessment_id
    LEFT JOIN public.fp_individuals i ON i.id = a.individual_id
    LEFT JOIN public.post_license_fp_subject_links sl ON sl.link_id = l.id
    LEFT JOIN LATERAL (
      SELECT outcome, determined_at, effective_from, effective_to, is_current
        FROM public.fp_determinations
       WHERE assessment_id = a.id AND is_current
       ORDER BY determined_at DESC NULLS LAST LIMIT 1) d ON true
   WHERE l.application_id = _application_id;

  RETURN jsonb_build_object('found', true, 'fp_required', true, 'audience','regulator',
    'state', v_res->>'state',
    'service_code', v_res->>'service_code',
    'service_name', v_res->>'service_name',
    'required_count', v_res->>'required_count',
    'subjects', v_res->'subjects',
    'links', v_links,
    'satisfied', public.post_license_fp_satisfied(_application_id));
END $function$;

CREATE OR REPLACE FUNCTION public.prudential_visible_entities(_user uuid)
 RETURNS TABLE(id uuid, name text, sector_id uuid)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  WITH flags AS (
    SELECT
      _user IS NOT NULL AND NOT public.has_external_role(_user) AS internal,
      _user IS NOT NULL AND (
        public.is_super_admin(_user)
        OR public.has_permission(_user, 'prudential_supervision', 'view_all_entities')
      ) AS view_all,
      _user IS NOT NULL AND public.has_permission(_user, 'prudential_supervision', 'view') AS can_view
  )
  SELECT l.id, l.name, l.sector_id
    FROM public.licensees l, flags f
   WHERE f.internal
     AND (
       f.view_all
       OR (
         f.can_view
         AND (
           l.lead_regulator_id = _user
           OR l.regulator_officer_id = _user
           OR l.alternate_regulator_id = _user
           OR EXISTS (SELECT 1 FROM public.entity_user_access eua
                       WHERE (eua.entity_id = l.id AND eua.user_id = _user) AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date))
         )
       )
     );
$function$;

CREATE OR REPLACE FUNCTION public.sec_user_memberships(_user_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'entity_id', m.entity_id,
    'entity_name', l.name,
    'membership_role', r.key,
    'membership_role_label', r.label,
    'is_primary_rep', r.is_primary_representative,
    'effective_from', m.effective_from,
    'capabilities', COALESCE((
      SELECT jsonb_agg(p.capability ORDER BY p.capability)
      FROM public.entity_membership_role_permissions p
      WHERE p.membership_role_id = r.id
    ), '[]'::jsonb)
  ) ORDER BY l.name), '[]'::jsonb)
  FROM public.entity_user_memberships m
  JOIN public.entity_membership_roles r ON r.id = m.membership_role_id
  JOIN public.licensees l ON l.id = m.entity_id
  WHERE (m.user_id = _user_id
    AND m.status = 'APPROVED'
    AND (m.effective_from IS NULL OR m.effective_from <= now())
    AND (m.effective_to IS NULL OR m.effective_to > now())) AND public.entity_membership_current(m.status, m.effective_from, m.effective_to);
$function$;

CREATE OR REPLACE FUNCTION public.set_application_establishment_target(_application_id uuid, _establishment_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_app public.applications;
  v_est public.regulated_establishments;
  v_lic public.licenses;
  v_uid uuid := auth.uid();
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = '42501';
  END IF;
  SELECT * INTO v_app FROM public.applications WHERE id = _application_id;
  IF v_app.id IS NULL THEN
    RAISE EXCEPTION 'APPLICATION_NOT_FOUND' USING ERRCODE = '22023';
  END IF;
  IF NOT (v_app.applicant_id = v_uid
          OR EXISTS (SELECT 1 FROM public.entity_user_memberships m
                      WHERE (m.entity_id = v_app.entity_id AND m.user_id = v_uid AND m.status = 'APPROVED') AND public.entity_membership_current(m.status, m.effective_from, m.effective_to))
          OR public.has_permission(v_uid,'license_management','edit')) THEN
    RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_lic FROM public.licenses WHERE id = NULLIF(v_app.data->>'license_id','')::uuid;
  IF v_lic.id IS NULL THEN
    RAISE EXCEPTION 'LICENSE_CONTEXT_REQUIRED' USING ERRCODE = '22023';
  END IF;

  SELECT * INTO v_est FROM public.regulated_establishments WHERE id = _establishment_id;
  IF v_est.id IS NULL OR v_est.entity_id IS DISTINCT FROM v_lic.holder_id THEN
    RAISE EXCEPTION 'ESTABLISHMENT_NOT_APPLICABLE' USING ERRCODE = '22023';
  END IF;
  IF v_est.license_id IS NOT NULL AND v_est.license_id <> v_lic.id THEN
    RAISE EXCEPTION 'ESTABLISHMENT_NOT_APPLICABLE' USING ERRCODE = '22023';
  END IF;
  IF v_est.status <> 'ACTIVE' THEN
    RAISE EXCEPTION 'ESTABLISHMENT_ALREADY_CLOSED' USING ERRCODE = '22023';
  END IF;

  PERFORM set_config('app.establishment_context_writer','on', true);
  UPDATE public.applications
     SET data = jsonb_set(COALESCE(data,'{}'::jsonb), '{protected_establishment}',
                jsonb_build_object('establishment_id', v_est.id,
                                   'establishment_reference', v_est.establishment_reference,
                                   'set_by', v_uid, 'set_at', now()), true)
   WHERE id = _application_id;
  PERFORM set_config('app.establishment_context_writer','', true);

  RETURN jsonb_build_object('success', true, 'establishment_id', v_est.id,
                            'establishment_reference', v_est.establishment_reference);
END $function$;

CREATE OR REPLACE FUNCTION public.wb_entity_member(_entity_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM public.entity_user_memberships m
     WHERE (m.entity_id = _entity_id AND m.user_id = auth.uid()
       AND upper(COALESCE(m.status,'')) = 'APPROVED') AND public.entity_membership_current(m.status, m.effective_from, m.effective_to)
  );
$function$;

CREATE OR REPLACE FUNCTION public.wb_membership_capability(_entity_id uuid, _capability text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM public.entity_user_memberships m
      JOIN public.entity_membership_role_permissions c ON c.membership_role_id = m.membership_role_id
     WHERE (m.entity_id = _entity_id AND m.user_id = auth.uid()
       AND upper(COALESCE(m.status,'')) = 'APPROVED'
       AND c.capability = _capability) AND public.entity_membership_current(m.status, m.effective_from, m.effective_to));
$function$;

CREATE OR REPLACE FUNCTION public.withdraw_application(_application_id uuid, _reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_app record;
  v_is_owner boolean := false;
  v_is_staff boolean := false;
  v_now timestamptz := now();
BEGIN
  IF v_uid IS NULL THEN
    RETURN jsonb_build_object('error','UNAUTHORIZED','code','UNAUTHORIZED','http',401);
  END IF;
  IF _reason IS NULL OR length(trim(_reason)) < 5 THEN
    RETURN jsonb_build_object('error','A withdrawal reason is required','code','REASON_REQUIRED','http',422);
  END IF;

  SELECT * INTO v_app FROM public.applications WHERE id = _application_id FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','Application not found','code','NOT_FOUND','http',404);
  END IF;

  v_is_staff := public.is_super_admin(v_uid)
                OR public.has_permission(v_uid, 'application_management', 'edit');

  v_is_owner := v_app.applicant_id = v_uid
                OR (v_app.entity_id IS NOT NULL AND EXISTS (
                      SELECT 1 FROM public.entity_user_memberships m
                       WHERE (m.entity_id = v_app.entity_id AND m.user_id = v_uid AND m.status = 'APPROVED') AND public.entity_membership_current(m.status, m.effective_from, m.effective_to)));

  IF NOT (v_is_owner OR v_is_staff) THEN
    RETURN jsonb_build_object('error','You cannot withdraw this application','code','FORBIDDEN','http',403);
  END IF;

  IF v_app.status = 'withdrawn' THEN
    RETURN jsonb_build_object('success',true,'http',200,'already_processed',true,'application_id',_application_id);
  END IF;

  IF v_app.status IN ('approved','rejected','cancelled') THEN
    RETURN jsonb_build_object('error',format('Cannot withdraw an application in ''%s'' status', v_app.status),
                              'code','INVALID_STATUS','http',409);
  END IF;

  PERFORM set_config('app.workflow_mutation_context', 'trusted', true);

  UPDATE public.applications
     SET status = 'withdrawn', updated_at = v_now,
         data = COALESCE(data,'{}'::jsonb) || jsonb_build_object(
                  'withdrawn_at', v_now, 'withdrawn_by', v_uid, 'withdrawal_reason', trim(_reason))
   WHERE id = _application_id;

  UPDATE public.workflow_instances
     SET status = 'cancelled', completed_at = v_now, updated_at = v_now
   WHERE entity_id = _application_id AND entity_type = 'application' AND status = 'active';

  INSERT INTO public.approval_actions (application_id, actor_id, action, action_type, comments, responded_at)
  VALUES (_application_id, v_uid, 'withdraw', 'withdraw', trim(_reason), v_now);

  PERFORM public.create_audit_log(v_uid, 'application_withdrawn', 'application', _application_id::text, NULL,
    jsonb_build_object('reason', trim(_reason), 'previous_status', v_app.status,
                       'by_staff', v_is_staff), NULL);

  PERFORM public.create_notification(v_app.applicant_id,
    'Application Withdrawn: ' || COALESCE(v_app.application_number, ''),
    'This application has been withdrawn. Reason: ' || trim(_reason),
    'warning', 'application', _application_id::text);

  RETURN jsonb_build_object('success',true,'http',200,'application_id',_application_id,'status','withdrawn');
END $function$;

ALTER POLICY "par_read" ON public.prudential_action_responses USING ((EXISTS ( SELECT 1
   FROM prudential_actions a
  WHERE ((a.id = prudential_action_responses.action_id) AND (can_read_prudential_entity(auth.uid(), a.entity_id) OR (a.entity_owner_user_id = auth.uid()) OR (EXISTS ( SELECT 1
           FROM entity_user_access eua
          WHERE ((eua.entity_id = a.entity_id) AND (eua.user_id = auth.uid()) AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date)))) OR (EXISTS ( SELECT 1
           FROM profiles p
          WHERE ((p.id = auth.uid()) AND (p.licensee_id = a.entity_id)))))))));

ALTER POLICY "pae_read" ON public.prudential_action_events USING ((EXISTS ( SELECT 1
   FROM prudential_actions a
  WHERE ((a.id = prudential_action_events.action_id) AND (can_read_prudential_entity(auth.uid(), a.entity_id) OR (a.entity_owner_user_id = auth.uid()) OR (EXISTS ( SELECT 1
           FROM entity_user_access eua
          WHERE ((eua.entity_id = a.entity_id) AND (eua.user_id = auth.uid()) AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date)))) OR (EXISTS ( SELECT 1
           FROM profiles p
          WHERE ((p.id = auth.uid()) AND (p.licensee_id = a.entity_id)))))))));

ALTER POLICY "supervisory plans entity read" ON public.legacy_supervisory_plans USING ((EXISTS ( SELECT 1
   FROM entity_user_access eua
  WHERE ((eua.entity_id = legacy_supervisory_plans.entity_id) AND (eua.user_id = auth.uid()) AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date)))));

ALTER POLICY "supervisory actions entity read" ON public.legacy_supervisory_plan_actions USING ((EXISTS ( SELECT 1
   FROM (legacy_supervisory_plans p
     JOIN entity_user_access eua ON ((eua.entity_id = p.entity_id)))
  WHERE ((p.id = legacy_supervisory_plan_actions.plan_id) AND (eua.user_id = auth.uid()) AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date)))));

ALTER POLICY "acknowledgements readable by staff and the filing entity" ON public.post_license_acknowledgements USING ((has_permission(auth.uid(), 'license_management'::text, 'view'::text) OR (EXISTS ( SELECT 1
   FROM applications a
  WHERE ((a.id = post_license_acknowledgements.application_id) AND ((a.applicant_id = auth.uid()) OR (EXISTS ( SELECT 1
           FROM entity_user_memberships m
          WHERE ((m.entity_id = a.entity_id) AND (m.user_id = auth.uid()) AND public.entity_membership_current(m.status, m.effective_from, m.effective_to))))))))));

ALTER POLICY "effect ledger readable by staff and the filing entity" ON public.post_license_effects USING ((has_permission(auth.uid(), 'license_management'::text, 'view'::text) OR (EXISTS ( SELECT 1
   FROM applications a
  WHERE ((a.id = post_license_effects.application_id) AND ((a.applicant_id = auth.uid()) OR (EXISTS ( SELECT 1
           FROM entity_user_memberships m
          WHERE ((m.entity_id = a.entity_id) AND (m.user_id = auth.uid()) AND public.entity_membership_current(m.status, m.effective_from, m.effective_to))))))))));

ALTER POLICY "establishments readable by staff and owning entity" ON public.regulated_establishments USING ((has_permission(auth.uid(), 'license_management'::text, 'view'::text) OR (EXISTS ( SELECT 1
   FROM entity_user_memberships m
  WHERE ((m.entity_id = regulated_establishments.entity_id) AND (m.user_id = auth.uid()) AND public.entity_membership_current(m.status, m.effective_from, m.effective_to))))));

ALTER POLICY "establishment events readable by staff and owning entity" ON public.regulated_establishment_events USING ((EXISTS ( SELECT 1
   FROM regulated_establishments e
  WHERE ((e.id = regulated_establishment_events.establishment_id) AND (has_permission(auth.uid(), 'license_management'::text, 'view'::text) OR (EXISTS ( SELECT 1
           FROM entity_user_memberships m
          WHERE ((m.entity_id = e.entity_id) AND (m.user_id = auth.uid()) AND public.entity_membership_current(m.status, m.effective_from, m.effective_to)))))))));
